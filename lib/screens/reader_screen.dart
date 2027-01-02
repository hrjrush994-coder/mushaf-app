// قارئ النسخة التجريبية: صفحات قالون — الجزء الأول (21 صفحة
// WebP بالتصميم النهائي) كاملة الإطار الأخضر بلا أي قصّ،
// بعرض الشاشة وطول تناسبي، والفراغ أعلىها وأسفلها بلون
// الخلفية المختار مع زخرفة خفيفة في الفراغ فقط لا على
// الصفحة أبدًا. تقليب بالسحب أو بسهمي الشريط السفلي
// الأصلي (كما في الأساسية 2.14.1: ربع للتقليب وثلاثة
// أرباع لملء الشاشة والتكبير ومؤشر الزوم والتصغير، وقبة
// السهم الأوسط لقائمة التنقل السريع)، لمس لإظهار/إخفاء
// الشريطين، تكبير بالقرص أو النقرتين، علامات أربع،
// و«الشواهد» مكتوبة أعلى الشاشة كما في الأساسية.
// النص القرآني في الصور كما هو، لا يُمسّ؛ تُقاس الصورة
// الأصلية فقط.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shawahid_trial.dart';
import '../data/trial_store.dart';
import '../ui/liquid_glass.dart';
import '../ui/premium.dart';
import 'settings_screen.dart';

