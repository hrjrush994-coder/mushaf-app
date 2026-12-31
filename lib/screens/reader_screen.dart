import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/enlarged_page.dart';
import '../data/enlarged_text.dart';
import '../data/page_cache.dart';
import '../data/shawahid.dart';
import '../data/surahs.dart';
import '../data/widget_sync.dart';
import 'listen_button.dart';
import 'settings_screen.dart';
import 'mutun_search_screen.dart';
import 'sharh_sheet.dart';
import 'shawahid_sheet.dart';

/// قبة نصف دائرية لزرار سهم القائمة: القوس لأعلى والقاعدة
/// المسطحة لأسفل تستقر على الخط الأزرق أعلى الشريط السفلي
/// (طلب يوسف 2026-12-21)، لا دائرة كاملة.
class SemicircleDomeBorder extends ShapeBorder {
  const SemicircleDomeBorder();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  Path _path(Rect rect) {
    final radius = rect.width / 2;
    return Path()
      ..moveTo(rect.left, rect.bottom)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(rect.center.dx, rect.bottom),
          radius: radius,
        ),
        3.141592653589793,
        3.141592653589793,
        false,
      )
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// اسم السورة التي تقع فيها [page] (حسب بداية كل سورة في المصحف المدني).
String surahNameForPage(int page) {
  var name = surahs.first.name;
  for (final surah in surahs) {
    if (surah.startPage <= page) {
      name = surah.name;
    } else {
      break;
    }
  }
  return name;
}

/// عنوان الباب الذي تقع فيه [page] من فهرس أبواب [book]
/// (آخر باب بدأ عند الصفحة الحالية أو قبلها)، أو null إن كانت
/// الصفحة قبل أول باب.
String? chapterNameForPage(Book book, int page) {
  String? name;
  for (final chapter in book.chapters) {
    if (chapter.page <= page) {
      name = chapter.title;
    } else {
      break;
    }
  }
  return name;
}

/// يتحقق من رقم صفحة مكتوب للانتقال إليه داخل نطاق الكتاب
/// القابل للقراءة [firstPage]..[lastPage] (أرقام مطلقة في الـ PDF).
/// يعيد null إن كان الرقم صحيحًا، وإلا رسالة خطأ عربية واضحة.
String? validateGoToPage(String input, int firstPage, int lastPage) {
  final value = int.tryParse(input.trim());
  if (value == null) return 'اكتب رقم صفحة صحيح';
  if (value < firstPage || value > lastPage) {
    return 'رقم الصفحة لازم يكون بين $firstPage و $lastPage';
  }
  return null;
}

/// خطة تقليب صفحة بأسهم أسفل الشاشة أثناء المقارنة: الصفحة
/// الهدف وإزاحتا التمرير الرأسي للنصفين كما هما بالضبط،
/// حتى تفتح الصفحة الجديدة على نفس الموضع (نفس السطر
/// تقريبًا) في النصفين لا من أعلاها.
class CompareFlipPlan {
  const CompareFlipPlan({
    required this.targetPage,
    required this.primaryOffset,
    required this.secondaryOffset,
  });

  final int targetPage;
  final double primaryOffset;
  final double secondaryOffset;
}

/// يحسب خطة تقليب المقارنة: الهدف مقصوص إلى نطاق الكتاب،
/// والإزاحتان محفوظتان كما هما دون أي تصفير.
CompareFlipPlan planCompareArrowFlip({
  required int currentPage,
  required int delta,
  required int firstPage,
  required int lastPage,
  required double primaryOffset,
  required double secondaryOffset,
}) {
  return CompareFlipPlan(
    targetPage: (currentPage + delta).clamp(firstPage, lastPage).toInt(),
    primaryOffset: primaryOffset,
    secondaryOffset: secondaryOffset,
  );
}

/// الإزاحة المحفوظة مقصوصة إلى نطاق تمرير النصف الجديد:
/// نفس الموضع بالضبط ما دام داخل النطاق، وأقرب حدّ ممكن
/// إن كانت الصفحة الجديدة أقصر (لا قفز لأعلى الصفحة أبدًا
/// ما دامت الإزاحة صالحة).
/// اتجاه تقليب المقارنة بالسحب الأفقي، مطابقًا لقارئ الصفحات
/// العادي في الاتجاه العربي (PageView): السحب لليمين =
/// الصفحة التالية، والسحب لليسار = السابقة. (كان معكوسًا.)
int compareSwipeDelta(double velocity) {
  if (velocity > 250) return 1;
  if (velocity < -250) return -1;
  return 0;
}

double preservedCompareOffset({
  required double offset,
  required double minExtent,
  required double maxExtent,
}) {
  if (offset.isNaN) return minExtent;
  return offset.clamp(minExtent, maxExtent).toDouble();
}

/// الصفحة التي يجب أن يقف عليها القارئ عند إنهاء المقارنة:
/// الصفحة الحالية نفسها دائمًا (مقصوصة للنطاق)، لا صفحة
/// بدء الجلسة/المقارنة ولا بداية السورة. سبب الخلل القديم:
/// أثناء المقارنة العمودية لا يكون متحكم الصفحات مرتبطًا
/// بأي PageView (النصفان تمرير رأسي)، فعند إنهائها يُعاد
/// بناء PageView فيستعيد المتحكم صفحة إنشائه الأولى
/// (initialPage) بدل الصفحة الحالية، فيبدو القارئ رجع
/// صفحات للخلف. الحل تثبيت الصفحة الحالية صراحة بعد
/// إعادة البناء وتجاهل أي onPageChanged قديم أثناء ذلك.
int compareExitRestorePage({
  required int currentPage,
  required int firstPage,
  required int lastPage,
}) {
  return currentPage.clamp(firstPage, lastPage).toInt();
}

/// هل حدث تغيّر الصفحة هذا قديم/زائف أثناء تثبيت صفحة
/// مطلوبة ([restoringPage]) بعد إعادة بناء PageView؟
/// أي صفحة غير المطلوبة أثناء التثبيت تُتجاهل ولا تُعتمد
/// صفحةً حالية ولا تُحفظ آخرَ موضع.
bool shouldIgnoreStalePageChange({
  required int incomingPage,
  required int? restoringPage,
}) {
  return restoringPage != null && incomingPage != restoringPage;
}

/// قارئ الكتب باتجاه عربي صحيح.
///
/// الصفحات تُقلَّب مثل المصحف الورقي تمامًا: السحب لليمين
/// ينتقل للصفحة التالية (اتجاه عربي RTL). يتحقق ذلك عبر
/// [PageView] عادي (`reverse: false`)، ووضع المقارنة يطابقه
/// عبر [compareSwipeDelta].
///
/// القارئ عام: يعمل للمصاحف (604 صفحات) وللمتون (صفحات أقل)، ويحفظ آخر
/// صفحة لكل كتاب على حدة، ويوفّر إشارتي الورد والإجازة العامتين.
///
/// وضع المقارنة: جلستان جنبًا إلى جنب (الأساسي يمينًا والثاني شمالًا)
/// على نفس رقم الصفحة، والتقليب متزامن بينهما.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.book,
    required this.initialPage,
    this.title,
  });

  final Book book;
  final int initialPage;
  final String? title;

  /// تسخين مسبق لمستند كتاب في الخلفية (انظر
  /// [_ReaderScreenState.warmUp]).
  static void warmUp(Book book) => _ReaderScreenState.warmUp(book);

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

/// جلسة كتاب واحدة: مستند PDF + ذاكرة الصفحات المصيَّرة + متحكم التقليب.
/// القارئ العادي له جلسة واحدة؛ وضع المقارنة له جلستان.
/// صفحات الجلسة هي نطاق الكتاب القابل للقراءة فقط
/// ([Book.firstPage]..[Book.lastPage])؛ فهرس الصفحة في الـ PageView
/// = رقمها المطلق ناقص firstPage.
class _BookSession {
  _BookSession(this.book, int initialPage)
      : controller = PageController(
          initialPage: (book.clampPage(initialPage) - book.firstPage),
        );

  final Book book;
  final PageController controller;
  PdfDocument? doc;
  String? loadError;

  /// رقم الصفحة -> صورة الصفحة (JPEG) في الذاكرة.
  final Map<int, Uint8List> cache = <int, Uint8List>{};

  /// صفحات قيد التصيير حاليًا (حتى لا نطلب نفس الصفحة مرتين).
  final Set<int> rendering = <int>{};

  /// طابور تصيير متسلسل: صفحة واحدة في كل مرة (التصيير
  /// المتزامن لسبع صفحات كان يعلّق pdfx فتبقى الصفحة بيضاء
  /// بمؤشر تحميل لا ينتهي)، والصفحة الحالية تقفز لأوله.
  final List<int> renderQueue = <int>[];
  bool renderActive = false;

  /// مؤقتات مهلات التصيير الحية: تُلغى كلها عند إتلاف
  /// الجلسة فلا يبقى مؤقت معلّق بعد إغلاق القارئ.
  final Set<Timer> renderTimers = <Timer>{};
  final ValueNotifier<int> cacheTick = ValueNotifier<int>(0);

  void dispose() {
    renderQueue.clear();
    for (final timer in renderTimers) {
      timer.cancel();
    }
    renderTimers.clear();
    controller.dispose();
    cacheTick.dispose();
    // المستند لا يُغلق: يبقى في ذاكرة المستندات العامة
    // (_ReaderScreenState._docCache) حتى يُفتح الكتاب نفسه
    // في المرة التالية فورًا بلا إعادة فتح/تحليل للـ PDF.
  }
}

/// إزاحتا تمرير نصفي المقارنة المطلوب استعادتهما على صفحة
/// جديدة بعد تقليب الأسهم، مع تتبّع أيّ نصف طُبّقت عليه
/// فعلًا (قد تتأخر صورة أحد النصفين عن الآخر).
class _PendingCompareScroll {
  _PendingCompareScroll({
    required this.page,
    required this.primaryOffset,
    required this.secondaryOffset,
  });

  final int page;
  final double primaryOffset;
  final double secondaryOffset;
  bool primaryApplied = false;
  bool secondaryApplied = false;

  bool get done => primaryApplied && secondaryApplied;
}

class _ReaderScreenState extends State<ReaderScreen> {
  /// عرض الصفحة المُصيَّرة بالبكسل (الارتفاع يُحسب من نسبة الصفحة).
  static const double _renderWidth = 1080;

  /// أقصى عدد صفحات مصيَّرة نحتفظ بها في الذاكرة لكل جلسة.
  static const int _maxCachedPages = 15;

  /// مستندات PDF المفتوحة على مستوى التطبيق كله (asset ->
  /// مستند): فتح مصحف 604 صفحات وتحليله كان يتكرر عند كل
  /// دخول للقارئ فيظهر انتظار؛ الآن يُفتح كل كتاب مرة واحدة
  /// في عمر التطبيق ويبقى جاهزًا (كل البيانات محلية أصلًا).
  static final Map<String, Future<PdfDocument>> _docCache =
      <String, Future<PdfDocument>>{};

  static Future<PdfDocument> _documentFor(Book book) {
    // async حتى أي رفض متزامن من pdfx يصل كخطأ مستقبل يُمسك
    // في warmUp/_openSession لا كاستثناء يوقف المستدعي.
    final future = _docCache.putIfAbsent(book.asset, () async {
      return PdfDocument.openAsset(book.asset);
    });
    // المستقبل مشترك بين مسخّن ومنتظرين؛ ignore تمنع تقرير
    // خطأ غير ممسوك إن فشل الفتح قبل أن ينتظره أحد، ومن
    // ينتظره فعلًا يصله الخطأ كالمعتاد.
    future.ignore();
    return future;
  }

