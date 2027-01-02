// قارئ النسخة التجريبية: صفحات قالون — الجزء الأول (21 صفحة
// WebP بالتصميم النهائي) ملء الشاشة على خلفية بيضاء دائمًا،
// تقليب بالسحب، لمس لإظهار/إخفاء الشريطين، تكبير بالقرص أو
// النقرتين أو زراري +/−، علامات أربع، و«الشواهد» لكل صفحة.
// النص القرآني في الصور كما هو، لا يُمسّ.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shawahid_trial.dart';
import '../data/trial_store.dart';
import '../ui/premium.dart';
import 'settings_screen.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    this.initialPage = 1,
    this.keywordsStrip = qaloonKeywordsStrip,
  });

  final int initialPage;

  /// شريط الكلمات المفتاحية الأصلي لهذا المصحف، أو null إن
  /// لم يكن لمصحفه شريط أصلًا (قالون: بلا صندوق أصلًا، فلا
  /// يُخترع له واحد). الخيار في الإعدادات يُظهره/يخفيه حيث
  /// يوجد، وعند إخفائه تكبر الآيات في مكانه.
  final KeywordsStrip? keywordsStrip;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pageController;
  late int _page;
  bool _chromeVisible = true;
  final Map<int, TransformationController> _zoomControllers = {};
  bool _precached = false;

  // ارتفاعا الشريطين مقيسين فعليًا بعد أول إطار: الصفحة
  // تُعرض مكبَّرة تناسبيًا في المساحة بينهما فقط، والشريطان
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
    _pageController.dispose();
    for (final controller in _zoomControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TransformationController _zoomFor(int page) =>
      _zoomControllers.putIfAbsent(page, TransformationController.new);

  void _precacheAround(int page) {
    for (final p in [page - 1, page, page + 1]) {
      if (p >= 1 && p <= trialPageCount) {
        precacheImage(AssetImage(trialPageAsset(p)), context);
      }
    }
  }

  void _onPageChanged(int index) {
    final page = index + 1;
    setState(() => _page = page);
    TrialStore.setLastPage(page);
    _precacheAround(page);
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

  void _setZoom(double scale) {
    final controller = _zoomFor(_page);
    final size = MediaQuery.sizeOf(context);
    final mq = MediaQuery.of(context);
    // مركز منطقة الصفحة بين الشريطين (إحداثيات عارض الصفحة).
    final areaHeight = size.height -
        (_chromeVisible
            ? (_topBarHeight ?? mq.padding.top + 48) +
                (_bottomBarHeight ?? mq.padding.bottom + 108)
            : 0);
    final center = Offset(size.width / 2, areaHeight / 2);
    // تكبير حول مركز الشاشة.
    controller.value = Matrix4.identity()
      ..translateByDouble(
          center.dx * (1 - scale), center.dy * (1 - scale), 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
    setState(() {});
  }

  void _toggleZoom() {
    HapticFeedback.selectionClick();
    _setZoom(_currentZoom > 1.05 ? 1.0 : 2.4);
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
      setState(() => _chromeVisible = !_chromeVisible);
      _toggleZoom();
    } else {
      _lastTapTime = now;
      _lastTapPos = event.position;
      setState(() => _chromeVisible = !_chromeVisible);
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
      builder: (sheetContext) {
        return SafeArea(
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
                    _snack('حُفظت ${TrialStore.markNames[i]} عند صفحة $_page');
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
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
      builder: (_) => _ShawahidSheet(page: page),
    );
  }

  Future<void> _showGoToPage() async {
    final controller = TextEditingController(text: '$_page');
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final chromeBg = dark
        ? theme.colorScheme.surface.withValues(alpha: 0.96)
        : const Color(0xFF0B6B4F);
    final chromeFg = dark ? theme.colorScheme.primary : Colors.white;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureBars();
    });
    final mq = MediaQuery.of(context);
    final topInset =
        _chromeVisible ? (_topBarHeight ?? mq.padding.top + 48) : 0.0;
    final bottomInset =
        _chromeVisible ? (_bottomBarHeight ?? mq.padding.bottom + 108) : 0.0;

    return Scaffold(
      // الصفحة بيضاء دائمًا في الثيمين.
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // الصفحة مكبَّرة تناسبيًا (الطول والعرض معًا، بلا
          // مطّ وبلا قصّ حرف) داخل المساحة بين الشريط العلوي
          // وشريط التكبير السفلي فقط، فتقلّ المساحة الفارغة
          // أعلىها وأسفلها والشريطان ثابتان في مكانهما. عند
          // إخفاء الشريطين باللمس تتسع المنطقة للشاشة كلها
          // بحركة ناعمة. أسفل الصفحة شريط الكلمات المفتاحية
          // الأصلي حيث يوجد لمصحفه والخيار مفتوح؛ إغلاقه
          // يخفيه فتكبر الآيات في مكانه (قالون بلا شريط
          // أصلًا فلا يظهر شيء والآيات مكبَّرة في الحالين).
          AnimatedPadding(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
            child: ValueListenableBuilder<bool>(
              valueListenable: keywordsShownNotifier,
              builder: (context, keywordsShown, _) {
                final strip = widget.keywordsStrip;
                final showStrip = keywordsStripVisible(strip, keywordsShown);
                return Column(
                  children: [
                    Expanded(
                      child: Listener(
                        onPointerDown: _onPointerDown,
                        onPointerUp: _onPointerUp,
                        onPointerCancel: _onPointerCancel,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: trialPageCount,
                          onPageChanged: _onPageChanged,
                          itemBuilder: (context, index) {
                            final page = index + 1;
                            return ColoredBox(
                              color: Colors.white,
                              child: InteractiveViewer(
                                transformationController: _zoomFor(page),
                                minScale: 1,
                                maxScale: 5,
                                // عند التكبير يتحرك المحتوى، وعند
                                // الحجم الطبيعي يمرّ السحب لتقليب
                                // الصفحات.
                                panEnabled:
                                    page == _page && _currentZoom > 1.01,
                                onInteractionEnd: (_) => setState(() {}),
                                child: _QaloonPageImage(page: page),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 340),
                      curve: premiumCurve,
                      alignment: Alignment.topCenter,
                      child: showStrip
                          ? _KeywordsStripView(strip: strip!)
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                );
              },
            ),
          ),
          // الشريط العلوي: خروج، السورة والرواية، الشواهد، العلامات.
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
                color: chromeBg,
                elevation: 4,
                child: SafeArea(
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
                                Text(
                                  'قالون عن نافع — الجزء الأول',
                                  style: TextStyle(
                                      color: chromeFg.withValues(alpha: 0.85),
                                      fontSize: 13),
                                ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'الشواهد',
                        icon:
                            Icon(Icons.auto_stories_outlined, color: chromeFg),
                        onPressed: _showShawahid,
                      ),
                      IconButton(
                        tooltip: 'العلامات',
                        icon: Icon(Icons.bookmarks_outlined, color: chromeFg),
                        onPressed: _showMarksMenu,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // الشريط السفلي: رقم الصفحة، مؤشر التنقل، التكبير.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: premiumCurve,
            bottom: _chromeVisible ? 0 : -160,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 260),
              opacity: _chromeVisible ? 1 : 0,
              child: Material(
                key: _bottomBarKey,
                color: chromeBg,
                elevation: 4,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            PressScale(
                              pressedScale: 0.92,
                              onTap: _showGoToPage,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: chromeFg.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'صفحة $_page من $trialPageCount',
                                  style: TextStyle(
                                      color: chromeFg,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'تصغير',
                              icon: Icon(Icons.zoom_out, color: chromeFg),
                              onPressed: () => _setZoom(
                                  (_currentZoom - 0.4).clamp(1.0, 5.0)),
                            ),
                            IconButton(
                              tooltip: 'تكبير',
                              icon: Icon(Icons.zoom_in, color: chromeFg),
                              onPressed: () => _setZoom(
                                  (_currentZoom + 0.4).clamp(1.0, 5.0)),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: chromeFg,
                            inactiveTrackColor: chromeFg.withValues(alpha: 0.3),
                            thumbColor: chromeFg,
                            showValueIndicator: ShowValueIndicator.never,
                          ),
                          child: Directionality(
                            // المؤشر يتحرك مع اتجاه القراءة العربي:
                            // الصفحة الأولى يمينًا.
                            textDirection: TextDirection.rtl,
                            child: Slider(
                              value: _page.toDouble(),
                              min: 1,
                              max: trialPageCount.toDouble(),
                              divisions: trialPageCount - 1,
                              onChanged: (value) => _goToPage(value.round()),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// صورة مقصوصة عند العرض لمستطيل [crop] (كسور من أبعاد
/// المصدر) من أصل، بحجم [displaySize] بالضبط: الصورة
/// الكاملة تُرسم بحجمها التناسبي خلف قصّ، فلا مطّ ولا
/// تشويه — ما خارج المستطيل لا يظهر فقط.
class _AssetCropImage extends StatelessWidget {
  const _AssetCropImage({
    super.key,
    required this.asset,
    required this.crop,
    required this.sourceSize,
    required this.displaySize,
    this.errorText,
  });

  final String asset;
  final Rect crop;
  final Size sourceSize;
  final Size displaySize;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final fullWidth = displaySize.width / crop.width;
    final fullHeight = displaySize.height / crop.height;
    // محاذاة OverflowBox التي تضع مستطيل القصّ على إطار العرض.
    final alignX = crop.width >= 1
        ? 0.0
        : (2 * crop.left / (1 - crop.width) - 1).clamp(-1.0, 1.0);
    final alignY = crop.height >= 1
        ? 0.0
        : (2 * crop.top / (1 - crop.height) - 1).clamp(-1.0, 1.0);
    return ClipRect(
      child: SizedBox(
        width: displaySize.width,
        height: displaySize.height,
        child: OverflowBox(
          maxWidth: fullWidth,
          maxHeight: fullHeight,
          alignment: Alignment(alignX, alignY),
          child: Image.asset(
            asset,
            // الحجم بنفس نسبة المصدر تمامًا فلا مطّ.
            width: fullWidth,
            height: fullHeight,
            fit: BoxFit.fill,
            gaplessPlayback: true,
            errorBuilder: errorText == null
                ? null
                : (context, error, stack) => Center(
                      child: Text(errorText!,
                          style: const TextStyle(color: Colors.black54)),
                    ),
          ),
        ),
      ),
    );
  }
}

/// صفحة قالون مكبَّرة تناسبيًا لتملأ مساحتها بين الشريطين:
/// يُقصّ عند العرض الإطار الخارجي والهوامش البيضاء فقط
/// (انظر qaloonPageCrop) فتكبر الآيات طولًا وعرضًا معًا
/// بلا مطّ وبلا قصّ حرف، وتقلّ الفراغات أعلى/أسفل.
class _QaloonPageImage extends StatelessWidget {
  const _QaloonPageImage({required this.page});

  final int page;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final display = qaloonPageDisplaySize(constraints.biggest);
        return Center(
          child: _AssetCropImage(
            key: ValueKey<String>('qaloon-page-$page'),
            asset: trialPageAsset(page),
            crop: qaloonPageCrop,
            sourceSize: qaloonPageSourceSize,
            displaySize: display,
            errorText: 'تعذّر تحميل صفحة $page',
          ),
        );
      },
    );
  }
}

/// شريط الكلمات المفتاحية الأصلي بين خطّين متوازيين أسفل
/// الصفحة (كما في الأساسية)، بعرض المنطقة كله وطول تناسبي.
class _KeywordsStripView extends StatelessWidget {
  const _KeywordsStripView({required this.strip});

  final KeywordsStrip strip;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width / strip.aspect;
        const line = Divider(height: 1, thickness: 1, color: Colors.black54);
        return ColoredBox(
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              line,
              _AssetCropImage(
                key: const ValueKey<String>('keywords-strip'),
                asset: strip.asset,
                crop: strip.crop,
                sourceSize: strip.sourceSize,
                displaySize: Size(width, height),
              ),
              line,
            ],
          ),
        );
      },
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
                        child: Card(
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