/// قبة نصف دائرية لزرار سهم القائمة الأوسط: القوس لأعلى
/// والقاعدة المسطحة لأسفل تستقر على الخط أعلى الشريط
/// السفلي بالضبط، لا دائرة كاملة (كما في الأساسية
/// 2.14.1 حرفيًا).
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

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    this.initialPage = 1,
    this.keywords = qaloonKeywords,
    this.sizeCopy = QaloonSizeCopy.full,
  });

  final int initialPage;

  /// نسخة التكبير المختارة من الرئيسية (أربع نسخ مسماة).
  final QaloonSizeCopy sizeCopy;

  /// شريط الكلمات المفتاحية الأصلي لهذا المصحف بعناصره
  /// وألوانه (قالون: الحرف المخالف لحفص، الإدغام،
  /// الإمالة — من تعريف مصحفه في مصدره). خيار الإعدادات
  /// يُظهره في الفراغ أسفل الآيات بين خطّين متوازيين
  /// ويخفيه بإغلاقه.
  final List<KeywordItem> keywords;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pageController;
  late int _page;
  bool _chromeVisible = true;
  bool _fullScreen = false;
  bool _quickMenuOpen = false;
  SystemUiMode? _appliedUiMode;
  final Map<int, TransformationController> _zoomControllers = {};

  /// مقياس الزوم الحالي (1–4 كما في الأساسية) لمؤشر
  /// الشريط السفلي؛ يتحرك مع القرص والزرارين والمؤشر.
  final ValueNotifier<double> _zoomScale = ValueNotifier<double>(1.0);
  bool _precached = false;

  // ارتفاعا الشريطين مقيسين فعليًا بعد أول إطار: الصفحة
  // كاملة الإطار بعرض الشاشة في المساحة بينهما، والشريطان
  // ثابتان في مكانهما. التقدير الأولي من الحواف الآمنة حتى
  // لا تقفز الصفحة عند القياس.
  final GlobalKey _topBarKey = GlobalKey();
  final GlobalKey _bottomBarKey = GlobalKey();
  double? _topBarHeight;
  double? _bottomBarHeight;

  void _measureBars() {
    final top = _topBarKey.currentContext?.size?.height;
    final bottom = _bottomBarKey.currentContext?.size?.height;
    if (top == null || bottom == null) return;
    if (top != _topBarHeight || bottom != _bottomBarHeight) {
      setState(() {
        _topBarHeight = top;
        _bottomBarHeight = bottom;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, trialPageCount);
    _pageController = PageController(initialPage: _page - 1);
    TrialStore.setLastPage(_page);
    UiPrefsStore.load();
    ornamentStyleNotifier.addListener(_onOrnamentStyleChanged);
  }

  void _onOrnamentStyleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      _precacheAround(_page);
    }
  }

  @override
  void dispose() {
    ornamentStyleNotifier.removeListener(_onOrnamentStyleChanged);
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
    _pageController.dispose();
    _zoomScale.dispose();
    for (final controller in _zoomControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TransformationController _zoomFor(int page) =>
      _zoomControllers.putIfAbsent(page, TransformationController.new);

  /// فك ترميز الصفحة بمقاس العرض الفعلي لا بمقاس المصدر
  /// الكامل (2480×3340): فك الصورة الضخمة وتصغيرها كل
  /// إطار أثناء التقليب كان سبب دوب الفريم. بمقاس الشاشة
  /// × كثافتها تبقى الحروف حادة والحركة خفيفة 120 فريم.
  ImageProvider _pageProvider(int page) {
    final mq = MediaQuery.of(context);
    final cacheWidth = (mq.size.width * mq.devicePixelRatio).round();
    return ResizeImage(
      AssetImage(trialPageAsset(page)),
      width: cacheWidth,
      policy: ResizeImagePolicy.fit,
    );
  }

  void _precacheAround(int page) {
    // صفحتان قبل وبعد جاهزتان مفكوكتين قبل وصول السحب
    // إليهما، فلا انتظار فك ترميز في منتصف الحركة.
    for (var p = page - 2; p <= page + 2; p++) {
      if (p >= 1 && p <= trialPageCount) {
        precacheImage(_pageProvider(p), context);
      }
    }
  }

  void _onPageChanged(int index) {
    final page = index + 1;
    // أسهم التقليب والسحب يحفظان نفس الزوم على الصفحة
    // الجديدة كما في الأساسية.
    final zoom = _currentZoom;
    setState(() => _page = page);
    TrialStore.setLastPage(page);
    _precacheAround(page);
    if (zoom > 1.01) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _page == page) _setZoom(zoom);
      });
    } else {
      _zoomScale.value = 1.0;
    }
  }

  void _goToPage(int page) {
    final target = page.clamp(1, trialPageCount);
    _pageController.animateToPage(
      target - 1,
      duration: const Duration(milliseconds: 520),
      curve: premiumCurve,
    );
  }

  double get _currentZoom => _zoomFor(_page).value.getMaxScaleOnAxis();

  /// يضبط الزوم (1–4 كما في الأساسية) حول مركز منطقة
  /// الصفحة مع الحفاظ على موضع التحريك الحالي، فلا يقفز
  /// المحتوى أثناء سحب مؤشر الزوم.
  void _setZoom(double scale) {
    final target = scale.clamp(1.0, 4.0);
    final controller = _zoomFor(_page);
    final size = MediaQuery.sizeOf(context);
    final mq = MediaQuery.of(context);
    // مركز منطقة الصفحة بين الشريطين (إحداثيات عارض الصفحة).
    final areaHeight = size.height -
        (_chromeVisible
            ? (_topBarHeight ?? mq.padding.top + 48) +
                (_bottomBarHeight ?? mq.padding.bottom + 50)
            : 0);
    final center = Offset(size.width / 2, areaHeight / 2);
    final current = controller.value;
    final currentScale = current.getMaxScaleOnAxis();
    final translation = current.getTranslation();
    final ratio = currentScale <= 0 ? target : target / currentScale;
    final nextTranslation = Offset(
      center.dx - (center.dx - translation.x) * ratio,
      center.dy - (center.dy - translation.y) * ratio,
    );
    controller.value = Matrix4.identity()
      ..translateByDouble(nextTranslation.dx, nextTranslation.dy, 0, 1)
      ..scaleByDouble(target, target, target, 1);
    _zoomScale.value = target;
    setState(() {});
  }

  void _toggleZoom() {
    HapticFeedback.selectionClick();
    _setZoom(_currentZoom > 1.05 ? 1.0 : 2.0);
  }

  // ---------- وضع ملء الشاشة (كما في الأساسية) ----------

  /// دخول ملء الشاشة من زراره في الشريط السفلي فقط:
  /// يخفي أشرطة النظام وأشرطة الواجهة معًا.
  void _enterFullScreen() {
    setState(() {
      _fullScreen = true;
      _chromeVisible = false;
      _quickMenuOpen = false;
    });
    _applyUiMode();
  }

  /// الخروج من ملء الشاشة من زراره أسفل يمين الشاشة
  /// فقط؛ ضغطة الصفحة لا تخرج منه.
  void _exitFullScreen() {
    if (!_fullScreen) return;
    setState(() {
      _fullScreen = false;
      _chromeVisible = true;
    });
    _applyUiMode();
  }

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

  /// تنفيذ اختيار من قائمة التنقل السريع (قبة السهم
  /// الأوسط): القائمة الرئيسية، سورة أخرى، الانتقال إلى
  /// صفحة — كما في الأساسية، بما يناسب التجريبي (رواية
  /// واحدة وجزء واحد).
  void _quickNavAction(String value) {
    setState(() => _quickMenuOpen = false);
    switch (value) {
      case 'home':
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 'surah':
        _showSurahDialog();
      case 'goto':
        _showGoToPage();
    }
  }

  Future<void> _showSurahDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => GlassAlertDialog(
        title: const Text('اختر سورة'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0B6B4F),
                  foregroundColor: Colors.white,
                  child: Text('1'),
                ),
                title: const Text('الفاتحة'),
                subtitle: const Text('مكية • 7 آيات • صفحة 1'),
                selected: _page <= 1,
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  _goToPage(1);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0B6B4F),
                  foregroundColor: Colors.white,
                  child: Text('2'),
                ),
                title: const Text('البقرة'),
                subtitle: const Text('مدنية • 286 آية • صفحة 2'),
                selected: _page >= 2,
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  _goToPage(2);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
  }

  // لمس الصفحة: نقرة واحدة تُظهر/تخفي الشريطين فورًا (بلا
  // انتظار مهلة النقرتين)، ونقرتان متتاليتان تكبّران/تصغّران
  // وتعيدان الشريطين لحالهما قبل النقرة الأولى.
  Offset? _pointerDownPos;
  DateTime? _pointerDownTime;
  DateTime? _lastTapTime;
  Offset? _lastTapPos;
  int _activePointers = 0;

  void _onPointerDown(PointerDownEvent event) {
    _activePointers++;
    _pointerDownPos = event.position;
    _pointerDownTime = DateTime.now();
  }

  void _onPointerUp(PointerUpEvent event) {
    _activePointers = (_activePointers - 1).clamp(0, 10);
    final downPos = _pointerDownPos;
    final downTime = _pointerDownTime;
    _pointerDownPos = null;
    _pointerDownTime = null;
    if (_activePointers > 0 || downPos == null || downTime == null) return;
    final moved = (event.position - downPos).distance;
    final held = DateTime.now().difference(downTime);
    if (moved > 18 || held > const Duration(milliseconds: 350)) return;
    final now = DateTime.now();
    final isDoubleTap = _lastTapTime != null &&
        now.difference(_lastTapTime!) < const Duration(milliseconds: 340) &&
        _lastTapPos != null &&
        (event.position - _lastTapPos!).distance < 60;
    if (isDoubleTap) {
      _lastTapTime = null;
      _lastTapPos = null;
      // أعد الشريطين كما كانا قبل النقرة الأولى ثم كبّر.
      // في ملء الشاشة النقرتان للتكبير فقط، فلا يخرج منه
      // إلا زراره.
      if (!_fullScreen) {
        setState(() => _chromeVisible = !_chromeVisible);
      }
      _toggleZoom();
    } else {
      _lastTapTime = now;
      _lastTapPos = event.position;
      // ضغطة واحدة في ملء الشاشة لا تفعل شيئًا (الخروج
      // بزراره فقط كما في الأساسية).
      if (!_fullScreen) {
        setState(() => _chromeVisible = !_chromeVisible);
      }
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _activePointers = (_activePointers - 1).clamp(0, 10);
    _pointerDownPos = null;
    _pointerDownTime = null;
  }

  Future<void> _showMarksMenu() async {
    final marks = await TrialStore.marks();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _glassWrap(
          sheetContext,
          SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text('العلامات — الصفحة الحالية $_page',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                for (var i = 0; i < TrialStore.markNames.length; i++)
                  ListTile(
                    leading: Icon(marks[i] == _page
                        ? Icons.bookmark
                        : Icons.bookmark_border),
                    title: Text(TrialStore.markNames[i]),
                    subtitle: Text(marks[i] == null
                        ? 'غير محفوظة — انقر لحفظها هنا'
                        : 'صفحة ${marks[i]} — انقر للانتقال، والمطوّل للحفظ هنا'),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      if (marks[i] == null) {
                        await TrialStore.setMark(i, _page);
                        _snack(
                            'حُفظت ${TrialStore.markNames[i]} عند صفحة $_page');
                      } else {
                        _goToPage(marks[i]!);
                      }
                    },
                    onLongPress: () async {
                      Navigator.of(sheetContext).pop();
                      await TrialStore.setMark(i, _page);
                      _snack(
                          'حُفظت ${TrialStore.markNames[i]} عند صفحة $_page');
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          radius: 28,
          opacity: 0.82,
          rim: GlassRim.topOnly,
        );
      },
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showShawahid() async {
    final page = _page;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _glassWrap(
        sheetContext,
        _ShawahidSheet(page: page),
        radius: 28,
        opacity: 0.55,
        rim: GlassRim.topOnly,
      ),
    );
  }

  Future<void> _showGoToPage() async {
    final controller = TextEditingController(text: '$_page');
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => GlassAlertDialog(
        title: const Text('الذهاب إلى صفحة'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'رقم الصفحة (1–21)',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) =>
              Navigator.of(dialogContext).pop(int.tryParse(value.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext)
                .pop(int.tryParse(controller.text.trim())),
            child: const Text('اذهب'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) _goToPage(result);
  }

  /// لوحة قائمة التنقل السريع: تنزلق فوق الشريط السفلي
  /// بحركة ناعمة عند ضغط قبة السهم الأوسط، وتنزلق مغلقة
  /// عند ضغطها ثانية (السهم ينقلب معها) — كما في الأساسية.
  Widget _buildQuickMenuPanel() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const items = <(String, IconData, String)>[
      ('home', Icons.home, 'القائمة الرئيسية'),
      ('surah', Icons.menu_book, 'سورة أخرى'),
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
                // ليليًا Liquid Glass شفاف يموّه ما خلفه،
                // ونهاريًا معتمة كما في الأساسية.
                color: dark ? Colors.transparent : const Color(0xFFF5F5F0),
                border: Border(
                  top: BorderSide(
                    color: dark
                        ? Theme.of(context).colorScheme.primary
                        : const Color(0xFF0B6B4F),
                    width: 1.5,
                  ),
                ),
              ),
              child: _glassWrap(
                context,
                Column(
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
                // ملتصقة بجوانب الشاشة وخطها العلوي
                // الأصلي موجود: بلا حافة مضيئة.
                rim: GlassRim.none,
              ),
            ),
    );
  }

  /// يغلّف سطحًا بـ Liquid Glass في الوضع الليلي وحده؛
  /// نهاريًا يبقى كما في الأساسية حرفيًا.
  Widget _glassWrap(BuildContext context, Widget child,
      {double radius = 0, double opacity = 0.30, GlassRim rim = GlassRim.all}) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.dark) return child;
    return LiquidGlass(
      tint: theme.colorScheme.surface,
      accent: theme.colorScheme.primary,
      secondary: theme.colorScheme.secondary,
      // بلا تمويه خلفية في القارئ: الشريطان فوق صفحة
      // تتقلب، وتمويههما كل إطار يقتل الفريمات. الزجاج
      // الرخيص بنفس الحافة واللمعة أخف بكثير.
      backdrop: false,
      // اللوحات السفلية مستديرة من الأعلى فقط وملتصقة
      // بحافة الشاشة من الأسفل.
      borderRadius: radius > 0
          ? BorderRadius.vertical(top: Radius.circular(radius))
          : BorderRadius.zero,
      opacity: opacity,
      shadow: radius > 0,
      // الحواف الملتصقة بأطراف الشاشة بلا حافة مضيئة
      // فلا خطوط بيضاء مربعة عند الأطراف، والداخلية تبقى.
      rim: rim,
      child: child,
    );
  }

  /// شريط الزوم السفلي كما في الأساسية 2.14.1 حرفيًا:
  /// ربع المسافة لزراري التقليب (سهم يمين للسابقة وسهم
  /// شمال للتالية جنب بعض، بلا رقم صفحة) في ركن لوحدهما،
  /// وثلاثة أرباعها لملء الشاشة + التكبير + مؤشر الزوم
  /// المستمر (1–4 بلا تقسيمات) + التصغير (يعيد الزوم
  /// لواحد). خلفيته فاتحة معتمة وخطه العلوي أخضر بسمك 2
  /// نهاريًا، وبلون الثيم ليليًا. لا كبسولة رقم صفحة ولا
  /// مؤشر تنقل بين الصفحات — الانتقال لصفحة من قبة السهم
  /// الأوسط.
  Widget _buildBottomControls() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final green = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildQuickMenuPanel(),
        Container(
          decoration: BoxDecoration(
            color: dark ? Colors.transparent : const Color(0xFFF5F5F0),
            border: Border(
              top: BorderSide(
                color: dark
                    ? Theme.of(context).colorScheme.secondary
                    : const Color(0xFF0B6B4F),
                width: 2,
              ),
            ),
          ),
          padding: EdgeInsets.zero,
          child: _glassWrap(
            context,
            Padding(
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
                                onPressed: () => _goToPage(_page - 1),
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
                                onPressed: () => _goToPage(_page + 1),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Row(
                            children: [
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
                                onPressed: () => _setZoom(
                                    (_zoomScale.value + 0.5).clamp(1.0, 4.0)),
                              ),
                              Expanded(
                                child: ValueListenableBuilder<double>(
                                  valueListenable: _zoomScale,
                                  builder: (context, scale, _) {
                                    return Slider(
                                      value: scale.clamp(1.0, 4.0),
                                      min: 1.0,
                                      max: 4.0,
                                      activeColor: green,
                                      onChanged: _setZoom,
                                    );
                                  },
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.zoom_out),
                                tooltip: 'تصغير',
                                color: green,
                                onPressed: () => _setZoom(1.0),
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
            // ملتصق بأسفل الشاشة وجوانبها وخطه العلوي
            // الأصلي موجود: بلا حافة مضيئة فلا خطوط
            // بيضاء عند أطراف الشاشة.
            rim: GlassRim.none,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final chromeBg = dark ? theme.colorScheme.surface : const Color(0xFF0B6B4F);
    final chromeFg = dark ? theme.colorScheme.primary : Colors.white;

    // لون الخلفية المختار للفراغ أعلى الصفحة وأسفلها:
    // نهاريًا رمادي التطبيق الفاتح، وليليًا لون خلفية
    // الثيم الليلي المختار بتخصيصه. الزخرفة الخفيفة
    // (نجوم هادئة) في الفراغ فقط، لا على الصفحة أبدًا.
    final palette = effectiveDarkPalette(
      darkPaletteNotifier.value,
      themeCustomFor(darkPaletteNotifier.value.id),
    );
    final custom = themeCustomFor(darkPaletteNotifier.value.id);
    // ليليًا الفراغ شفاف فوق توهّج الثيم خلفه (انظر أسفل)،
    // ونهاريًا رمادي التطبيق الفاتح كما كان.
    final emptyBg = dark ? Colors.transparent : const Color(0xFFF2F3F5);
    final ornamentColor = dark ? palette.accent : const Color(0xFF0B6B4F);
    final ornamentOpacity =
        dark ? (custom.ornaments ? custom.ornamentOpacity : 0.0) : 0.35;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureBars();
    });
    final mq = MediaQuery.of(context);
    final topInset =
        _chromeVisible ? (_topBarHeight ?? mq.padding.top + 48) : 0.0;
    final bottomInset =
        _chromeVisible ? (_bottomBarHeight ?? mq.padding.bottom + 50) : 0.0;

    return Scaffold(
      // خلفية الفراغ حول الصفحة بلون الخلفية المختار؛
      // الصفحة نفسها بيضاء كاملة الإطار كما هي في الثيمين.
      backgroundColor: dark ? palette.bg : emptyBg,
      body: Stack(
        children: [
          // توهّج الثيم خلف كل شيء ليليًا: يظهر في الفراغ
          // أعلى الصفحة وأسفلها وينكسر في الشريطين
          // الزجاجيين، والصفحة البيضاء المعتمة تحجبه عنها
          // تمامًا فلا يصل إليها أبدًا.
          if (dark)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [palette.surface, palette.bg, palette.bg],
                  ),
                ),
                child: AuroraBackground(
                  accent: palette.outline,
                  secondary: palette.card,
                  intensity: 0.55 + custom.glow * 0.6,
                ),
              ),
            ),
          // الصفحة كاملة الإطار الأخضر بلا أي قصّ، بعرض
          // الشاشة وطول تناسبي (اختيار يوسف رقم 1)،
          // متمركزة في المساحة بين الشريطين، والفراغ
          // أعلىها وأسفلها بلون الخلفية المختار مع زخرفة
          // خفيفة في الفراغ فقط. عند إخفاء الشريطين باللمس
          // تتسع المنطقة للشاشة كلها بحركة ناعمة. شريط
          // الكلمات المفتاحية الأصلي لقالون يظهر في الفراغ
          // الأبيض أسفل الآيات داخل الإطار بين خطّين
          // متوازيين فوق رقم الصفحة متى كان خياره مفتوحًا،
          // ويختفي بإغلاقه.
          AnimatedPadding(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
            child: ValueListenableBuilder<bool>(
              valueListenable: keywordsShownNotifier,
              builder: (context, keywordsShown, _) {
                final showStrip = keywordsStripVisible(keywordsShown);
                return Listener(
                  onPointerDown: _onPointerDown,
                  onPointerUp: _onPointerUp,
                  onPointerCancel: _onPointerCancel,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: trialPageCount,
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) {
                      final page = index + 1;
                      final child = RepaintBoundary(
                        child: _QaloonPageImage(
                          page: page,
                          provider: _pageProvider(page),
                          sizeCopy: widget.sizeCopy,
                          emptyBg: emptyBg,
                          ornamentColor: ornamentColor,
                          ornamentOpacity: ornamentOpacity,
                          ornamentStyle: ornamentStyleNotifier.value,
                          keywords: showStrip ? widget.keywords : null,
                        ),
                      );
                      // الصفحات المجاورة صورة ساكنة خفيفة
                      // بلا عارض تفاعلي؛ التفاعل للصفحة
                      // الحالية وحدها.
                      if (page != _page) return child;
                      return InteractiveViewer(
                        transformationController: _zoomFor(page),
                        minScale: 1,
                        maxScale: 4,
                        panEnabled: _currentZoom > 1.01,
                        onInteractionUpdate: (_) {
                          _zoomScale.value = _currentZoom.clamp(1.0, 4.0);
                        },
                        onInteractionEnd: (_) => setState(() {}),
                        child: child,
                      );
                    },
                  ),
                );
              },
            ),
          ),
          // الشريط العلوي: خروج، السورة والرواية، «الشواهد»
          // مكتوبة كما في الأساسية، العلامات.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            top: _chromeVisible ? 0 : -140,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 260),
              opacity: _chromeVisible ? 1 : 0,
              child: Material(
                key: _topBarKey,
                color: dark ? Colors.transparent : chromeBg,
                elevation: dark ? 0 : 4,
                child: _glassWrap(
                  context,
                  SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'خروج من القارئ',
                          icon: Icon(Icons.arrow_forward, color: chromeFg),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: ValueListenableBuilder<bool>(
                            valueListenable: riwayaSubtitleNotifier,
                            builder: (context, showRiwaya, _) => Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  'سورة ${trialSurahForPage(_page)}',
                                  style: TextStyle(
                                    color: chromeFg,
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (showRiwaya)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'قالون — الجزء الأول • ${widget.sizeCopy.label}',
                                      maxLines: 1,
                                      style: TextStyle(
                                          color:
                                              chromeFg.withValues(alpha: 0.85),
                                          fontSize: 12.5),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        // «الشواهد» مكتوبة أعلى الشاشة كما في
                        // الأساسية 2.14.1، لا أيقونة وحدها.
                        TextButton(
                          onPressed: _showShawahid,
                          child: Text(
                            'الشواهد',
                            style: TextStyle(
                              color: chromeFg,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'العلامات',
                          icon: Icon(Icons.bookmarks_outlined, color: chromeFg),
                          onPressed: _showMarksMenu,
                        ),
                      ],
                    ),
                  ),
                  // ملتصق بأعلى الشاشة وجوانبها: الحافة
                  // على جانبه الداخلي (الأسفل) وحدها.
                  rim: GlassRim.bottomOnly,
                ),
              ),
            ),
          ),
          // الشريط السفلي الأصلي: قائمة التنقل السريع فوق
          // شريط الزوم (تقليب ربع، زوم ثلاثة أرباع).
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            bottom: _chromeVisible ? 0 : -220,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 260),
              opacity: _chromeVisible ? 1 : 0,
              child: Material(
                key: _bottomBarKey,
                color: Colors.transparent,
                child: _buildBottomControls(),
              ),
            ),
          ),
          // سهم القائمة الأوسط: قبة نصف دائرية قاعدتها
          // المسطحة على الخط أعلى الشريط السفلي بالضبط
          // (ارتفاع الشريط 48 + حافة الأمان السفلية)، كما
          // في الأساسية.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            left: 0,
            right: 0,
            bottom: _chromeVisible ? 47 + mq.padding.bottom : -60,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 260),
              opacity: _chromeVisible ? 1 : 0,
              child: Center(
                child: Material(
                  color: dark
                      ? theme.colorScheme.primary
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
          ),
          // زرار الخروج من ملء الشاشة أسفل يمين الشاشة،
          // وهو وحده مخرج ملء الشاشة؛ ضغطة الصفحة لا
          // تخرج منه (كما في الأساسية).
          if (_fullScreen && !_chromeVisible)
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
}