  /// تسخين مسبق: فتح مستند كتاب في الخلفية قبل أن يطلبه
  /// المستخدم (من الصفحة الرئيسية لآخر كتاب والورد والإجازة)
  /// حتى يكون الدخول إليه فوريًا.
  static void warmUp(Book book) {
    // pdfx يعمل على iOS/Android فقط؛ على غيرهما (اختبارات)
    // التسخين لا معنى له ويرفضه pdfx.
    if (!Platform.isIOS && !Platform.isAndroid) {
      return;
    }
    unawaited(() async {
      try {
        await _documentFor(book);
      } catch (_) {
        _docCache.remove(book.asset);
      }
    }());
  }

  final ValueNotifier<bool> _isZoomed = ValueNotifier<bool>(false);

  /// مستوى التكبير الحالي (1.0–4.0) — يحرّكه شريط الزوم السفلي
  /// ويتزامن مع التكبير بالقرص/النقر المزدوج.
  final ValueNotifier<double> _zoomScale = ValueNotifier<double>(1.0);

  /// قائمة اختيار رواية في المقارنة منسدلة تحت الاسم المضغوط
  /// (لا ورقة سفلية كبيرة ولا تنقّل).
  bool _pickerOpen = false;

  /// true = القائمة تغيّر الرواية الأساسية (يمينًا)،
  /// false = تغيّر الرواية الثانية (شمالًا).
  bool _pickerForMain = false;

  /// آخر وضع لأشرطة النظام طُبّق فعلًا (لتجنّب استدعاء متكرر).
  SystemUiMode? _appliedUiMode;

  /// آخر اتجاه شاشة عولج (لإعادة تثبيت الصفحة عند التدوير).
  Orientation? _lastOrientation;

  /// الجلسة الأساسية (الكتاب المفتوح)؛ في المقارنة تظهر يمينًا.
  late _BookSession _primary;

  /// جلسة الرواية الثانية في وضع المقارنة (تظهر شمالًا) أو null.
  _BookSession? _secondary;

  int _currentPage = 1;
  Bookmark? _mark1;
  Bookmark? _mark2;
  Bookmark? _wird;
  Bookmark? _ijazah;

  /// قائمة التنقّل السريع المنزلقة من أسفل الشاشة مفتوحة؟
  /// يفتحها ويغلقها سهم الشريط السفلي الأوسط.
  bool _quickMenuOpen = false;

  /// ملء الشاشة (أشرطة النظام مخفية): لا يدخله ولا يخرج منه
  /// إلا زرار ملء الشاشة أسفل الشاشة؛ الضغطة على الصفحة لا
  /// تفعّله ولا تلغيه أبدًا.
  bool _fullScreen = false;

  /// ظهور أشرطة الواجهة (العلوي والسفلي والدايرة العائمة):
  /// الضغطة الواحدة على الصفحة تُظهرها وتخفيها بالتناوب، دون
  /// مساس بوضع ملء الشاشة نفسه.
  bool _chromeVisible = true;

  /// متحكما التمرير الرأسي لنصفي المقارنة العمودية (فوق/تحت):
  /// تمرير أيّ نصف يحرّك الآخر لنفس الموضع لحظيًا.
  final ScrollController _compareScrollPrimary = ScrollController();
  final ScrollController _compareScrollSecondary = ScrollController();

  /// حارس منع حلقة المزامنة بين متحكمي المقارنة.
  bool _syncingCompareScroll = false;

  /// آخر إزاحة تمرير معروفة لكل نصف مقارنة (تُحدَّث مع كل
  /// تمرير): تُستخدم عند تقليب الأسهم إن كان أحد النصفين
  /// غير مرتبط لحظيًا (صورته تُصيَّر) فلا تضيع الإزاحة.
  double _lastCompareOffsetPrimary = 0;
  double _lastCompareOffsetSecondary = 0;

  /// استعادة إزاحة معلّقة بعد تقليب أسهم المقارنة: تُطبَّق
  /// على كل نصف فور جاهزية صورته، حتى لو تأخر تصييرها.
  _PendingCompareScroll? _pendingCompareScroll;

  /// صفحة يجب تثبيت القارئ عليها بعد إعادة بناء PageView
  /// (إنهاء المقارنة/بدؤها/تدويرها): أثناء التثبيت تُتجاهل
  /// أحداث onPageChanged القادمة من صفحة المتحكم القديمة
  /// المستعادة (صفحة إنشاء الجلسة) فلا ترجع القراءة للخلف.
  int? _restoringPage;
  _BookSession? _restoringSession;

  int get _firstPage => _primary.book.firstPage;
  int get _lastPage => _primary.book.lastPage;

  // تكبير نص صفحات المصاحف. يُحمَّل من الإعدادات بالتوازي مع
  // فتح المستند (لا قبله) حتى لا يتأخر فتح الكتاب بانتظار
  // الإعدادات؛ التصيير وحده ينتظر القيمة عبر [_enlargedReady].
  bool _enlargedText = true;
  late final Future<void> _enlargedReady;

  @override
  void initState() {
    super.initState();
    // الصفحة الافتتاحية تُقصّ إلى نطاق الكتاب (مثلًا: فتح
    // الجزرية على 12 — صفحة الملحق — يفتح على 11 بدلًا منها).
    _currentPage = widget.book.clampPage(widget.initialPage);
    _primary = _BookSession(widget.book, _currentPage);
    _saveLastPage(_primary.book.id, _currentPage);
    _loadBookmarks();
    _enlargedReady = EnlargedTextStore.get().then((value) {
      _enlargedText = value;
    });
    // الكلمات المفتاحية من الإعدادات: تُحمَّل عند الفتح، وأي
    // تبديل لاحق من الإعدادات ينعكس هنا فورًا. (الصفحة بيضاء
    // دائمًا منذ v2.8، لا خيار لون.)
    keywordsShownNotifier.addListener(_onUiPrefsChanged);
    riwayaSubtitleNotifier.addListener(_onUiPrefsChanged);
    UiPrefsStore.load();
    _compareScrollPrimary.addListener(
      () => _onCompareScroll(
        _compareScrollPrimary,
        _compareScrollSecondary,
        isMain: true,
      ),
    );
    _compareScrollSecondary.addListener(
      () => _onCompareScroll(
        _compareScrollSecondary,
        _compareScrollPrimary,
        isMain: false,
      ),
    );
    _openSession(_primary);
  }

  @override
  void dispose() {
    keywordsShownNotifier.removeListener(_onUiPrefsChanged);
    riwayaSubtitleNotifier.removeListener(_onUiPrefsChanged);
    _compareScrollPrimary.dispose();
    _compareScrollSecondary.dispose();
    _isZoomed.dispose();
    _zoomScale.dispose();
    _primary.dispose();
    _secondary?.dispose();
    // إعادة شريط الحالة إن كان مخفيًا بوضع ملء الشاشة.
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    WidgetSync.sync();
    super.dispose();
  }

  Future<void> _openSession(_BookSession session) async {
    try {
      final doc = await _documentFor(session.book);
      if (!mounted) return;
      setState(() => session.doc = doc);
      // بعد تحميل المستند: ثبّت الجلسة على الصفحة الحالية حتى
      // لا تقفز المقارنة لصفحة تانية عند بدئها أو تغييرها.
      if (session.controller.hasClients &&
          (session.controller.page?.round() ?? -1) !=
              _currentPage - session.book.firstPage) {
        session.controller.jumpToPage(_currentPage - session.book.firstPage);
      }
      _precacheAround(session, _currentPage);
    } catch (e) {
      // لا تُبقِ مستقبلًا فاشلًا في الذاكرة: إعادة المحاولة
      // يجب أن تفتح المستند من جديد.
      _docCache.remove(session.book.asset);
      if (mounted) {
        setState(() => session.loadError = 'تعذّر فتح الكتاب، حاول مرة أخرى.');
      }
    }
  }

  Future<void> _loadBookmarks() async {
    final mark1 = await BookmarkStore.get(BookmarkKind.mark1);
    final mark2 = await BookmarkStore.get(BookmarkKind.mark2);
    final wird = await BookmarkStore.wird();
    final ijazah = await BookmarkStore.ijazah();
    if (mounted) {
      setState(() {
        _mark1 = mark1;
        _mark2 = mark2;
        _wird = wird;
        _ijazah = ijazah;
      });
    }
  }

  Future<void> _saveLastPage(String bookId, int page) async {
    await BookmarkStore.saveLastPage(bookId, page);
  }

  /// تبديل الكلمات المفتاحية من الإعدادات أثناء بقاء القارئ
  /// في مكدس التنقّل: إعادة بناء فورية.
  void _onUiPrefsChanged() {
    if (!mounted) return;
    // الصفحات المصيَّرة في الذاكرة تحمل حالة الكلمات
    // المفتاحية القديمة؛ تُفرَّغ وتُصيَّر من جديد بالخيار
    // الجديد (ذاكرة القرص مفهرسة بالخيار أصلًا).
    for (final session in <_BookSession>[
      _primary,
      if (_secondary != null) _secondary!,
    ]) {
      session.cache.clear();
      session.cacheTick.value++;
      _precacheAround(session, _currentPage);
    }
    setState(() {});
  }

  /// تمرير أحد نصفي المقارنة: حفظ آخر إزاحة له ثم مزامنة
  /// النصف الآخر عليها لحظيًا.
  void _onCompareScroll(
    ScrollController from,
    ScrollController to, {
    required bool isMain,
  }) {
    if (from.hasClients) {
      if (isMain) {
        _lastCompareOffsetPrimary = from.offset;
      } else {
        _lastCompareOffsetSecondary = from.offset;
      }
    }
    _syncCompareScroll(from, to);
  }

  /// مزامنة التمرير الرأسي بين نصفي المقارنة العمودية: النصف
  /// الذي يحرّكه المستخدم يقود الآخر لنفس الإزاحة (مقصوصة
  /// إلى نطاق تمريره).
  void _syncCompareScroll(ScrollController from, ScrollController to) {
    if (_syncingCompareScroll || !from.hasClients || !to.hasClients) {
      return;
    }
    final target = preservedCompareOffset(
      offset: from.offset,
      minExtent: to.position.minScrollExtent,
      maxExtent: to.position.maxScrollExtent,
    );
    if ((to.offset - target).abs() < 0.5) return;
    _syncingCompareScroll = true;
    to.jumpTo(target);
    _syncingCompareScroll = false;
  }

