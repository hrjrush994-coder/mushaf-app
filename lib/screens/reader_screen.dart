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
import '../data/surahs.dart';
import '../data/widget_sync.dart';
import 'listen_button.dart';
import 'settings_screen.dart';
import 'mutun_search_screen.dart';
import 'sharh_sheet.dart';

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

/// قارئ الكتب باتجاه عربي صحيح.
///
/// الصفحات تُقلَّب مثل المصحف الورقي تمامًا: السحب باتجاه الشمال
/// (لليسار) ينتقل للصفحة التالية، والصفحة الجديدة تدخل من جهة اليمين
/// متحركة شمالًا. يتحقق ذلك عبر [PageView] عادي (`reverse: false`).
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
  final ValueNotifier<int> cacheTick = ValueNotifier<int>(0);

  void dispose() {
    controller.dispose();
    cacheTick.dispose();
    // المستند لا يُغلق: يبقى في ذاكرة المستندات العامة
    // (_ReaderScreenState._docCache) حتى يُفتح الكتاب نفسه
    // في المرة التالية فورًا بلا إعادة فتح/تحليل للـ PDF.
  }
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

  /// موضع الدايرة العائمة لقائمة القارئ (كسور من أبعاد الشاشة)؛
  /// الافتراضي: يمين الشاشة عند 42% من الارتفاع (مكان الزرار
  /// الجانبي القديم).
  Offset _menuButtonPos = const Offset(0.92, 0.42);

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
    FloatingMenuStore.position().then((pos) {
      if (pos != null && mounted) {
        setState(() => _menuButtonPos = pos);
      }
    });
    _enlargedReady = EnlargedTextStore.get().then((value) {
      _enlargedText = value;
    });
    // لون الصفحة والكلمات المفتاحية من الإعدادات: تُحمَّل عند
    // الفتح، وأي تبديل لاحق من الإعدادات ينعكس هنا فورًا.
    keywordsShownNotifier.addListener(_onUiPrefsChanged);
    pageBgYellowNotifier.addListener(_onUiPrefsChanged);
    UiPrefsStore.load();
    _compareScrollPrimary.addListener(
      () => _syncCompareScroll(_compareScrollPrimary, _compareScrollSecondary),
    );
    _compareScrollSecondary.addListener(
      () => _syncCompareScroll(_compareScrollSecondary, _compareScrollPrimary),
    );
    _openSession(_primary);
  }

  @override
  void dispose() {
    keywordsShownNotifier.removeListener(_onUiPrefsChanged);
    pageBgYellowNotifier.removeListener(_onUiPrefsChanged);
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

  /// تبديل لون الصفحة/الكلمات المفتاحية من الإعدادات أثناء
  /// بقاء القارئ في مكدس التنقّل: إعادة بناء فورية.
  void _onUiPrefsChanged() {
    if (!mounted) return;
    // الصفحات المصيَّرة في الذاكرة تحمل لون الخلفية وحالة
    // الكلمات المفتاحية القديمين؛ تُفرَّغ وتُصيَّر من جديد
    // بالخيار الجديد (ذاكرة القرص مفهرسة بالخيارين أصلًا).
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

  /// مزامنة التمرير الرأسي بين نصفي المقارنة العمودية: النصف
  /// الذي يحرّكه المستخدم يقود الآخر لنفس الإزاحة (مقصوصة
  /// إلى نطاق تمريره).
  void _syncCompareScroll(ScrollController from, ScrollController to) {
    if (_syncingCompareScroll || !from.hasClients || !to.hasClients) {
      return;
    }
    final target = from.offset
        .clamp(to.position.minScrollExtent, to.position.maxScrollExtent)
        .toDouble();
    if ((to.offset - target).abs() < 0.5) return;
    _syncingCompareScroll = true;
    to.jumpTo(target);
    _syncingCompareScroll = false;
  }

  /// إعادة تمرير المقارنة العمودية لأعلى الصفحة (عند تقليب
  /// الصفحة أو بدء المقارنة أو تبديل أحد طرفيها).
  void _resetCompareScroll() {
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
    });
  }

  /// يصيّر صفحة إلى صورة ويحفظها في ذاكرة الجلسة، ثم يُشعِر واجهتها.
  ///
  /// الترتيب: ذاكرة الجلسة، ثم ذاكرة القرص (صفحة صُيّرت في
  /// جلسة سابقة تُعرض فورًا بلا فتح PDF أصلًا)، ثم التصيير
  /// الكامل مرة واحدة وحفظ نتيجته على القرص للمرات التالية.
  Future<void> _renderPage(_BookSession session, int pageNumber) async {
    if (session.cache.containsKey(pageNumber) ||
        session.rendering.contains(pageNumber) ||
        pageNumber < session.book.firstPage ||
        pageNumber > session.book.lastPage) {
      return;
    }
    session.rendering.add(pageNumber);
    try {
      await _enlargedReady;
      final enlarge =
          _enlargedText && isEnlargedPage(session.book.id, pageNumber);
      final cached = await PageDiskCache.read(
        session.book.id,
        pageNumber,
        enlarged: enlarge,
        yellowBackground: pageBgYellowNotifier.value,
        keywordsShown: keywordsShownNotifier.value,
      );
      if (cached != null) {
        if (mounted) {
          session.cache[pageNumber] = cached;
          _pruneCache(session);
          session.cacheTick.value++;
        }
        return;
      }
      final doc = session.doc ?? await _documentFor(session.book);
      session.doc ??= doc;
      final page = await doc.getPage(pageNumber);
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
      await page.close();
      if (image != null && mounted) {
        var bytes = image.bytes;
        if (enlarge) {
          // عند أي فشل في إعادة الصياغة تبقى الصورة الأصلية.
          try {
            final profile = mushafProfileFor(session.book.id);
            final greenRing = profile?.frame == MushafFrameKind.green
                ? await loadWarshRingImage()
                : null;
            final starRing = profile?.frame == MushafFrameKind.blueStar
                ? await loadStarRingImage()
                : null;
            final enlarged = await enlargeMushafPage(
              session.book.id,
              bytes,
              greenRing: greenRing,
              starRing: starRing,
              options: PageRenderOptions(
                yellowBackground: pageBgYellowNotifier.value,
                keywordsShown: keywordsShownNotifier.value,
              ),
            );
            if (enlarged != null) bytes = enlarged;
          } catch (_) {
            // تبقى الصورة الأصلية دون تكبير.
          }
        }
        session.cache[pageNumber] = bytes;
        _pruneCache(session);
        session.cacheTick.value++;
        // حفظ على القرص: فتح الصفحة نفسها بعد ذلك فوري.
        unawaited(PageDiskCache.write(
          session.book.id,
          pageNumber,
          bytes,
          enlarged: enlarge,
          yellowBackground: pageBgYellowNotifier.value,
          keywordsShown: keywordsShownNotifier.value,
        ));
      }
    } catch (_) {
      // تبقى الصفحة غير مصيَّرة؛ تُعاد المحاولة عند ظهورها.
    } finally {
      session.rendering.remove(pageNumber);
    }
  }

  /// يصيّر الصفحة الحالية وجيرانها مسبقًا ليكون التقليب سلسًا.
  ///
  /// التقليب السلس على شاشات 120Hz (ProMotion): الصفحة التالية تكون
  /// مصيَّرة وجاهزة قبل وصول السحبة إليها، فلا ينتظر التمرير أي تصيير.
  /// لا يوجد أي تحديد لمعدل الإطارات في التطبيق؛ Flutter على iOS يعرض
  /// بمعدل تحديث الشاشة نفسه (حتى 120 إطارًا في الثانية على أجهزة
  /// ProMotion).
  void _precacheAround(_BookSession session, int page) {
    for (final p in <int>[
      page,
      page + 1,
      page - 1,
      page + 2,
      page - 2,
      page + 3,
      page - 3,
    ]) {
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
    _resetCompareScroll();
  }

  void _goToPage(int page) {
    // أي طلب خارج النطاق يُقصّ إلى أقرب صفحة فيه (لا وصول
    // لصفحة الملحق 12 من أي قارئ، ولا تجاوز لآخر صفحة).
    final target = _primary.book.clampPage(page);
    FocusScope.of(context).unfocus();
    // جهّز الصفحة الهدف وجيرانها قبل القفز إليها.
    _precacheAround(_primary, target);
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
      // الـ PDF لم يُفتح بعد (لا PageView مرتبطًا): حدّث الحالة
      // مباشرة، ويثبّت _openSession الصفحة عند اكتمال التحميل.
      setState(() => _currentPage = target);
      _saveLastPage(_primary.book.id, target);
    }
    final secondary = _secondary;
    if (secondary != null && secondary.controller.hasClients) {
      secondary.controller.jumpToPage(target - secondary.book.firstPage);
    }
    // المقارنة العمودية: الصفحة الجديدة تبدأ من أعلاها للطرفين.
    if (secondary != null) _resetCompareScroll();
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

  /// الخروج من ملء الشاشة: من زراره أسفل الشاشة فقط (يظهر
  /// أسفل الشاشة أثناء ملء الشاشة، أو في الشريط السفلي بعد
  /// إظهاره بضغطة على الصفحة). الضغطة نفسها لا تخرج منه.
  void _exitFullScreen() {
    if (!_fullScreen) return;
    setState(() {
      _fullScreen = false;
      _chromeVisible = true;
    });
  }

  /// ضغطة واحدة على الصفحة: إظهار أشرطة الواجهة أو إخفاؤها
  /// بالتناوب. لا تدخل ملء الشاشة ولا تخرج منه؛ وإن كانت
  /// قائمة اختيار الرواية مفتوحة أغلقتها فقط.
  void _toggleChrome() {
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
  /// (بعد إطار الرسم التالي، حتى بعد إعادة بناء الصفحات).
  void _syncCompareToCurrentPage() {
    final page = _currentPage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_primary.controller.hasClients) {
        _primary.controller.jumpToPage(page - _primary.book.firstPage);
      }
      final secondary = _secondary;
      if (secondary != null && secondary.controller.hasClients) {
        secondary.controller.jumpToPage(page - secondary.book.firstPage);
      }
    });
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

  /// قائمة التنقّل السريع من داخل القارئ (من الدايرة العائمة):
  /// أربعة عناصر بالضبط، حسب نوع الكتاب:
  /// - المصحف: القائمة الرئيسية / رواية أخرى / سورة أخرى /
  ///   الانتقال إلى صفحة.
  /// - المتن: القائمة الرئيسية / متن آخر / تصفح الأبواب /
  ///   الانتقال إلى صفحة.
  void _showQuickNavMenu() {
    final size = MediaQuery.of(context).size;
    final isMushaf = _primary.book.isMushaf;
    // القائمة تفتح قرب الدايرة العائمة (لا في مكان ثابت):
    // على يمين الدايرة إن كانت على النصف الأيسر، وعلى شمالها
    // إن كانت على النصف الأيمن، ورأسيًا قربها مع التقصيص
    // داخل الشاشة.
    const menuWidth = 240.0;
    const menuHeight = 220.0;
    final bx = _menuButtonPos.dx * size.width;
    final by = _menuButtonPos.dy * size.height;
    final top = (by - 40).clamp(60.0, size.height - menuHeight - 60.0);
    final left = (bx < size.width / 2 ? bx + 64 : bx - menuWidth - 8)
        .clamp(8.0, size.width - menuWidth - 8.0);
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        left,
        top,
        size.width - left - menuWidth,
        top + menuHeight,
      ),
      items: [
        const PopupMenuItem<String>(
          value: 'home',
          child: Text('القائمة الرئيسية'),
        ),
        if (isMushaf)
          const PopupMenuItem<String>(
            value: 'switch',
            child: Text('رواية أخرى'),
          ),
        if (!isMushaf)
          const PopupMenuItem<String>(
            value: 'switch_matn',
            child: Text('متن آخر'),
          ),
        if (isMushaf)
          const PopupMenuItem<String>(
            value: 'surah',
            child: Text('سورة أخرى'),
          ),
        if (!isMushaf)
          const PopupMenuItem<String>(
            value: 'chapters',
            child: Text('تصفح الأبواب'),
          ),
        const PopupMenuItem<String>(
          value: 'goto',
          child: Text('الانتقال إلى صفحة'),
        ),
      ],
    ).then((value) {
      if (!mounted) return;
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
    });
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
    _secondary?.dispose();
    final session = _BookSession(book, _currentPage);
    setState(() {
      _secondary = session;
      _pickerOpen = false;
    });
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
    _resetCompareScroll();
  }

  void _exitCompare() {
    final secondary = _secondary;
    if (secondary == null) return;
    secondary.dispose();
    setState(() => _secondary = null);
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
      // نفسها لا تتغير)، ولون الصفحة المختار في النهاري للمصحف.
      backgroundColor: dark
          ? const Color(0xFF17171A)
          : _primary.book.isMushaf
              ? (pageBgYellowNotifier.value
                  ? UiPrefsStore.pageYellow
                  : UiPrefsStore.pageWhite)
              : const Color(0xFFF2F3F5),
      appBar: hideChrome
          ? null
          : AppBar(
              title: Text(appBarTitle),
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
          // زرار الخروج من ملء الشاشة أسفل الشاشة (يظهر ما دامت
          // الأشرطة مخفية؛ والضغطة على الصفحة تُظهر الأشرطة
          // وفيها نفس الزرار أسفلها — الخروج بالزرار وحده).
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
          // دايرة التنقّل السريع العائمة: يوسف يسحبها لأي مكان
          // يعوزه؛ الضغطة تفتح نفس القائمة الجانبية.
          if (!hideChrome) _buildFloatingMenuButton(),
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
    return Container(
      // ليلي: سطح رمادي غامق؛ نهاري كما كان.
      color: dark ? const Color(0xFF1E1E22) : const Color(0xFFF5F5F0),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: SafeArea(
        top: false,
        child: Row(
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
                    onPressed: () => _goToPage(_currentPage - 1),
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
                    onPressed: () => _goToPage(_currentPage + 1),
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
                      _fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    ),
                    tooltip:
                        _fullScreen ? 'الخروج من ملء الشاشة' : 'ملء الشاشة',
                    color: green,
                    onPressed: _fullScreen ? _exitFullScreen : _enterFullScreen,
                  ),
                  IconButton(
                    icon: const Icon(Icons.zoom_in),
                    tooltip: 'تكبير',
                    color: green,
                    onPressed: () {
                      final next = (_zoomScale.value + 0.5).clamp(1.0, 4.0);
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
                          label: scale == 1.0
                              ? 'بدون تكبير'
                              : 'تكبير ${scale.toStringAsFixed(1)}×',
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
      ),
    );
  }

  /// دايرة التنقّل السريع العائمة: يوسف يسحبها لأي مكان في
  /// الشاشة (يمين/شمال/فوق/تحت) بحركة سلسة، ويُحفظ موضعها
  /// عند انتهاء السحب؛ الضغطة عليها تفتح قائمة التنقّل السريع
  /// نفسها (القائمة الرئيسية / رواية أخرى / سورة أخرى /
  /// الانتقال إلى صفحة).
  Widget _buildFloatingMenuButton() {
    const buttonSize = 56.0;
    final size = MediaQuery.of(context).size;
    final x =
        (_menuButtonPos.dx * size.width).clamp(0.0, size.width - buttonSize);
    final y =
        (_menuButtonPos.dy * size.height).clamp(0.0, size.height - buttonSize);
    return Positioned(
      left: x,
      top: y,
      child: GestureDetector(
        onTap: _showQuickNavMenu,
        onPanUpdate: (details) {
          setState(() {
            final nx = (_menuButtonPos.dx * size.width + details.delta.dx) /
                size.width;
            final ny = (_menuButtonPos.dy * size.height + details.delta.dy) /
                size.height;
            _menuButtonPos = Offset(
              nx.clamp(0.0, 1.0),
              ny.clamp(0.0, 1.0),
            );
          });
        },
        onPanEnd: (_) => FloatingMenuStore.savePosition(_menuButtonPos),
        child: Material(
          color: (Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF2A3B35)
                  : const Color(0xFF0B6B4F))
              .withValues(alpha: 0.92),
          shape: const CircleBorder(),
          elevation: 4,
          child: const SizedBox(
            width: buttonSize,
            height: buttonSize,
            child: Icon(Icons.more_vert, color: Colors.white, size: 26),
          ),
        ),
      ),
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
                          ? const Color(0xFF3A3A42)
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
  /// (للشمال = التالية، لليمين = السابقة)، والضغطة تُظهر
  /// الأشرطة وتخفيها.
  Widget _buildComparePortraitPane(
    _BookSession session, {
    required bool isMain,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) {
          _goToPage(_currentPage + 1);
        } else if (velocity > 250) {
          _goToPage(_currentPage - 1);
        }
      },
      child: _BookPage(
        key: ValueKey<String>(
          'compare-${isMain ? 'main' : 'second'}-${session.book.id}-$_currentPage',
        ),
        pageNumber: _currentPage,
        cache: session.cache,
        cacheTick: session.cacheTick,
        zoomScale: _zoomScale,
        onRequestRender: () => _renderPage(session, _currentPage),
        onZoomChanged: (_) {},
        onZoomScaleChanged: (_) {},
        onSingleTap: _toggleChrome,
        pageBgYellow: session.book.isMushaf && pageBgYellowNotifier.value,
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
      color: dark ? const Color(0xFF1C2B26) : const Color(0xFF0B6B4F),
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
            ? const Color(0xFF26262C)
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
          // مثل المصحف الورقي: السحب للشمال = الصفحة التالية،
          // والصفحة الجديدة تدخل من جهة اليمين.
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
              pageBgYellow: session.book.isMushaf && pageBgYellowNotifier.value,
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
/// الصورة نفسها لا تُعدَّل أبدًا (لا حرف ولا كلمة): لون الصفحة
/// الأصفر طبقة ضرب لونية فوقها (الأبيض يصفرّ والأسود يبقى
/// أسود)، وإغلاق الكلمات المفتاحية غطاء بلون خلفية الصفحة
/// فوق شريطها أسفل الصفحة فقط، والوضع الليلي لا يمسّها.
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
    this.pageBgYellow = false,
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

  /// لون خلفية الصفحة أصفر (للمصحف فقط، من الإعدادات).
  final bool pageBgYellow;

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

  @override
  void initState() {
    super.initState();
    widget.onRequestRender();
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
  void dispose() {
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
  /// (الصفحة نفسها كما هي)، ولون الصفحة المختار في النهاري
  /// للمصحف، ورمادي فاتح للمتون.
  Color _frameColor(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return const Color(0xFF17171A);
    }
    if (!widget.isMushaf) return const Color(0xFFF2F3F5);
    return widget.pageBgYellow
        ? UiPrefsStore.pageYellow
        : UiPrefsStore.pageWhite;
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

  /// صورة الصفحة كما هي، وفوقها عند الحاجة: طبقة اللون
  /// الأصفر (ضرب لوني: الأبيض يصفرّ والأسود يبقى أسود فلا
  /// يتغير حرف) وغطاء الكلمات المفتاحية بلون خلفية الصفحة.
  Widget _pageImage(Uint8List bytes) {
    Widget image = Image.memory(
      bytes,
      fit: BoxFit.fill,
      gaplessPlayback: true,
    );
    // الصفحة المكبَّرة تحمل لون الخلفية وحالة الكلمات
    // المفتاحية مخبوزين في صورتها من خط التصيير؛ الطبقة
    // والغطاء هنا للصفحة الأصلية فقط (تكبير النص مغلق)
    // حتى لا يتضاعف الأثر.
    if (widget.pageBgYellow && !widget.enlarged) {
      image = ColorFiltered(
        colorFilter: const ColorFilter.mode(
          UiPrefsStore.pageYellow,
          BlendMode.multiply,
        ),
        child: image,
      );
    }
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
              child: ColoredBox(
                color: widget.pageBgYellow
                    ? UiPrefsStore.pageYellow
                    : UiPrefsStore.pageWhite,
              ),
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