/// صفحة قالون كاملة الإطار الأخضر بلا أي قصّ، بعرض
/// الشاشة وطول تناسبي، متمركزة في مساحتها بين الشريطين.
/// الفراغ أعلىها وأسفلها بلون الخلفية المختار مع زخرفة
/// خفيفة (نجوم هادئة) مرسومة في شريطي الفراغ فقط —
/// مستطيلا الزخرفة لا يتقاطعان مع مستطيل الصفحة أبدًا،
/// فلا تظهر نجمة على الصفحة. شريط الكلمات المفتاحية
/// الأصلي لقالون (عند فتح خياره) في الفراغ الأبيض أسفل
/// الآيات داخل الإطار، بين خطّين متوازيين فوق رقم
/// الصفحة. الصورة الأصلية تُقاس فقط، لا يُمس حرف منها.
class _QaloonPageImage extends StatelessWidget {
  const _QaloonPageImage({
    required this.page,
    required this.provider,
    required this.sizeCopy,
    required this.emptyBg,
    required this.ornamentColor,
    required this.ornamentOpacity,
    required this.ornamentStyle,
    required this.keywords,
  });

  final int page;

  /// الصورة مفكوكة بمقاس العرض (لا المصدر الضخم).
  final ImageProvider provider;

  /// نسخة التكبير المختارة.
  final QaloonSizeCopy sizeCopy;
  final Color emptyBg;
  final Color ornamentColor;
  final double ornamentOpacity;