  /// إعادة تمرير المقارنة العمودية لأعلى الصفحة (عند بدء
  /// المقارنة أو تبديل أحد طرفيها أو قفزة بعيدة كسورة/علامة
  /// — لا عند تقليب الأسهم، فذلك يحفظ الموضع كما هو).
  void _resetCompareScroll() {
    _pendingCompareScroll = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncingCompareScroll = true;
      if (_compareScrollPrimary.hasClients) {
        _compareScrollPrimary.jumpTo(0);
      }
      if (_compareScrollSecondary.hasClients) {
        _compareScrollSecondary.jumpTo(0);
      }
      _syncingCompareScroll = false;
      _lastCompareOffsetPrimary = 0;
      _lastCompareOffsetSecondary = 0;
    });
  }

  /// جدولة استعادة إزاحتي المقارنة المحفوظتين على الصفحة
  /// الجديدة بعد إطار الرسم (تُستدعى أيضًا عند جاهزية صورة
  /// أيّ نصف إن تأخر تصييرها عن لحظة التقليب).
  void _scheduleCompareScrollRestore() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = _pendingCompareScroll;
      if (pending == null || pending.page != _currentPage) return;
      _syncingCompareScroll = true;
      if (!pending.primaryApplied && _compareScrollPrimary.hasClients) {
        _compareScrollPrimary.jumpTo(
          preservedCompareOffset(
            offset: pending.primaryOffset,
            minExtent: _compareScrollPrimary.position.minScrollExtent,
            maxExtent: _compareScrollPrimary.position.maxScrollExtent,
          ),
        );
        pending.primaryApplied = true;
      }
      if (!pending.secondaryApplied && _compareScrollSecondary.hasClients) {
        _compareScrollSecondary.jumpTo(
          preservedCompareOffset(
            offset: pending.secondaryOffset,
            minExtent: _compareScrollSecondary.position.minScrollExtent,
            maxExtent: _compareScrollSecondary.position.maxScrollExtent,
          ),
        );
        pending.secondaryApplied = true;
      }
      _syncingCompareScroll = false;
      if (pending.done) _pendingCompareScroll = null;
    });
  }

  /// يطلب تصيير صفحة: تُدرج في طابور الجلسة المتسلسل،
  /// والحالية ([front]) تقفز لأوله. لا تصيير متزامن أبدًا.
  Future<void> _renderPage(_BookSession session, int pageNumber,
      {bool front = false}) async {
    if (session.cache.containsKey(pageNumber) ||
        session.rendering.contains(pageNumber) ||
        pageNumber < session.book.firstPage ||
        pageNumber > session.book.lastPage) {
      return;
    }
    session.renderQueue.remove(pageNumber);
    if (front) {
      session.renderQueue.insert(0, pageNumber);
    } else {
      session.renderQueue.add(pageNumber);
    }
    unawaited(_pumpRenderQueue(session));
  }

  Future<void> _pumpRenderQueue(_BookSession session) async {
    if (session.renderActive) return;
    session.renderActive = true;
    try {
      while (session.renderQueue.isNotEmpty) {
        final pageNumber = session.renderQueue.removeAt(0);
        if (session.cache.containsKey(pageNumber)) continue;
        session.rendering.add(pageNumber);
        try {
          await _renderPageWithRetry(session, pageNumber);
        } finally {
          session.rendering.remove(pageNumber);
        }
      }
    } finally {
      session.renderActive = false;
    }
  }

  /// تصيير بمهلة وإعادة محاولة: أي تعليق/فشل (فتح مستند،
  /// تصيير pdfx، إعادة صياغة) لا يترك مؤشر التحميل عالقًا
  /// للأبد؛ تُعاد المحاولة، وعند فشل التكبير تُعرض الصفحة
  /// الأصلية كما هي بدل لا شيء.
  /// مهلة بمؤقت مسجل في الجلسة (يُلغى عند إتلافها).
  Future<T> _timed<T>(
      _BookSession session, Future<T> future, Duration duration) {
    final completer = Completer<T>();
    late final Timer timer;
    timer = Timer(duration, () {
      session.renderTimers.remove(timer);
      if (!completer.isCompleted) {
        completer.completeError(TimeoutException('render timeout'));
      }
    });
    session.renderTimers.add(timer);
    future.then((value) {
      timer.cancel();
      session.renderTimers.remove(timer);
      if (!completer.isCompleted) completer.complete(value);
    }, onError: (Object error, StackTrace stack) {
      timer.cancel();
      session.renderTimers.remove(timer);
      if (!completer.isCompleted) completer.completeError(error, stack);
    });
    return completer.future;
  }

  Future<void> _renderPageWithRetry(
      _BookSession session, int pageNumber) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (!mounted) return;
      try {
        await _timed(session, _renderPageOnce(session, pageNumber),
            const Duration(seconds: 25));
        if (session.cache.containsKey(pageNumber)) return;
      } catch (_) {
        // محاولة تالية؛ فتح مستند معلّق يُنسى فيُفتح من جديد.
        if (session.doc == null) _docCache.remove(session.book.asset);
      }
      if (attempt < 2) {
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      }
    }
  }

  /// يصيّر صفحة إلى صورة ويحفظها في ذاكرة الجلسة، ثم يُشعِر واجهتها.
  ///
  /// الترتيب: ذاكرة الجلسة، ثم ذاكرة القرص (صفحة صُيّرت في
  /// جلسة سابقة تُعرض فورًا بلا فتح PDF أصلًا)، ثم التصيير
  /// الكامل مرة واحدة وحفظ نتيجته على القرص للمرات التالية.
  Future<void> _renderPageOnce(_BookSession session, int pageNumber) async {
    try {
      await _timed(session, _enlargedReady, const Duration(seconds: 5));
    } catch (_) {}
    final enlarge =
        _enlargedText && isEnlargedPage(session.book.id, pageNumber);
    Uint8List? cached;
    try {
      cached = await _timed(
          session,
          PageDiskCache.read(
            session.book.id,
            pageNumber,
            enlarged: enlarge,
            keywordsShown: keywordsShownNotifier.value,
          ),
          const Duration(seconds: 3));
    } catch (_) {
      cached = null;
    }
    if (cached != null) {
      session.cache[pageNumber] = cached;
      _pruneCache(session);
      session.cacheTick.value++;
      return;
    }
    final PdfDocument doc = session.doc ??
        await _timed(
            session, _documentFor(session.book), const Duration(seconds: 15));
    session.doc ??= doc;
    final page = await doc.getPage(pageNumber);
    try {
      // صفحات المصاحف تُصيَّر بدقة أعلى ثم تُعاد صياغتها
      // بخط أكبر (مع إطارها وصندوق ألوانها) إن كان التكبير
      // مفعّلًا؛ المتون تُصيَّر كالمعتاد.
      final renderWidth =
          enlarge ? WarshPageGeometry.enlargedRenderWidth : _renderWidth;
      final height = renderWidth * page.height / page.width;
      final image = await page.render(
        width: renderWidth,
        height: height,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
        quality: enlarge ? WarshPageGeometry.enlargedJpegQuality : 90,
      );
      if (image == null) {
        throw StateError('pdfx render returned null');
      }
      var bytes = image.bytes;
      var shownEnlarged = enlarge;
      if (enlarge) {
        // عند أي فشل/مهلة في إعادة الصياغة تبقى الصورة
        // الأصلية وتُعرض — لا صفحة بيضاء عالقة أبدًا.
        try {
          final profile = mushafProfileFor(session.book.id);
          final greenRing = profile?.frame == MushafFrameKind.green
              ? await loadWarshRingImage()
              : null;
          final starRing = profile?.frame == MushafFrameKind.blueStar
              ? await loadStarRingImage()
              : null;
          final enlarged = await _timed(
              session,
              enlargeMushafPage(
                session.book.id,
                bytes,
                greenRing: greenRing,
                starRing: starRing,
                options: PageRenderOptions(
                  keywordsShown: keywordsShownNotifier.value,
                ),
                page: pageNumber,
              ),
              const Duration(seconds: 15));
          if (enlarged != null) {
            bytes = enlarged;
          } else {
            shownEnlarged = false;
          }
        } catch (_) {
          shownEnlarged = false;
        }
      }
      session.cache[pageNumber] = bytes;
      _pruneCache(session);
      session.cacheTick.value++;
      // حفظ على القرص بصيغتها المعروضة فعلًا: فتح الصفحة
      // نفسها بعد ذلك فوري.
      unawaited(PageDiskCache.write(
        session.book.id,
        pageNumber,
        bytes,
        enlarged: shownEnlarged,
        keywordsShown: keywordsShownNotifier.value,
      ));
    } finally {
      await page.close();
    }
  }

  /// يصيّر الصفحة الحالية أولًا ثم جيرانها مسبقًا ليكون
  /// التقليب سلسًا، ويُلغي طلبات بعيدة قديمة من الطابور حتى
  /// لا تحجب صفحة قفز إليها المستخدم (سورة من الفهرس).
  void _precacheAround(_BookSession session, int page) {
    session.renderQueue.removeWhere((p) => (p - page).abs() > 3);
    unawaited(_renderPage(session, page, front: true));
    for (final p in <int>[page + 1, page - 1, page + 2, page - 2]) {
      if (p >= session.book.firstPage && p <= session.book.lastPage) {
        unawaited(_renderPage(session, p));
      }
    }
  }

  /// يحتفظ فقط بالصفحات القريبة من الصفحة الحالية.
  void _pruneCache(_BookSession session) {
    if (session.cache.length <= _maxCachedPages) return;
    final keep = <int>{
      for (var p = _currentPage - 7; p <= _currentPage + 7; p++) p,
    };
    session.cache.removeWhere((page, _) => !keep.contains(page));
  }

  void _onPageChanged(int index) {
    // فهرس الـ PageView صفرِيّ داخل نطاق الكتاب؛ الرقم المطلق
    // = الفهرس + firstPage (للتحفة مثلًا: فهرس 0 = صفحة 13).
    final page = index + _primary.book.firstPage;
    // حدث قديم من PageView أُعيد بناؤه (إنهاء المقارنة مثلًا):
    // المتحكم استعاد صفحة إنشاء جلسته، وهي ليست الصفحة
    // الحالية. يُتجاهل تمامًا — لا اعتماد ولا حفظ آخر موضع
    // ولا تصفير تمرير — ويُعاد تثبيت الصفحة المطلوبة.
    if (shouldIgnoreStalePageChange(
      incomingPage: page,
      restoringPage: _restoringPage,
    )) {
      _scheduleRestorePage(_restoringPage!);
      return;
    }
    if (_restoringPage == page) {
      _restoringPage = null;
      _restoringSession = null;
    }
    if (page == _currentPage) return;
    setState(() {
      _currentPage = page;
    });
    _saveLastPage(_primary.book.id, page);
    final secondary = _secondary;
    if (secondary != null) {
      _saveLastPage(secondary.book.id, page);
    }
    // مزامنة الجلستين مع الصفحة الجديدة: أيًّا كانت الجلسة التي
    // سحبها المستخدم، تُقفز الأخرى لنفس الصفحة بلا أنيميشن حتى لا
    // تتصارع حركتها مع حركة السحب الحالية. (الإرجاع المبكر أعلاه
    // يمنع التكرار اللانهائي: القفزة تُطلق onPageChanged ثانيةً
    // بنفس الصفحة فيعود فورًا.)
    if (_primary.controller.hasClients &&
        _primary.controller.page?.round() != index) {
      _primary.controller.jumpToPage(index);
    }
    if (secondary != null &&
        secondary.controller.hasClients &&
        secondary.controller.page?.round() != index) {
      secondary.controller.jumpToPage(index);
    }
    _precacheAround(_primary, page);
    if (secondary != null) _precacheAround(secondary, page);
    // تقليب أسهم المقارنة يحفظ موضع التمرير بالضبط في
    // النصفين؛ أي تقليب/قفزة أخرى تبدأ الصفحة من أعلاها.
    if (_pendingCompareScroll?.page == page) {
      _scheduleCompareScrollRestore();
    } else if (secondary != null) {
      _resetCompareScroll();
    }
  }

  /// تثبيت القارئ على [page] بعد إعادة بناء PageView (إنهاء
  /// المقارنة أو بدؤها أو تدويرها): المتحكم المنفصل أثناء
  /// المقارنة العمودية يستعيد عند إعادة ارتباطه صفحة إنشاء
  /// الجلسة لا الصفحة الحالية، فتُفرض الصفحة الحالية صراحة
  /// بعد إطار الرسم، وتُتجاهل أحداث الصفحة القديمة حتى
  /// يستقر التثبيت (انظر [shouldIgnoreStalePageChange]).
  void _scheduleRestorePage(int page) {
    final session = _primary;
    _restoringPage = page;
    _restoringSession = session;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_primary, session)) {
        if (identical(_restoringSession, session)) {
          _restoringPage = null;
          _restoringSession = null;
        }
        return;
      }
      for (final s in <_BookSession>[
        _primary,
        if (_secondary != null) _secondary!,
      ]) {
        if (s.controller.hasClients &&
            s.controller.page?.round() != page - s.book.firstPage) {
          s.controller.jumpToPage(page - s.book.firstPage);
        }
      }
      // إن لم يصل حدث onPageChanged بالصفحة المطلوبة (كانت
      // الصفحة صحيحة أصلًا أو المتحكم منفصلًا عموديًا) يُرفع
      // حارس التثبيت بعد إطار آخر حتى لا يحجب تقليبًا حقيقيًا.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(_restoringSession, session) && _restoringPage == page) {
          _restoringPage = null;
          _restoringSession = null;
        }
      });
    });
  }

  /// الانتقال إلى [page]. عند [preserveCompareScroll] (أسهم
  /// أسفل الشاشة أثناء المقارنة) تُحفظ إزاحتا تمرير النصفين
  /// بالضبط وتُستعادان على الصفحة الجديدة، فلا تقفز القراءة
  /// لأعلى الصفحة؛ غير ذلك تبدأ الصفحة الجديدة من أعلاها.
  void _goToPage(int page, {bool preserveCompareScroll = false}) {
    // أي طلب خارج النطاق يُقصّ إلى أقرب صفحة فيه (لا وصول
    // لصفحة الملحق 12 من أي قارئ، ولا تجاوز لآخر صفحة).
    final target = _primary.book.clampPage(page);
    final secondary = _secondary;
    if (preserveCompareScroll && secondary != null) {
      final plan = planCompareArrowFlip(
        currentPage: _currentPage,
        delta: target - _currentPage,
        firstPage: _primary.book.firstPage,
        lastPage: _primary.book.lastPage,
        primaryOffset: _compareScrollPrimary.hasClients
            ? _compareScrollPrimary.offset
            : _lastCompareOffsetPrimary,
        secondaryOffset: _compareScrollSecondary.hasClients
            ? _compareScrollSecondary.offset
            : _lastCompareOffsetSecondary,
      );
      _pendingCompareScroll = _PendingCompareScroll(
        page: plan.targetPage,
        primaryOffset: plan.primaryOffset,
        secondaryOffset: plan.secondaryOffset,
      );
    }
    FocusScope.of(context).unfocus();
    // جهّز الصفحة الهدف وجيرانها قبل القفز إليها.
    _precacheAround(_primary, target);
    if (secondary != null) _precacheAround(secondary, target);
    if (_primary.controller.hasClients) {
      if ((target - _currentPage).abs() > 2) {
        // قفزة بعيدة (سورة/علامة/باب): فورية بلا أنيميشن يمرّ
        // بصفحات وسيطة تُصيَّر في الطريق فيبدو تحميلًا.
        _primary.controller.jumpToPage(target - _primary.book.firstPage);
      } else {
        _primary.controller.animateToPage(
          target - _primary.book.firstPage,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    } else {
      // لا PageView مرتبطًا (المقارنة العمودية: النصفان تمرير
      // رأسي، أو الـ PDF لم يُفتح بعد): حدّث الحالة مباشرة،
      // ويثبّت _openSession/_scheduleRestorePage الصفحة عند
      // ارتباط المتحكم.
      setState(() => _currentPage = target);
      _saveLastPage(_primary.book.id, target);
      if (secondary != null) _saveLastPage(secondary.book.id, target);
    }
    if (secondary != null && secondary.controller.hasClients) {
      secondary.controller.jumpToPage(target - secondary.book.firstPage);
    }
    if (secondary != null) {
      if (preserveCompareScroll) {
        _scheduleCompareScrollRestore();
      } else {
        // قفزة/تقليب غير الأسهم: الصفحة الجديدة من أعلاها.
        _resetCompareScroll();
      }
    }
  }

  /// حوار "الانتقال إلى صفحة" من الدايرة العائمة: حقل رقم
  /// + زرار "اذهب"، مع التحقق داخل نطاق الكتاب ورسالة خطأ
  /// واضحة داخل الحوار نفسه إن كان الرقم خارج النطاق.
  void _showGoToPageDialog() {
    showDialog<int>(
      context: context,
      builder: (context) => _GoToPageDialog(
        currentPage: _currentPage,
        firstPage: _firstPage,
        lastPage: _lastPage,
      ),
    ).then((page) {
      if (page != null && mounted) _goToPage(page);
    });
  }

  Future<void> _setBookmark(BookmarkKind kind) async {
    await BookmarkStore.set(kind, _primary.book.id, _currentPage);
    await _loadBookmarks();
    WidgetSync.sync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم حفظ ${kind.label}: ${_primary.book.title} — صفحة $_currentPage',
          ),
        ),
      );
    }
  }

  /// الإشارة المحفوظة من نوع [kind] (أو null).
  Bookmark? _bookmarkOf(BookmarkKind kind) {
    switch (kind) {
      case BookmarkKind.mark1:
        return _mark1;
      case BookmarkKind.mark2:
        return _mark2;
      case BookmarkKind.wird:
        return _wird;
      case BookmarkKind.ijazah:
        return _ijazah;
    }
  }

  void _jumpToBookmark(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    if (book == null) return;
    if (book.id == _primary.book.id || book.id == _secondary?.book.id) {
      _goToPage(bookmark.page);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(book: book, initialPage: bookmark.page),
      ),
    );
  }

  String _bookmarkLabel(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    final name = book?.title ?? '';
    return '$name — صفحة ${bookmark.page}';
  }

  /// عنصر في قائمة العلامات: أيقونة إشارة بلون نوعها المميّز + نص.
  PopupMenuItem<String> _bookmarkMenuItem({
    required String value,
    required BookmarkKind kind,
    required String text,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(Icons.bookmark, color: Color(kind.colorValue), size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  // ---------- وضع ملء الشاشة ----------

  /// دخول ملء الشاشة: من زراره أسفل الشاشة فقط. يُخفي أشرطة
  /// النظام وأشرطة الواجهة معًا.
  void _enterFullScreen() {
    setState(() {
      _fullScreen = true;
      _chromeVisible = false;
      _pickerOpen = false;
    });
  }

  /// الخروج من ملء الشاشة: من زراره أسفل يمين الشاشة فقط.
  /// الضغطة على الصفحة أثناء ملء الشاشة لا تفعل شيئًا.
  void _exitFullScreen() {
    if (!_fullScreen) return;
    setState(() {
      _fullScreen = false;
      _chromeVisible = true;
    });
  }

  /// ضغطة واحدة على الصفحة خارج ملء الشاشة: إظهار أشرطة
  /// الواجهة أو إخفاؤها بالتناوب. أثناء ملء الشاشة لا تفعل
  /// الضغطة شيئًا (الخروج بزراره فقط، والتقليب بالسحب كما
  /// هو)؛ وإن كانت قائمة اختيار الرواية مفتوحة أغلقتها فقط.
  void _toggleChrome() {
    if (_fullScreen && !_pickerOpen) return;
    setState(() {
      if (_pickerOpen) {
        _pickerOpen = false;
        return;
      }
      _chromeVisible = !_chromeVisible;
    });
  }

  /// يطبّق وضع أشرطة النظام: مخفية في ملء الشاشة وحده (من
  /// زراره فقط — لا التدوير ولا المقارنة يخفيانها)، ولا
  /// يستدعي النظام إلا عند التغيّر.
  void _applyUiMode() {
    final mode =
        _fullScreen ? SystemUiMode.immersiveSticky : SystemUiMode.manual;
    if (_appliedUiMode == mode) return;
    _appliedUiMode = mode;
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  // ---------- وضع المقارنة ----------

  /// يفتح قائمة اختيار الرواية الثانية للمقارنة: شريط منسدل
  /// صغير (في شريط المقارنة عند وجود مقارنة، وإلا أعلى الجسم).
  void _pickCompareBook() {
    setState(() {
      _pickerForMain = false;
      _pickerOpen = true;
    });
  }

  /// يبدّل حالة قائمة اختيار الرواية المنسدلة (لاسم مضغوط بعينه).
  void _togglePicker({required bool forMain}) {
    setState(() {
      if (_pickerOpen && _pickerForMain == forMain) {
        _pickerOpen = false;
      } else {
        _pickerForMain = forMain;
        _pickerOpen = true;
      }
    });
  }

  /// يفرض على جلستي المقارنة الوقوف على الصفحة الحالية نفسها
  /// (بعد إطار الرسم التالي، حتى بعد إعادة بناء الصفحات)، مع
  /// تجاهل أي حدث صفحة قديم من متحكم أُعيد ارتباطه.
  void _syncCompareToCurrentPage() {
    _scheduleRestorePage(_currentPage);
  }

  /// يبدّل إحدى روايتي المقارنة بأخرى، على نفس الصفحة الحالية.
  void _changeCompareBook(Book book, {required bool forMain}) {
    if (forMain) {
      if (book.id == _primary.book.id) {
        setState(() => _pickerOpen = false);
        return;
      }
      final old = _primary;
      final session = _BookSession(book, _currentPage);
      old.dispose();
      setState(() {
        _primary = session;
        _pickerOpen = false;
      });
      _saveLastPage(book.id, _currentPage);
      _openSession(session);
      _syncCompareToCurrentPage();
    } else {
      final secondary = _secondary;
      if (secondary == null || book.id == secondary.book.id) {
        setState(() => _pickerOpen = false);
        return;
      }
      _startCompare(book);
    }
  }

  /// يبدّل الكتاب المفتوح بكتاب تانٍ في نفس القارئ. الصفحة
  /// الحالية تُقصّ إلى نطاق الكتاب الجديد (مثلًا: التبديل من
  /// الشاطبية صفحة 50 إلى الجزرية يفتح على 11 لا على 50).
  void _switchBook(Book book) {
    if (book.id == _primary.book.id) return;
    _exitCompare();
    // الجلسة الأساسية ستُستبدل: لا حارس تثبيت ولا استعادة
    // تمرير من المقارنة المنتهية يمسّ الكتاب الجديد.
    _restoringPage = null;
    _restoringSession = null;
    _pendingCompareScroll = null;
    final page = book.clampPage(_currentPage);
    final old = _primary;
    final session = _BookSession(book, page);
    old.dispose();
    setState(() {
      _primary = session;
      _currentPage = page;
    });
    _saveLastPage(book.id, page);
    _openSession(session);
  }

  /// تنفيذ اختيار من قائمة التنقّل السريع المنزلقة.
  void _quickNavAction(String value) {
    setState(() => _quickMenuOpen = false);
    switch (value) {
      case 'home':
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 'switch':
        _showSwitchBookDialog();
      case 'switch_matn':
        _showSwitchMatnDialog();
      case 'surah':
        _showSurahDialog();
      case 'chapters':
        _showChapters();
      case 'goto':
        _showGoToPageDialog();
    }
  }

  /// لوحة قائمة التنقّل السريع: تنزلق من أسفل الشاشة فوق
  /// الشريط السفلي بحركة ناعمة عند ضغط السهم الأوسط،
  /// وتنزلق مغلقة عند ضغطه ثانية (السهم ينقلب معها).
  Widget _buildQuickMenuPanel() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isMushaf = _primary.book.isMushaf;
    final items = <(String, IconData, String)>[
      ('home', Icons.home, 'القائمة الرئيسية'),
      if (isMushaf) ('switch', Icons.swap_horiz, 'رواية أخرى'),
      if (!isMushaf) ('switch_matn', Icons.swap_horiz, 'متن آخر'),
      if (isMushaf) ('surah', Icons.menu_book, 'سورة أخرى'),
      if (!isMushaf) ('chapters', Icons.list, 'تصفح الأبواب'),
      ('goto', Icons.pin, 'الانتقال إلى صفحة'),
    ];
    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.bottomCenter,
      child: !_quickMenuOpen
          ? const SizedBox(width: double.infinity, height: 0)
          : Container(
              width: double.infinity,
              decoration: BoxDecoration(
                // معتمة بلون الثيم دائمًا: البلر لا يمسّ القوائم.
                color: dark
                    ? Theme.of(context).colorScheme.surface
                    : const Color(0xFFF5F5F0),
                border: Border(
                  top: BorderSide(
                    color: dark
                        ? Theme.of(context).colorScheme.primary
                        : const Color(0xFF0B6B4F),
                    width: 1.5,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (value, icon, label) in items)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        icon,
                        color: dark
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0xFF0B6B4F),
                      ),
                      title: Text(label),
                      onTap: () => _quickNavAction(value),
                    ),
                ],
              ),
            ),
    );
  }

  /// قائمة المتون الثلاثة للتبديل السريع داخل قارئ متن.
  void _showSwitchMatnDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('اختر متنًا'),
          content: SizedBox(
            width: double.maxFinite,
            // 280 تكفي المتون الثلاثة (كل صف سطران) بلا تمرير:
            // بـ 220 كان الصف الثالث يلامس حافة الصندوق فيُقصّ
            // مركزه عن منطقة اللمس.
            height: 280,
            child: ListView.separated(
              itemCount: mutun.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final book = mutun[index];
                return ListTile(
                  dense: true,
                  title: Text(book.title),
                  subtitle: Text(book.subtitle),
                  selected: book.id == _primary.book.id,
                  onTap: () {
                    Navigator.of(context).pop();
                    _switchBook(book);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        );
      },
    );
  }

  /// قائمة السور الـ 114 للقفز إلى بداية سورة في المصحف.
  void _showSurahDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        final currentSurah = surahNameForPage(_currentPage);
        return AlertDialog(
          title: const Text('اختر سورة'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: ListView.separated(
              itemCount: surahs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final surah = surahs[index];
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF0B6B4F),
                    foregroundColor: Colors.white,
                    child: Text('${surah.number}'),
                  ),
                  title: Text(surah.name),
                  subtitle: Text(
                    '${surah.type} • ${surah.ayahs} آية • صفحة ${surah.startPage}',
                  ),
                  selected: surah.name == currentSurah,
                  onTap: () {
                    Navigator.of(context).pop();
                    _goToPage(surah.startPage);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        );
      },
    );
  }

  /// قائمة روايات مضغوطة للتبديل السريع داخل القارئ.
  void _showSwitchBookDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('اختر رواية'),
          content: SizedBox(
            width: double.maxFinite,
            height: 420,
            child: ListView.separated(
              itemCount: mushafs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final book = mushafs[index];
                return ListTile(
                  dense: true,
                  title: Text(book.title),
                  subtitle: Text(book.subtitle),
                  selected: book.id == _primary.book.id,
                  onTap: () {
                    Navigator.of(context).pop();
                    _switchBook(book);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        );
      },
    );
  }

  void _startCompare(Book book) {
    final oldSecondary = _secondary;
    final session = _BookSession(book, _currentPage);
    setState(() {
      _secondary = session;
      _pickerOpen = false;
    });
    // إتلاف الجلسة القديمة بعد إعادة البناء حتى لا يُتلف
    // متحكم ما زال مرتبطًا بصفحة معروضة.
    if (oldSecondary != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldSecondary.dispose();
      });
    }
    _openSession(session);
    // المقارنة تبدأ من نفس الصفحة الواقف عليها، للطرفين.
    _syncCompareToCurrentPage();
    _resetCompareScroll();
  }

  /// يبدّل الجانبين: الرواية الثانية تصبح الأساسية يمينًا والعكس.
  void _swapCompare() {
    final secondary = _secondary;
    if (secondary == null) return;
    setState(() {
      _secondary = _primary;
      _primary = secondary;
    });
    _syncCompareToCurrentPage();
    _resetCompareScroll();
  }

  /// إنهاء المقارنة: يبقى القارئ على الصفحة الحالية نفسها
  /// بالضبط — لا بداية سورة ولا رجوع صفحات. (الخلل القديم:
  /// PageView المعاد بناؤه كان يستعيد صفحة إنشاء الجلسة من
  /// المتحكم المنفصل أثناء المقارنة العمودية؛ الآن تُثبَّت
  /// الصفحة الحالية صراحة وتُتجاهل أحداث الصفحة القديمة.)
  void _exitCompare() {
    final secondary = _secondary;
    if (secondary == null) return;
    final restorePage = compareExitRestorePage(
      currentPage: _currentPage,
      firstPage: _primary.book.firstPage,
      lastPage: _primary.book.lastPage,
    );
    _pendingCompareScroll = null;
    setState(() {
      _secondary = null;
      _pickerOpen = false;
      _currentPage = restorePage;
    });
    // إتلاف جلسة الطرف الثاني بعد إعادة البناء (متحكمها قد
    // يكون مرتبطًا بصفحة معروضة أفقيًا حتى هذه اللحظة).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      secondary.dispose();
    });
    _scheduleRestorePage(restorePage);
    _precacheAround(_primary, restorePage);
  }

  // ---------- فهرس أبواب المتن ----------

  void _showChapters() {
    final chapters = _primary.book.chapters;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'فهرس الأبواب',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    itemCount: chapters.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final chapter = chapters[index];
                      return ListTile(
                        title: Text(
                          chapter.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('صفحة ${chapter.page}'),
                        trailing: const Icon(
                          Icons.chevron_left,
                          color: Color(0xFFC9A227),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          _goToPage(chapter.page);
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final secondary = _secondary;
    final orientation = MediaQuery.of(context).orientation;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // أشرطة الواجهة تظهر وتختفي بضغطة على الصفحة وحدها؛
    // ملء الشاشة (أشرطة النظام) من زراره أسفل الشاشة فقط،
    // فلا التدوير ولا المقارنة الأفقية يدخلانه تلقائيًا.
    final hideChrome = !_chromeVisible;
    _applyUiMode();
    // عند التدوير أثناء المقارنة: ثبّت الصفحتين على الصفحة الحالية.
    if (_lastOrientation != null &&
        _lastOrientation != orientation &&
        secondary != null) {
      _syncCompareToCurrentPage();
    }
    _lastOrientation = orientation;
    // في المقارنة يظهر اسم الكتاب الأساسي في الشريط العلوي،
    // واسم السورة الحيّ في شريط المقارنة نفسه (لا تكرار).
    // خارج المقارنة: العنوان حيّ دائمًا من الصفحة المعروضة
    // فعلًا (سورة الصفحة الحالية للمصحف، وباب الصفحة الحالية
    // للمتن) ويتحدث مع كل تقليبة — لا يثبت على ما اختير من
    // الفهرس (خطأ أبلغ عنه يوسف 2026-12-12). widget.title
    // لم يعد يُستخدم لهذا السبب.
    final appBarTitle = secondary != null
        ? _primary.book.title
        : _primary.book.isMushaf
            ? 'سورة ${surahNameForPage(_currentPage)}'
            : (chapterNameForPage(_primary.book, _currentPage) ??
                _primary.book.title);

    return Scaffold(
      // إطار الواجهة حول الصفحة: رمادي غامق في الليلي (الصفحة
      // نفسها لا تتغير)، وأبيض في النهاري للمصحف (الصفحة
      // بيضاء دائمًا)، ورمادي فاتح للمتون.
      // معتمة دائمًا (لا شفافية ولا بلر حول الصفحة): الشفافية
      // كانت تُظهر شاشة الفهرس خلف القارئ أثناء الانتقال.
      // ليلي: لون خلفية الثيم نفسه لا scaffold الشفاف.
      backgroundColor: dark
          ? Theme.of(context).colorScheme.surface
          : _primary.book.isMushaf
              ? UiPrefsStore.pageWhite
              : const Color(0xFFF2F3F5),
      appBar: hideChrome
          ? null
          : AppBar(
              // هيدر معتم بلون الثيم (أخضر نهاريًا) وعنوان حاد:
              // البلر/الشفافية كانا يبيّضانه ويبهتان العنوان.
              backgroundColor: dark
                  ? Theme.of(context).colorScheme.surface
                  : const Color(0xFF0B6B4F),
              foregroundColor:
                  dark ? Theme.of(context).colorScheme.primary : Colors.white,
              title: (secondary == null &&
                      _primary.book.isMushaf &&
                      riwayaSubtitleNotifier.value)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          appBarTitle,
                          style: const TextStyle(height: 1.05),
                        ),
                        Text(
                          '(${_primary.book.title})',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.05,
                            fontWeight: FontWeight.normal,
                            color: dark
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : Colors.white70,
                          ),
                        ),
                      ],
                    )
                  : Text(appBarTitle),
              actions: [
                if (!_primary.book.isMushaf) ...[
                  IconButton(
                    icon: const Icon(Icons.menu_book),
                    tooltip: 'شرح الصفحة',
                    onPressed: () => showSharhSheet(
                      context,
                      book: _primary.book,
                      page: _currentPage,
                    ),
                  ),
                  MatnListenButton(
                    matnId: _primary.book.id,
                    page: _currentPage,
                  ),
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'ابحث في المتون',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MutunSearchScreen(),
                        ),
                      );
                    },
                  ),
                ],
                // «الشواهد»: تظهر فقط لروايات القراءات السبع في
                // الشاطبية حيث توجد بيانات مدققة من شرح الوافي،
                // وتختفي تمامًا في غيرها (2026-12-29).
                if (secondary == null &&
                    shawahidAvailable(_primary.book.id, _currentPage))
                  TextButton(
                    onPressed: () => showShawahidSheet(
                      context,
                      bookId: _primary.book.id,
                      bookTitle: _primary.book.title,
                      page: _currentPage,
                    ),
                    child: const Text(
                      'الشواهد',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (_primary.book.isMushaf && secondary == null)
                  IconButton(
                    icon: const Icon(Icons.compare_arrows),
                    tooltip: 'قارن مع رواية تانية',
                    onPressed: _pickCompareBook,
                  ),
                if (_primary.book.chapters.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.list),
                    tooltip: 'فهرس الأبواب',
                    onPressed: _showChapters,
                  ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.bookmark),
                  tooltip: 'العلامات',
                  onSelected: (value) async {
                    switch (value) {
                      case 'set_mark1':
                        await _setBookmark(BookmarkKind.mark1);
                      case 'set_mark2':
                        await _setBookmark(BookmarkKind.mark2);
                      case 'set_wird':
                        await _setBookmark(BookmarkKind.wird);
                      case 'set_ijazah':
                        await _setBookmark(BookmarkKind.ijazah);
                      case 'go_mark1':
                        if (_mark1 != null) _jumpToBookmark(_mark1!);
                      case 'go_mark2':
                        if (_mark2 != null) _jumpToBookmark(_mark2!);
                      case 'go_wird':
                        if (_wird != null) _jumpToBookmark(_wird!);
                      case 'go_ijazah':
                        if (_ijazah != null) _jumpToBookmark(_ijazah!);
                    }
                  },
                  itemBuilder: (context) => <PopupMenuEntry<String>>[
                    // قسم الحفظ: بلا أرقام صفحات (طلب يوسف
                    // 2026-12-12 — الرقم كان يظهر قبل الحفظ أصلًا).
                    for (final kind in BookmarkKind.values)
                      _bookmarkMenuItem(
                        value: 'set_${kind.name}',
                        kind: kind,
                        text: 'حفظ ${kind.label} هنا',
                      ),
                    // خط فاصل + عنوان «المتابعة:» بين قسم الحفظ
                    // وعلامات المتابعة المحفوظة تحته.
                    if (BookmarkKind.values
                        .any((kind) => _bookmarkOf(kind) != null)) ...[
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        enabled: false,
                        child: Text(
                          'المتابعة:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                    for (final kind in BookmarkKind.values)
                      if (_bookmarkOf(kind) != null)
                        _bookmarkMenuItem(
                          value: 'go_${kind.name}',
                          kind: kind,
                          text:
                              'متابعة ${kind.label}: ${_bookmarkLabel(_bookmarkOf(kind)!)}',
                        ),
                  ],
                ),
              ],
            ),
      body: Stack(
        children: [
          Column(
            children: [
              // قائمة اختيار الرواية (قبل بدء المقارنة): منسدلة أعلى الجسم.
              if (_pickerOpen && secondary == null) _buildComparePicker(),
              Expanded(child: _buildReaderBody(hideChrome: hideChrome)),
              if (!hideChrome) _buildBottomControls(),
            ],
          ),
          // سهم القائمة الأوسط: قبة نصف دائرية قاعدتها المسطحة
          // على الخط الأزرق عند الحافة العليا للشريط السفلي
          // بالضبط (ارتفاع الشريط 48 + حافة الأمان السفلية).
          if (!hideChrome)
            Positioned(
              left: 0,
              right: 0,
              bottom: 47 + MediaQuery.of(context).padding.bottom,
              child: Center(
                child: Material(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFF0B6B4F),
                  elevation: 3,
                  clipBehavior: Clip.antiAlias,
                  shape: const SemicircleDomeBorder(),
                  child: InkWell(
                    customBorder: const SemicircleDomeBorder(),
                    onTap: () =>
                        setState(() => _quickMenuOpen = !_quickMenuOpen),
                    child: SizedBox(
                      width: 56,
                      height: 28,
                      child: Align(
                        alignment: const Alignment(0, 0.55),
                        child: AnimatedRotation(
                          turns: _quickMenuOpen ? 0.5 : 0,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeInOutCubic,
                          child: const Icon(
                            Icons.keyboard_arrow_up,
                            // أبيض دائمًا (خلفية السقالة شفافة
                            // منذ v2.14 فلا تصلح لونًا أماميًا).
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // زرار الخروج من ملء الشاشة أسفل يمين الشاشة، وهو
          // وحده مخرج ملء الشاشة؛ ضغطة الصفحة لا تخرج منه.
          if (_fullScreen && hideChrome)
            Positioned(
              bottom: 16,
              right: 16,
              child: SafeArea(
                top: false,
                child: Material(
                  color: Colors.black45,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(
                      Icons.fullscreen_exit,
                      color: Colors.white,
                    ),
                    tooltip: 'الخروج من ملء الشاشة',
                    onPressed: _exitFullScreen,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// شريط الزوم السفلي فقط، ملاصق لأسفل الشاشة حيث كان الشريط
  /// الأخضر: تلت تربع المسافة للزوم (ملء الشاشة + التكبير +
  /// الشريط + التصغير)، وربع المسافة لزراري التقليب (سهم يمين
  /// وسهم شمال جنب بعض، بلا رقم صفحة) في ركن لوحدهما.
  /// الشريط الأخضر (التنقّل بين الصفحات وحقل رقم الصفحة وزرار
  /// "اذهب") أُزيل نهائيًا؛ الانتقال لصفحة صار من الدايرة
  /// العائمة، والمساحة المحرَّرة تكبّر الصفحة المعروضة
  /// (الجسم Expanded فيمتد تلقائيًا).
  ///
  /// سلاسة الشريط: الشريط مستمر بلا تقسيمات (divisions)؛
  /// التقسيمات الـ 30 السابقة كانت تجعل السحب يقفز بين 30
  /// نقطة ثابتة (0.1× كل قفزة) فيبدو السحب متصلّبًا "كشدّ حبل"،
  /// وكل قفزة كانت تعيد ضبط مصفوفة التكبير وتفقد موضع التحريك.
  /// الآن السحب مستمر، وتغيير التكبير يُكبّر حول مركز الشاشة
  /// مع الحفاظ على موضع التحريك (انظر _onExternalZoom).
  Widget _buildBottomControls() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final green = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildQuickMenuPanel(),
        Container(
          decoration: BoxDecoration(
            // شريط الزوم معتم واضح بلون الثيم، بلا بلر/شفافية.
            color: dark
                ? Theme.of(context).colorScheme.surface
                : const Color(0xFFF5F5F0),
            border: Border(
              top: BorderSide(
                color: dark
                    ? Theme.of(context).colorScheme.secondary
                    : const Color(0xFF0B6B4F),
                width: 2,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: SafeArea(
            top: false,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            tooltip: 'الصفحة السابقة',
                            color: green,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            // أسهم التقليب أثناء المقارنة تحفظ موضع
                            // التمرير بالضبط في النصفين على الصفحة
                            // الجديدة.
                            onPressed: () => _goToPage(
                              _currentPage - 1,
                              preserveCompareScroll: _secondary != null,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            tooltip: 'الصفحة التالية',
                            color: green,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            onPressed: () => _goToPage(
                              _currentPage + 1,
                              preserveCompareScroll: _secondary != null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          // زرار ملء الشاشة أسفل الشاشة: الدخول والخروج
                          // منه به وحده (الضغطة على الصفحة للأشرطة فقط).
                          IconButton(
                            icon: Icon(
                              _fullScreen
                                  ? Icons.fullscreen_exit
                                  : Icons.fullscreen,
                            ),
                            tooltip: _fullScreen
                                ? 'الخروج من ملء الشاشة'
                                : 'ملء الشاشة',
                            color: green,
                            onPressed: _fullScreen
                                ? _exitFullScreen
                                : _enterFullScreen,
                          ),
                          IconButton(
                            icon: const Icon(Icons.zoom_in),
                            tooltip: 'تكبير',
                            color: green,
                            onPressed: () {
                              final next =
                                  (_zoomScale.value + 0.5).clamp(1.0, 4.0);
                              _zoomScale.value = next;
                            },
                          ),
                          Expanded(
                            child: ValueListenableBuilder<double>(
                              valueListenable: _zoomScale,
                              builder: (context, scale, _) {
                                return Slider(
                                  value: scale,
                                  min: 1.0,
                                  max: 4.0,
                                  activeColor: green,
                                  onChanged: (v) => _zoomScale.value = v,
                                );
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.zoom_out),
                            tooltip: 'تصغير',
                            color: green,
                            onPressed: () => _zoomScale.value = 1.0,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReaderBody({required bool hideChrome}) {
    if (_primary.loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_primary.loadError!, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                setState(() => _primary.loadError = null);
                _openSession(_primary);
              },
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    final secondary = _secondary;
    // لا شاشة تحميل أثناء فتح المستند: الصفحات تُعرض من ذاكرة
    // القرص فورًا إن وُجدت، والمستند يُفتح بالتوازي للصفحات
    // التي لم تُصيَّر بعد (انظر _renderPage).
    if (secondary == null) {
      return _buildBookView(_primary);
    }
    // وضع المقارنة: شريط موحّد فوق (سورة ← الروايتان ← الأزرار)
    // ملاصق للمحتوى تحته بلا رفع.
    // - عموديًا: الصفحتان فوق/تحت (الأساسية فوق والثانية تحت)،
    //   كل صفحة مكبَّرة لعرض الشاشة كاملًا ويُمرَّر رأسيًا داخل
    //   نصفها، والتمرير متزامن بين النصفين.
    // - أفقيًا: الصفحتان جنبًا إلى جنب كما كانتا.
    final portrait = MediaQuery.of(context).orientation == Orientation.portrait;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        if (!hideChrome) _buildCompareHeader(),
        Expanded(
          child: portrait
              ? Column(
                  children: [
                    Expanded(
                      child: _buildComparePortraitPane(
                        _primary,
                        isMain: true,
                      ),
                    ),
                    Divider(
                      height: 2,
                      thickness: 2,
                      color: dark
                          ? Theme.of(context).colorScheme.outline
                          : const Color(0xFF0B6B4F),
                    ),
                    Expanded(
                      child: _buildComparePortraitPane(
                        secondary,
                        isMain: false,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _buildCompareHalf(_primary, isMain: true),
                    ),
                    Expanded(
                      child: _buildCompareHalf(secondary, isMain: false),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// نصف المقارنة العمودية (فوق أو تحت): الصفحة الحالية
  /// مكبَّرة لعرض الشاشة كاملًا داخل تمرير رأسي متزامن مع
  /// النصف الآخر؛ السحب الأفقي السريع يقلّب الصفحة للطرفين
  /// (لليمين = التالية، لليسار = السابقة، كالقارئ العادي)، والضغطة تُظهر
  /// الأشرطة وتخفيها.
  Widget _buildComparePortraitPane(
    _BookSession session, {
    required bool isMain,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final delta = compareSwipeDelta(details.primaryVelocity ?? 0);
        if (delta != 0) _goToPage(_currentPage + delta);
      },
      child: _BookPage(
        // مفتاح ثابت بلا رقم صفحة: حالة النصف (وتمريرة الرأسي)
        // تبقى عبر تقليب الصفحات فلا يقفز الموضع، وطلب تصيير
        // الصفحة الجديدة يحدث في didUpdateWidget.
        key: ValueKey<String>(
          'compare-${isMain ? 'main' : 'second'}-${session.book.id}',
        ),
        pageNumber: _currentPage,
        cache: session.cache,
        cacheTick: session.cacheTick,
        zoomScale: _zoomScale,
        onRequestRender: () => _renderPage(session, _currentPage),
        onZoomChanged: (_) {},
        onZoomScaleChanged: (_) {},
        onSingleTap: _toggleChrome,
        // جاهزية صورة الصفحة الجديدة: تطبيق استعادة موضع
        // التمرير المحفوظ إن تأخر تصيير هذا النصف.
        onContentReady: _scheduleCompareScrollRestore,
        keywordsShown: keywordsShownNotifier.value,
        bookId: session.book.id,
        isMushaf: session.book.isMushaf,
        enlarged:
            _enlargedText && isEnlargedPage(session.book.id, _currentPage),
        widthZoom: true,
        scrollController:
            isMain ? _compareScrollPrimary : _compareScrollSecondary,
      ),
    );
  }

  /// شريط المقارنة الموحّد (يجلس ملاصقًا للمحتوى تحته، بلا رفع):
  /// اسم السورة، ثم الروايتان (الأساسية يمينًا والثانية شمالًا)،
  /// ثم أزرار التبديل والتغيير والإنهاء.
  Widget _buildCompareHeader() {
    final secondary = _secondary;
    if (secondary == null) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      // ليلي: أخضر رمادي غامق؛ نهاري: الأخضر.
      color: dark
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : const Color(0xFF0B6B4F),
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'سورة ${surahNameForPage(_currentPage)}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _togglePicker(forMain: true),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // عموديًا: الأساسية فوق والثانية تحت.
                      if (MediaQuery.of(context).orientation ==
                          Orientation.portrait)
                        const Icon(
                          Icons.arrow_upward,
                          color: Colors.white70,
                          size: 14,
                        ),
                      Flexible(
                        child: Text(
                          _primary.book.title,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => _togglePicker(forMain: false),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (MediaQuery.of(context).orientation ==
                          Orientation.portrait)
                        const Icon(
                          Icons.arrow_downward,
                          color: Colors.white70,
                          size: 14,
                        ),
                      Flexible(
                        child: Text(
                          secondary.book.title,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.swap_horiz, color: Colors.white),
                iconSize: 22,
                tooltip: 'تبديل الجانبين',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _swapCompare,
              ),
              const SizedBox(width: 20),
              IconButton(
                icon: const Icon(Icons.compare_arrows, color: Colors.white),
                iconSize: 22,
                tooltip: 'تغيير الرواية الثانية',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _togglePicker(forMain: false),
              ),
              const SizedBox(width: 20),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                iconSize: 22,
                tooltip: 'إنهاء المقارنة',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _exitCompare,
              ),
            ],
          ),
          if (_pickerOpen) _buildComparePicker(),
        ],
      ),
    );
  }

  /// قائمة اختيار رواية منسدلة صغيرة (بدل الورقة السفلية الكبيرة):
  /// تنزل تحت اسم الرواية المضغوط في نفس الشاشة، والاختيار
  /// يبدّل الرواية في مكانها على نفس الصفحة.
  Widget _buildComparePicker() {
    final secondary = _secondary;
    final forMain = _pickerForMain;
    final current = forMain ? _primary.book : secondary?.book;
    final other = forMain ? secondary?.book : _primary.book;
    final candidates =
        mushafs.where((b) => b.id != other?.id).toList(growable: false);
    return Container(
      constraints: const BoxConstraints(maxHeight: 320),
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    forMain
                        ? 'تغيير الرواية الأساسية'
                        : 'تغيير الرواية الثانية',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'إغلاق',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() => _pickerOpen = false),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: candidates.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final book = candidates[index];
                final selected = book.id == current?.id;
                return ListTile(
                  dense: true,
                  selected: selected,
                  title: Text(
                    book.title,
                    style: TextStyle(
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(book.subtitle),
                  trailing: selected
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () {
                    if (secondary == null) {
                      _startCompare(book);
                    } else {
                      _changeCompareBook(book, forMain: forMain);
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// نصف شاشة في وضع المقارنة: الصفحة، وفوقها اسم الرواية
  /// عند التكبير فقط (ليعرف القارئ أيّ مصحف يكبّر).
  Widget _buildCompareHalf(_BookSession session, {required bool isMain}) {
    return Stack(
      children: [
        _buildBookView(session),
        ValueListenableBuilder<bool>(
          valueListenable: _isZoomed,
          builder: (context, zoomed, _) {
            if (!zoomed) return const SizedBox.shrink();
            return Positioned(
              top: 6,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    session.book.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBookView(_BookSession session) {
    // أثناء التكبير يُمنع تقليب الصفحات حتى لا يتعارض مع تحريك الصورة.
    return ValueListenableBuilder<bool>(
      valueListenable: _isZoomed,
      builder: (context, zoomed, _) {
        return PageView.builder(
          controller: session.controller,
          // مثل المصحف الورقي (RTL): السحب لليمين = التالية.
          reverse: false,
          physics: zoomed
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          itemCount: session.book.pageCount,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, index) {
            final pageNumber = index + session.book.firstPage;
            return _BookPage(
              pageNumber: pageNumber,
              cache: session.cache,
              cacheTick: session.cacheTick,
              zoomScale: _zoomScale,
              onRequestRender: () => _renderPage(session, pageNumber),
              onZoomChanged: (zoomedIn) {
                if (_isZoomed.value != zoomedIn) {
                  _isZoomed.value = zoomedIn;
                }
              },
              onZoomScaleChanged: (scale) {
                if ((_zoomScale.value - scale).abs() > 0.01) {
                  _zoomScale.value = scale;
                }
              },
              // ضغطة واحدة على الصفحة تُظهر الأشرطة وتخفيها
              // بالتناوب (لا تدخل ملء الشاشة ولا تخرج منه).
              onSingleTap: _toggleChrome,
              keywordsShown: keywordsShownNotifier.value,
              bookId: session.book.id,
              isMushaf: session.book.isMushaf,
              enlarged:
                  _enlargedText && isEnlargedPage(session.book.id, pageNumber),
              // السحب حتى الحافة أثناء الزوم يقلّب الصفحة؛
              // الصفحة الجديدة تفتح بنفس مستوى الزوم
              // (انظر _BookPageState.initState).
              onFlipNext: () => _goToPage(_currentPage + 1),
              onFlipPrevious: () => _goToPage(_currentPage - 1),
            );
          },
        );
      },
    );
  }
}

/// حوار "الانتقال إلى صفحة": حقل رقم + زرار "اذهب"، يتحقق من
/// الرقم داخل نطاق الكتاب ويُظهر رسالة خطأ داخل الحوار إن كان
/// خارجه، ويعيد رقم الصفحة عند القبول (أو null عند الإلغاء).
///
/// المتحكم ملكٌ لهذا الودجت ويُتلف في dispose() الخاص به —
/// لا في مستقبل showDialog، لأن الحوار يُعاد بناؤه أثناء
/// حركة خروجه، وإتلاف المتحكم قبلها يكسر البناء.
class _GoToPageDialog extends StatefulWidget {
  const _GoToPageDialog({
    required this.currentPage,
    required this.firstPage,
    required this.lastPage,
  });

  final int currentPage;
  final int firstPage;
  final int lastPage;

  @override
  State<_GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<_GoToPageDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.currentPage}');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final validationError = validateGoToPage(
      _controller.text,
      widget.firstPage,
      widget.lastPage,
    );
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    Navigator.of(context).pop(int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('الانتقال إلى صفحة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('من صفحة ${widget.firstPage} إلى صفحة ${widget.lastPage}'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              hintText: 'رقم الصفحة',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFC9A227),
            foregroundColor: Colors.black87,
          ),
          child: const Text('اذهب'),
        ),
      ],
    );
  }
}

/// صفحة واحدة من الكتاب: صورة مصيَّرة مع تكبير باللمس (قرص/نقر مزدوج)
/// أو بشريط الزوم السفلي (يُشارك مستوى التكبير مع كل الصفحات).
///
/// الصورة نفسها لا تُعدَّل أبدًا (لا حرف ولا كلمة) وخلفيتها
/// بيضاء دائمًا؛ إغلاق الكلمات المفتاحية غطاء أبيض فوق
/// شريطها أسفل الصفحة فقط، والوضع الليلي لا يمسّها.
class _BookPage extends StatefulWidget {
  const _BookPage({
    super.key,
    required this.pageNumber,
    required this.cache,
    required this.cacheTick,
    required this.zoomScale,
    required this.onRequestRender,
    required this.onZoomChanged,
    required this.onZoomScaleChanged,
    this.onSingleTap,
    this.onFlipNext,
    this.onFlipPrevious,
    this.onContentReady,
    this.keywordsShown = true,
    this.bookId = '',
    this.isMushaf = false,
    this.enlarged = false,
    this.widthZoom = false,
    this.scrollController,
  });

  final int pageNumber;
  final Map<int, Uint8List> cache;
  final ValueNotifier<int> cacheTick;

  /// مستوى التكبير المشترك (من شريط الزوم أو من القرص).
  final ValueNotifier<double> zoomScale;
  final VoidCallback onRequestRender;
  final ValueChanged<bool> onZoomChanged;

  /// يُستدعى عند تغيّر مستوى التكبير بالقرص/النقر المزدوج.
  final ValueChanged<double> onZoomScaleChanged;

  /// يُستدعى عند ضغطة واحدة (إظهار الأشرطة وإخفاؤها).
  final VoidCallback? onSingleTap;

  /// يُستدعى مرة عند جاهزية صورة الصفحة الحالية للعرض
  /// (لاستعادة موضع تمرير المقارنة المحفوظ بعد التقليب).
  final VoidCallback? onContentReady;

  /// الكلمات المفتاحية مفتوحة (من الإعدادات)؛ إغلاقها يخفي
  /// شريطها أسفل صفحة المصحف.
  final bool keywordsShown;

  /// معرّف الكتاب وهل هو مصحف وهل الصفحة معروضة مكبَّرة النص
  /// (لتحديد موضع شريط الكلمات المفتاحية عند إغلاقها).
  final String bookId;
  final bool isMushaf;
  final bool enlarged;

  /// وضع المقارنة العمودية: الصفحة مكبَّرة لعرض النصف كاملًا
  /// داخل تمرير رأسي (بدل الاحتواء والتكبير بالقرص).
  final bool widthZoom;
  final ScrollController? scrollController;

  /// يُستدعى عند السحب الأفقي أثناء الزوم حتى حافة الصفحة
  /// ثم مواصلة السحب للخارج: التالي/السابق.
  final VoidCallback? onFlipNext;
  final VoidCallback? onFlipPrevious;

  @override
  State<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<_BookPage> {
  final TransformationController _zoomController = TransformationController();
  // التحريك الحر ممنوع إلا بعد التكبير: بدون زوم الصفحة ثابتة
  // والسحب يقلّب الصفحات فقط، أما بعد التكبير فيُسمح بالتحريك
  // للتنقل داخل الصفحة المكبَّرة.
  bool _zoomed = false;

  /// آخر إزاحة أفقية لمصفوفة التكبير (لاكتشاف الوصول لحافة
  /// الصفحة أثناء السحب).
  double _lastTranslationX = 0.0;

  /// مقدار السحب الأفقي "الزائد" بعد الوصول لحافة الصفحة
  /// المكبَّرة (سالب = سحب للشمال/التالي، موجب = سحب لليمين/
  /// السابق)؛ عند انتهاء اللمسة تُقلَّب الصفحة إن تجاوز حدًا.
  double _edgeExcess = 0.0;

  /// نسبة عرض الصورة المصيَّرة إلى ارتفاعها (تُفكّ مرة لكل
  /// صورة) حتى يجلس غطاء الكلمات المفتاحية على موضعه من
  /// الصفحة نفسها لا من الشاشة.
  double _aspect = 0.62;
  Uint8List? _aspectBytes;

  /// آخر صفحة أُعلنت جاهزية صورتها عبر onContentReady.
  int? _readyNotifiedPage;

  /// إعادة طلب التصيير ما دامت الصفحة بلا صورة: شبكة أمان
  /// أخيرة حتى لا يعلق مؤشر التحميل للأبد مهما فشل. سلسلة
  /// مؤقتات أحادية محدودة تُلغى عند إتلاف الصفحة.
  Timer? _retryTimer;
  int _retryCount = 0;

  void _scheduleRenderRetry() {
    _retryTimer?.cancel();
    if (_retryCount >= 10) return;
    _retryTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || widget.cache.containsKey(widget.pageNumber)) return;
      _retryCount++;
      widget.onRequestRender();
      _scheduleRenderRetry();
    });
  }

  @override
  void initState() {
    super.initState();
    widget.onRequestRender();
    _scheduleRenderRetry();
    // تبدأ الصفحة الجديدة بمستوى التكبير الحالي (يستمر عبر الصفحات).
    final initial = widget.zoomScale.value;
    if (initial > 1.01) {
      _zoomController.value = Matrix4.diagonal3Values(initial, initial, 1.0);
      _zoomed = true;
    }
    _zoomController.addListener(_onZoomChanged);
    widget.zoomScale.addListener(_onExternalZoom);
  }

  @override
  void didUpdateWidget(_BookPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // نصف المقارنة ثابت المفتاح عبر الصفحات (حفظ موضع
    // التمرير): صفحة/كتاب جديد يعني طلب تصيير جديد، مع
    // بقاء نسبة العرض القديمة مؤقتًا حتى لا يقفز ارتفاع
    // المحتوى وموضع التمرير قبل فكّ صورة الصفحة الجديدة.
    if (oldWidget.pageNumber != widget.pageNumber ||
        oldWidget.bookId != widget.bookId) {
      _readyNotifiedPage = null;
      _retryCount = 0;
      widget.onRequestRender();
      _scheduleRenderRetry();
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _zoomController.removeListener(_onZoomChanged);
    widget.zoomScale.removeListener(_onExternalZoom);
    _zoomController.dispose();
    super.dispose();
  }

  /// تكبير من شريط الزوم السفلي: يُطبَّق على الصفحة الحالية
  /// بلا حلقة تغذية راجعة مع التغييرات المحلية.
  ///
  /// التكبير يتم حول مركز الشاشة مع الحفاظ على موضع التحريك:
  /// المصفوفة القديمة كانت تُستبدل بمصفوفة تكبير صافية في كل
  /// حركة شريط (فتفقد الصفحة موضع تحريكها وتقفز لمركزها)،
  /// فكان السحب يبدو متصلّبًا. هنا نضرب المصفوفة الحالية
  /// بعامل التكبير حول مركز العرض، فيبقى الموضع الذي تحت
  /// مركز الشاشة ثابتًا أثناء السحب.
  void _onExternalZoom() {
    final target = widget.zoomScale.value;
    final currentMatrix = _zoomController.value;
    final current = currentMatrix.getMaxScaleOnAxis();
    if ((target - current).abs() < 0.005) return;
    final size = context.size;
    if (size == null) {
      _zoomController.value = Matrix4.diagonal3Values(target, target, 1.0);
      return;
    }
    final factor = target / current;
    final center = Offset(size.width / 2, size.height / 2);
    _zoomController.value = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0.0, 1.0)
      ..scaleByDouble(factor, factor, 1.0, 1.0)
      ..translateByDouble(-center.dx, -center.dy, 0.0, 1.0)
      ..multiply(currentMatrix);
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final zoomedIn = scale > 1.01;
    widget.onZoomChanged(zoomedIn);
    widget.onZoomScaleChanged(scale);
    if (_zoomed != zoomedIn) {
      setState(() => _zoomed = zoomedIn);
    }
  }

  /// بداية لمسة جديدة: تصفير السحب الزائد وتثبيت الإزاحة
  /// الحالية مرجعًا لاكتشاف الحافة.
  void _onInteractionStart(ScaleStartDetails details) {
    _edgeExcess = 0.0;
    _lastTranslationX = _zoomController.value.getTranslation().x;
  }

  /// تحديثات التفاعل أثناء السحب/القرص: نجمع السحب الأفقي
  /// "الزائد" بعد وصول الصورة المكبَّرة لحافتها (ترجمتها
  /// ثابتة رغم تحرّك الإصبع)، حتى تُقلَّب الصفحة عند انتهاء
  /// اللمسة. القرص (تغيّر المقياس) وعدم الزوم يصفّران الزيادة.
  void _onInteractionUpdate(ScaleUpdateDetails details) {
    if (details.scale != 1.0) {
      _edgeExcess = 0.0;
      return;
    }
    final scale = _zoomController.value.getMaxScaleOnAxis();
    if (scale <= 1.01) {
      _edgeExcess = 0.0;
      return;
    }
    final dx = details.focalPointDelta.dx;
    if (dx == 0.0) return;
    final tx = _zoomController.value.getTranslation().x;
    final clamped = (tx - _lastTranslationX).abs() < 0.5;
    _lastTranslationX = tx;
    if (!clamped || dx.abs() < 0.5) {
      _edgeExcess = 0.0;
      return;
    }
    if ((_edgeExcess < 0 && dx > 0) || (_edgeExcess > 0 && dx < 0)) {
      _edgeExcess = 0.0;
    }
    _edgeExcess += dx;
  }

  /// عند انتهاء اللمسة: إن تجاوز السحب الزائد الحدّ، تُقلَّب
  /// الصفحة (سحب للشمال = التالية، سحب لليمين = السابقة).
  void _onInteractionEnd(ScaleEndDetails details) {
    if (_edgeExcess <= -60) {
      widget.onFlipNext?.call();
    } else if (_edgeExcess >= 60) {
      widget.onFlipPrevious?.call();
    }
    _edgeExcess = 0.0;
  }

  void _toggleZoom() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    if (scale > 1.01) {
      _zoomController.value = Matrix4.identity();
    } else {
      _zoomController.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
    }
  }

  /// لون إطار الواجهة حول الصفحة: رمادي غامق في الليلي
  /// (الصفحة نفسها كما هي)، وأبيض في النهاري للمصحف،
  /// ورمادي فاتح للمتون.
  Color _frameColor(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return Theme.of(context).colorScheme.surface;
    }
    if (!widget.isMushaf) return const Color(0xFFF2F3F5);
    return UiPrefsStore.pageWhite;
  }

  /// موضع شريط الكلمات المفتاحية ككسور من أبعاد الصورة
  /// المعروضة، أو null إن لم يكن لهذا المصحف شريط أصلًا
  /// (قالون) أو لم يكن مصحفًا.
  ///
  /// حدود الشريط المقيسة في ملف المصحف نفسه (للصفحة الأصلية؛
  /// الصفحة المكبَّرة يخفي خطُّ التصيير شريطها ويكبّر نصها).
  ({double left, double top, double width, double height})? _keywordsBand() {
    if (!widget.isMushaf) return null;
    final profile = mushafProfileFor(widget.bookId);
    if (profile == null || !profile.hasLegend) return null;
    return (
      left: (profile.legendX0 - 0.01).clamp(0.0, 1.0),
      top: (profile.legendTop - 0.004).clamp(0.0, 1.0),
      width: (profile.legendX1 - profile.legendX0 + 0.02).clamp(0.0, 1.0),
      height:
          (profile.legendBottom - profile.legendTop + 0.008).clamp(0.0, 1.0),
    );
  }

  /// صورة الصفحة كما هي على خلفية بيضاء، وفوقها عند الحاجة
  /// غطاء الكلمات المفتاحية الأبيض (للصفحة الأصلية فقط؛
  /// الصفحة المكبَّرة يخفي خطُّ التصيير شريطها أصلًا).
  Widget _pageImage(Uint8List bytes) {
    final Widget image = Image.memory(
      bytes,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      // صورة تالفة في الذاكرة: تُطرد ويُطلب تصييرها من جديد
      // بدل صفحة بيضاء صامتة.
      errorBuilder: (context, error, stackTrace) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          widget.cache.remove(widget.pageNumber);
          widget.cacheTick.value++;
          widget.onRequestRender();
        });
        return const Center(child: CircularProgressIndicator());
      },
    );
    final band =
        widget.keywordsShown || widget.enlarged ? null : _keywordsBand();
    if (band == null) return image;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            image,
            Positioned(
              left: constraints.maxWidth * band.left,
              top: constraints.maxHeight * band.top,
              width: constraints.maxWidth * band.width,
              height: constraints.maxHeight * band.height,
              child: const ColoredBox(color: UiPrefsStore.pageWhite),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.cacheTick,
      builder: (context, _) {
        final bytes = widget.cache[widget.pageNumber];
        if (bytes == null) {
          // حتى أثناء التصيير: الضغطة تُظهر الأشرطة وتخفيها.
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onSingleTap,
            child: ColoredBox(
              color: _frameColor(context),
              child: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          );
        }
        if (!identical(bytes, _aspectBytes)) {
          _aspectBytes = bytes;
          ui.decodeImageFromList(bytes, (image) {
            final aspect = image.width / image.height;
            image.dispose();
            if (mounted && (aspect - _aspect).abs() > 0.001) {
              setState(() => _aspect = aspect);
            }
          });
        }
        if (widget.widthZoom &&
            widget.onContentReady != null &&
            _readyNotifiedPage != widget.pageNumber) {
          _readyNotifiedPage = widget.pageNumber;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onContentReady?.call();
          });
        }
        if (widget.widthZoom) {
          // المقارنة العمودية: الصفحة بعرض النصف كاملًا
          // (تكبير للعرض) وتُمرَّر رأسيًا بمتحكم متزامن مع
          // النصف الآخر؛ الضغطة للأشرطة.
          return ColoredBox(
            color: _frameColor(context),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = width / _aspect;
                return SingleChildScrollView(
                  controller: widget.scrollController,
                  physics: const ClampingScrollPhysics(),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onSingleTap,
                    child: SizedBox(
                      width: width,
                      height: height > constraints.maxHeight
                          ? height
                          : constraints.maxHeight,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: _pageImage(bytes),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onSingleTap,
          onDoubleTap: _toggleZoom,
          child: ColoredBox(
            color: _frameColor(context),
            child: InteractiveViewer(
              transformationController: _zoomController,
              minScale: 1.0,
              maxScale: 4.0,
              // بدون زوم: لا تحريك حر للصفحة إطلاقًا (السحب يقلّب الصفحات).
              // بعد التكبير: التحريك مسموح للتنقل داخل الصفحة المكبَّرة،
              // والسحب حتى الحافة ثم مواصلته يقلّب الصفحة.
              panEnabled: _zoomed,
              scaleEnabled: true,
              boundaryMargin: const EdgeInsets.all(40),
              onInteractionStart: _onInteractionStart,
              onInteractionUpdate: _onInteractionUpdate,
              onInteractionEnd: _onInteractionEnd,
              child: Center(
                child: AspectRatio(
                  aspectRatio: _aspect,
                  child: _pageImage(bytes),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