  /// شكل الزخرفة المختار من الإعدادات، في فراغي أعلى
  /// الصفحة وأسفلها فقط — لا على الصفحة أبدًا.
  final OrnamentStyle ornamentStyle;

  /// عناصر شريط الكلمات المفتاحية، أو null عند إغلاق
  /// خياره فيختفي الشريط.
  final List<KeywordItem>? keywords;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        final display = qaloonPageDisplaySizeFor(area, sizeCopy);
        final topBand =
            ((area.height - display.height) / 2).clamp(0.0, area.height);
        final bottomBand =
            (area.height - display.height - topBand).clamp(0.0, area.height);
        final pageLeft = (area.width - display.width) / 2;
        final pageTop = (area.height - display.height) / 2;
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: emptyBg),
            // زخرفة الفراغ العلوي فقط.
            if (topBand > 0.5)
              Positioned(
                key: const ValueKey<String>('reader-empty-top'),
                top: 0,
                left: 0,
                right: 0,
                height: topBand,
                child: OrnamentOverlay(
                  color: ornamentColor,
                  opacity: ornamentOpacity,
                  style: ornamentStyle,
                ),
              ),
            // زخرفة الفراغ السفلي فقط.
            if (bottomBand > 0.5)
              Positioned(
                key: const ValueKey<String>('reader-empty-bottom'),
                bottom: 0,
                left: 0,
                right: 0,
                height: bottomBand,
                child: OrnamentOverlay(
                  color: ornamentColor,
                  opacity: ornamentOpacity,
                  style: ornamentStyle,
                ),
              ),
            // نسخة البلر وحدها: نسخة مموهة من الصفحة
            // نفسها حولها كمرآة، ثابتة بحد إعادة رسم
            // ومفكوكة صغيرة فلا تكلف إطارات التقليب.
            if (sizeCopy.hasBlur)
              Positioned.fill(
                child: RepaintBoundary(
                  child: Transform.scale(
                    scale: 1.12,
                    child: ImageFiltered(
                      imageFilter:
                          ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                      child: Image(
                        image: ResizeImage(
                          AssetImage(trialPageAsset(page)),
                          width: 430,
                          policy: ResizeImagePolicy.fit,
                        ),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ),
              ),
            Center(
              child: Image(
                image: provider,
                key: ValueKey<String>('qaloon-page-$page'),
                width: display.width,
                height: display.height,
                // الحجم بنفس نسبة المصدر الكاملة تمامًا
                // فلا مطّ أبدًا.
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                errorBuilder: (context, error, stack) => Center(
                  child: Text('تعذّر تحميل صفحة $page',
                      style: const TextStyle(color: Colors.black54)),
                ),
              ),
            ),
            // شريط الكلمات المفتاحية الأصلي لقالون في
            // الفراغ الأبيض أسفل الآيات داخل الإطار، بين
            // خطّين متوازيين فوق رقم الصفحة.
            if (keywords != null)
              Positioned(
                left: pageLeft + display.width * 0.07,
                width: display.width * 0.86,
                top: pageTop + display.height * 0.795,
                child: _KeywordsStripView(
                  items: keywords!,
                  pageWidth: display.width,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// شريط الكلمات المفتاحية بين خطّين متوازيين (بلا صندوق)
/// كما في الأصل، لكن بمقاس أنيق صغير يناسب تذييل الصفحة:
/// خط رفيع هادئ، نقاط صغيرة بحلقة رقيقة، ومسافات منتظمة
/// بين العناصر، وخطّا فاصل بتدرّج زمردي يخفت عند الطرفين.
/// ألوان النقاط هي ألوان حبر المصحف الأصلية حرفيًا.
class _KeywordsStripView extends StatelessWidget {
  const _KeywordsStripView({required this.items, required this.pageWidth});

  final List<KeywordItem> items;
  final double pageWidth;

  @override
  Widget build(BuildContext context) {
    final fontSize = (pageWidth * 0.029).clamp(10.0, 13.0);
    final dotSize = (pageWidth * 0.019).clamp(6.5, 8.5);
    const emerald = Color(0xFF0B6B4F);
    Widget hairline() => Container(
          height: 0.9,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                emerald.withValues(alpha: 0),
                emerald.withValues(alpha: 0.55),
                const Color(0xFFC9A227).withValues(alpha: 0.65),
                emerald.withValues(alpha: 0.55),
                emerald.withValues(alpha: 0),
              ],
              stops: const [0, 0.18, 0.5, 0.82, 1],
            ),
          ),
        );
    return ColoredBox(
      key: const ValueKey<String>('keywords-strip'),
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          hairline(),
          Padding(
            padding: EdgeInsets.symmetric(vertical: fontSize * 0.42),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) SizedBox(width: fontSize * 1.7),
                    Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        color: Color(items[i].colorValue),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.18),
                          width: 0.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(items[i].colorValue)
                                .withValues(alpha: 0.35),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: fontSize * 0.45),
                    Text(
                      items[i].label,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF37474F),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          hairline(),
        ],
      ),
    );
  }
}

/// لوحة «الشواهد» لصفحة: الكلمات الملونة وأبيات دليلها من
/// الشاطبية، و«إظهار الشرح» يفتح شرح الوافي في مكانه.
class _ShawahidSheet extends StatefulWidget {
  const _ShawahidSheet({required this.page});

  final int page;

  @override
  State<_ShawahidSheet> createState() => _ShawahidSheetState();
}

class _ShawahidSheetState extends State<_ShawahidSheet> {
  double _fontSize = 17;
  final Set<int> _openSharh = {};

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'الشواهد — صفحة ${widget.page}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'تصغير الخط',
                    icon: const Icon(Icons.text_decrease),
                    onPressed: () => setState(
                        () => _fontSize = (_fontSize - 1).clamp(13, 26)),
                  ),
                  IconButton(
                    tooltip: 'تكبير الخط',
                    icon: const Icon(Icons.text_increase),
                    onPressed: () => setState(
                        () => _fontSize = (_fontSize + 1).clamp(13, 26)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<ShawahidEntry>>(
                future: trialShawahidForPage(widget.page),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final entries = snapshot.data ?? const <ShawahidEntry>[];
                  if (entries.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('لا مواضع ملونة في هذه الصفحة.'),
                      ),
                    );
                  }
                  return ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final open = _openSharh.contains(index);
                      return StaggerIn(
                        index: index,
                        child: GlassCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      entry.word,
                                      style: TextStyle(
                                        fontSize: _fontSize + 3,
                                        fontWeight: FontWeight.bold,
                                        color: entry.color,
                                      ),
                                    ),
                                    Chip(
                                      label: Text(entry.colorMeaning),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    Text(entry.verse,
                                        style:
                                            TextStyle(fontSize: _fontSize - 2)),
                                  ],
                                ),
                                if (entry.bab != null) ...[
                                  const SizedBox(height: 6),
                                  Text(entry.bab!,
                                      style: TextStyle(
                                          fontSize: _fontSize - 2,
                                          fontStyle: FontStyle.italic)),
                                ],
                                const SizedBox(height: 8),
                                for (final bayt in entry.bayts)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      '${bayt.n} — ${bayt.text}',
                                      style: TextStyle(
                                          fontSize: _fontSize, height: 1.9),
                                    ),
                                  ),
                                if (entry.sharh.isNotEmpty) ...[
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: TextButton.icon(
                                      onPressed: () => setState(() {
                                        if (open) {
                                          _openSharh.remove(index);
                                        } else {
                                          _openSharh.add(index);
                                        }
                                      }),
                                      icon: RotatingChevron(expanded: open),
                                      label: Text(
                                          open ? 'إخفاء الشرح' : 'إظهار الشرح'),
                                    ),
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 380),
                                    curve: premiumCurve,
                                    alignment: Alignment.topCenter,
                                    child: open
                                        ? Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              entry.sharh,
                                              style: TextStyle(
                                                  fontSize: _fontSize - 1,
                                                  height: 1.9),
                                            ),
                                          )
                                        : const SizedBox(
                                            width: double.infinity),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
