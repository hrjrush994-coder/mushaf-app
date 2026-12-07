import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/surahs.dart';
import '../data/widget_sync.dart';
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

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

/// جلسة كتاب واحدة: مستند PDF + ذاكرة الصفحات المصيَّرة + متحكم التقليب.
/// القارئ العادي له جلسة واحدة؛ وضع المقارنة له جلستان.
class _BookSession {
  _BookSession(this.book, int initialPage)
      : controller = PageController(initialPage: initialPage - 1);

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
    doc?.close();
  }
}

class _ReaderScreenState extends State<ReaderScreen> {
  /// عرض الصفحة المُصيَّرة بالبكسل (الارتفاع يُحسب من نسبة الصفحة).
  static const double _renderWidth = 1080;

  /// أقصى عدد صفحات مصيَّرة نحتفظ بها في الذاكرة لكل جلسة.
  static const int _maxCachedPages = 9;

  final TextEditingController _pageFieldController = TextEditingController();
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
  Bookmark? _wird;
  Bookmark? _ijazah;

  /// ملء الشاشة: إخفاء الشريط العلوي والسفلي.
  bool _fullScreen = false;

  int get _totalPages => _primary.book.totalPages;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage < 1
        ? 1
        : (widget.initialPage > widget.book.totalPages
            ? widget.book.totalPages
            : widget.initialPage);
    _pageFieldController.text = '$_currentPage';
    _primary = _BookSession(widget.book, _currentPage);
    _saveLastPage(_primary.book.id, _currentPage);
    _loadBookmarks();
    _openSession(_primary);
  }

  @override
  void dispose() {
    _pageFieldController.dispose();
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
      final doc = await PdfDocument.openAsset(session.book.asset);
      if (!mounted) {
        await doc.close();
        return;
      }
      setState(() => session.doc = doc);
      // بعد تحميل المستند: ثبّت الجلسة على الصفحة الحالية حتى
      // لا تقفز المقارنة لصفحة تانية عند بدئها أو تغييرها.
      if (session.controller.hasClients &&
          (session.controller.page?.round() ?? -1) != _currentPage - 1) {
        session.controller.jumpToPage(_currentPage - 1);
      }
      _precacheAround(session, _currentPage);
    } catch (e) {
      if (mounted) {
        setState(() => session.loadError = 'تعذّر فتح الكتاب، حاول مرة أخرى.');
      }
    }
  }

  Future<void> _loadBookmarks() async {
    final wird = await BookmarkStore.wird();
    final ijazah = await BookmarkStore.ijazah();
    if (mounted) {
      setState(() {
        _wird = wird;
        _ijazah = ijazah;
      });
    }
  }

  Future<void> _saveLastPage(String bookId, int page) async {
    await BookmarkStore.saveLastPage(bookId, page);
  }

  /// يصيّر صفحة إلى صورة ويحفظها في ذاكرة الجلسة، ثم يُشعِر واجهتها.
  Future<void> _renderPage(_BookSession session, int pageNumber) async {
    final doc = session.doc;
    if (doc == null ||
        session.cache.containsKey(pageNumber) ||
        session.rendering.contains(pageNumber) ||
        pageNumber < 1 ||
        pageNumber > session.book.totalPages) {
      return;
    }
    session.rendering.add(pageNumber);
    try {
      final page = await doc.getPage(pageNumber);
      final height = _renderWidth * page.height / page.width;
      final image = await page.render(
        width: _renderWidth,
        height: height,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
        quality: 90,
      );
      await page.close();
      if (image != null && mounted) {
        session.cache[pageNumber] = image.bytes;
        _pruneCache(session);
        session.cacheTick.value++;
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
    for (final p in <int>[page, page + 1, page - 1, page + 2, page - 2]) {
      if (p >= 1 && p <= session.book.totalPages) {
        unawaited(_renderPage(session, p));
      }
    }
  }

  /// يحتفظ فقط بالصفحات القريبة من الصفحة الحالية.
  void _pruneCache(_BookSession session) {
    if (session.cache.length <= _maxCachedPages) return;
    final keep = <int>{
      for (var p = _currentPage - 4; p <= _currentPage + 4; p++) p,
    };
    session.cache.removeWhere((page, _) => !keep.contains(page));
  }

  void _onPageChanged(int index) {
    final page = index + 1;
    if (page == _currentPage) return;
    setState(() {
      _currentPage = page;
      _pageFieldController.text = '$page';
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
  }

  void _goToPage(int page) {
    if (page < 1 || page > _totalPages) return;
    FocusScope.of(context).unfocus();
    _primary.controller.animateToPage(
      page - 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    final secondary = _secondary;
    if (secondary != null && secondary.controller.hasClients) {
      secondary.controller.jumpToPage(page - 1);
    }
  }

  void _jumpToPage() {
    final value = int.tryParse(_pageFieldController.text.trim());
    if (value == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب رقم صفحة صحيح')),
      );
      return;
    }
    if (value < 1 || value > _totalPages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رقم الصفحة لازم يكون بين 1 و $_totalPages')),
      );
      return;
    }
    _goToPage(value);
  }

  Future<void> _setBookmark({required bool isWird}) async {
    if (isWird) {
      await BookmarkStore.setWird(_primary.book.id, _currentPage);
    } else {
      await BookmarkStore.setIjazah(_primary.book.id, _currentPage);
    }
    await _loadBookmarks();
    WidgetSync.sync();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isWird
                ? 'تم حفظ الورد: ${_primary.book.title} — صفحة $_currentPage'
                : 'تم حفظ الإجازة: ${_primary.book.title} — صفحة $_currentPage',
          ),
        ),
      );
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

  // ---------- وضع ملء الشاشة ----------

  void _enterFullScreen() {
    // إخفاء الأشرطة نفسه يتم في build عبر _applyUiMode.
    setState(() {
      _fullScreen = true;
      _pickerOpen = false;
    });
  }

  void _exitFullScreen() {
    if (!_fullScreen) return;
    setState(() => _fullScreen = false);
  }

  /// يطبّق وضع أشرطة النظام المناسب (مخفي عند ملء الشاشة أو
  /// عند المقارنة الأفقية)، ولا يستدعي النظام إلا عند التغيّر.
  void _applyUiMode(bool hideChrome) {
    final mode =
        hideChrome ? SystemUiMode.immersiveSticky : SystemUiMode.manual;
    if (_appliedUiMode == mode) return;
    _appliedUiMode = mode;
    if (hideChrome) {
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
        _primary.controller.jumpToPage(page - 1);
      }
      final secondary = _secondary;
      if (secondary != null && secondary.controller.hasClients) {
        secondary.controller.jumpToPage(page - 1);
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

  /// يبدّل الكتاب المفتوح برواية تانية في نفس القارئ، على نفس الصفحة.
  void _switchBook(Book book) {
    if (book.id == _primary.book.id) return;
    _exitCompare();
    final old = _primary;
    final session = _BookSession(book, _currentPage);
    old.dispose();
    setState(() => _primary = session);
    _saveLastPage(book.id, _currentPage);
    _openSession(session);
  }

  /// قائمة التنقّل السريع من داخل القارئ (من الزرار الجانبي الصغير).
  void _showQuickNavMenu() {
    final size = MediaQuery.of(context).size;
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        size.width - 240,
        size.height * 0.40,
        8,
        size.height * 0.40 + 140,
      ),
      items: const [
        PopupMenuItem<String>(
          value: 'home',
          child: Text('القائمة الرئيسية'),
        ),
        PopupMenuItem<String>(
          value: 'switch',
          child: Text('رواية تانية…'),
        ),
      ],
    ).then((value) {
      if (!mounted) return;
      if (value == 'home') {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else if (value == 'switch') {
        _showSwitchBookDialog();
      }
    });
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
  }

  /// يبدّل الجانبين: الرواية الثانية تصبح الأساسية يمينًا والعكس.
  void _swapCompare() {
    final secondary = _secondary;
    if (secondary == null) return;
    setState(() {
      _secondary = _primary;
      _primary = secondary;
    });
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
    // في المقارنة الأفقية: الصفحتان تملآن الشاشة كلها بلا أشرطة،
    // وتكبران تلقائيًا لملء الارتفاع (بلا فراغ فوق أو تحت).
    final hideChrome = _fullScreen ||
        (secondary != null && orientation == Orientation.landscape);
    _applyUiMode(hideChrome);
    // عند التدوير أثناء المقارنة: ثبّت الصفحتين على الصفحة الحالية.
    if (_lastOrientation != null &&
        _lastOrientation != orientation &&
        secondary != null) {
      _syncCompareToCurrentPage();
    }
    _lastOrientation = orientation;
    // في المقارنة يظهر اسم الكتاب الأساسي في الشريط العلوي،
    // واسم السورة الحيّ في شريط المقارنة نفسه (لا تكرار).
    final appBarTitle = secondary != null
        ? _primary.book.title
        : (widget.title ?? _primary.book.title);

    return Scaffold(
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
                  tooltip: 'الورد والإجازة',
                  onSelected: (value) async {
                    switch (value) {
                      case 'wird_set':
                        await _setBookmark(isWird: true);
                      case 'ijazah_set':
                        await _setBookmark(isWird: false);
                      case 'wird_go':
                        if (_wird != null) _jumpToBookmark(_wird!);
                      case 'ijazah_go':
                        if (_ijazah != null) _jumpToBookmark(_ijazah!);
                    }
                  },
                  itemBuilder: (context) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'wird_set',
                      child: Text('حفظ الورد هنا — صفحة $_currentPage'),
                    ),
                    PopupMenuItem<String>(
                      value: 'ijazah_set',
                      child: Text('حفظ الإجازة هنا — صفحة $_currentPage'),
                    ),
                    if (_wird != null)
                      PopupMenuItem<String>(
                        value: 'wird_go',
                        child: Text(
                          'الذهاب إلى الورد: ${_bookmarkLabel(_wird!)}',
                        ),
                      ),
                    if (_ijazah != null)
                      PopupMenuItem<String>(
                        value: 'ijazah_go',
                        child: Text(
                          'الذهاب إلى الإجازة: ${_bookmarkLabel(_ijazah!)}',
                        ),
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
          // زرار الخروج من ملء الشاشة (الضغطة على الصفحة تخرج أيضًا).
          if (_fullScreen)
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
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
          // أزرار المقارنة الأفقية (الشاشة بلا أشرطة): قائمة مضغوطة.
          if (secondary != null &&
              orientation == Orientation.landscape &&
              !_fullScreen)
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: Material(
                  color: Colors.black45,
                  shape: const CircleBorder(),
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Colors.white),
                    tooltip: 'خيارات المقارنة',
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      switch (value) {
                        case 'swap':
                          _swapCompare();
                        case 'change':
                          _togglePicker(forMain: false);
                        case 'exit':
                          _exitCompare();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem<String>(
                        value: 'swap',
                        child: Text('تبديل الجانبين'),
                      ),
                      PopupMenuItem<String>(
                        value: 'change',
                        child: Text('تغيير الرواية الثانية'),
                      ),
                      PopupMenuItem<String>(
                        value: 'exit',
                        child: Text('إنهاء المقارنة'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // زرار التنقّل السريع الجانبي (صغير، على الجانب فقط).
          if (!hideChrome)
            Positioned(
              right: 0,
              top: MediaQuery.of(context).size.height * 0.42,
              child: _buildSideNavPill(),
            ),
          // قائمة اختيار الرواية في المقارنة الأفقية (منسدلة عائمة).
          if (_pickerOpen &&
              secondary != null &&
              orientation == Orientation.landscape &&
              !_fullScreen)
            Positioned(
              top: 56,
              left: 16,
              right: 16,
              child: _buildComparePicker(),
            ),
        ],
      ),
    );
  }

  /// الأشرطة السفلية: شريط الزوم (تحت المصحف مباشرة) وفي آخره
  /// يمينًا زرار ملء الشاشة، ثم الشريط الأخضر (رقم الصفحة والانتقال).
  Widget _buildBottomControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          color: const Color(0xFFF5F5F0),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.fullscreen),
                tooltip: 'ملء الشاشة',
                color: const Color(0xFF0B6B4F),
                onPressed: _enterFullScreen,
              ),
              IconButton(
                icon: const Icon(Icons.zoom_in),
                tooltip: 'تكبير',
                color: const Color(0xFF0B6B4F),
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
                      divisions: 30,
                      activeColor: const Color(0xFF0B6B4F),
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
                color: const Color(0xFF0B6B4F),
                onPressed: () => _zoomScale.value = 1.0,
              ),
            ],
          ),
        ),
        // Bottom bar: page indicator + jump to page
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFF0B6B4F),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                // مثل المصحف الورقي: "السابقة" على اليمين وسهمها
                // لليمين، و"التالية" على الشمال وسهمها للشمال.
                IconButton(
                  icon: const Icon(
                    Icons.chevron_right,
                    color: Colors.white,
                  ),
                  tooltip: 'الصفحة السابقة',
                  onPressed: _currentPage > 1
                      ? () => _goToPage(_currentPage - 1)
                      : null,
                ),
                Expanded(
                  child: Text(
                    'صفحة $_currentPage من $_totalPages',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.chevron_left,
                    color: Colors.white,
                  ),
                  tooltip: 'الصفحة التالية',
                  onPressed: _currentPage < _totalPages
                      ? () => _goToPage(_currentPage + 1)
                      : null,
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 70,
                  child: TextField(
                    controller: _pageFieldController,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    style: const TextStyle(color: Colors.black87),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 4,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      hintText: 'صفحة',
                    ),
                    onSubmitted: (_) => _jumpToPage(),
                  ),
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: _jumpToPage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC9A227),
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('اذهب'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// زرار التنقّل السريع: شريط صغير على جانب الشاشة (لا يأخذ
  /// مكانًا كبيرًا)، يفتح قائمة مضغوطة للتبديل أو العودة للقائمة.
  Widget _buildSideNavPill() {
    return Material(
      color: const Color(0xFF0B6B4F).withValues(alpha: 0.85),
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(16),
        bottomLeft: Radius.circular(16),
      ),
      child: InkWell(
        onTap: _showQuickNavMenu,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          bottomLeft: Radius.circular(16),
        ),
        child: const SizedBox(
          width: 30,
          height: 64,
          child: Icon(Icons.more_vert, color: Colors.white, size: 20),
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
    if (_primary.doc == null) {
      // أثناء التحميل: في وضع المقارنة يظهر شريط المقارنة الموحّد
      // فورًا (اسم السورة والروايتان معروفان قبل تحميل الـ PDF)،
      // وتحته مؤشر التحميل بدل الصفحتين.
      if (secondary != null) {
        return Column(
          children: [
            if (!hideChrome) _buildCompareHeader(),
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF0B6B4F)),
                    SizedBox(height: 12),
                    Text('جاري فتح الكتاب...'),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF0B6B4F)),
            SizedBox(height: 12),
            Text('جاري فتح الكتاب...'),
          ],
        ),
      );
    }
    if (secondary == null) {
      return _buildBookView(_primary);
    }
    // وضع المقارنة: شريط موحّد فوق (سورة ← الروايتان ← الأزرار)
    // ملاصق للمحتوى تحته بلا رفع، ثم الصفحتان جنبًا إلى جنب.
    // في ملء الشاشة أو الوضع الأفقي يُخفى الشريط فتملأ الصفحتان
    // الشاشة (وتكبران تلقائيًا عند التدوير).
    return Column(
      children: [
        if (!hideChrome) _buildCompareHeader(),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _buildCompareHalf(_primary, isMain: true)),
              Expanded(child: _buildCompareHalf(secondary, isMain: false)),
            ],
          ),
        ),
      ],
    );
  }

  /// شريط المقارنة الموحّد (يجلس ملاصقًا للمحتوى تحته، بلا رفع):
  /// اسم السورة، ثم الروايتان (الأساسية يمينًا والثانية شمالًا)،
  /// ثم أزرار التبديل والتغيير والإنهاء.
  Widget _buildCompareHeader() {
    final secondary = _secondary;
    if (secondary == null) return const SizedBox.shrink();
    const green = Color(0xFF0B6B4F);
    return Container(
      width: double.infinity,
      color: green,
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
              ),
              Expanded(
                child: InkWell(
                  onTap: () => _togglePicker(forMain: false),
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
        color: Colors.white,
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
                      ? const Icon(
                          Icons.check,
                          color: Color(0xFF0B6B4F),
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
          itemCount: session.book.totalPages,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, index) {
            final pageNumber = index + 1;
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
              // في ملء الشاشة: ضغطة واحدة على الصفحة تعيد الأشرطة.
              onSingleTap: _fullScreen ? _exitFullScreen : null,
            );
          },
        );
      },
    );
  }
}

/// صفحة واحدة من الكتاب: صورة مصيَّرة مع تكبير باللمس (قرص/نقر مزدوج)
/// أو بشريط الزوم السفلي (يُشارك مستوى التكبير مع كل الصفحات).
class _BookPage extends StatefulWidget {
  const _BookPage({
    required this.pageNumber,
    required this.cache,
    required this.cacheTick,
    required this.zoomScale,
    required this.onRequestRender,
    required this.onZoomChanged,
    required this.onZoomScaleChanged,
    this.onSingleTap,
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

  /// يُستدعى عند ضغطة واحدة (يُستخدم للخروج من ملء الشاشة).
  final VoidCallback? onSingleTap;

  @override
  State<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<_BookPage> {
  final TransformationController _zoomController = TransformationController();
  // التحريك الحر ممنوع إلا بعد التكبير: بدون زوم الصفحة ثابتة
  // والسحب يقلّب الصفحات فقط، أما بعد التكبير فيُسمح بالتحريك
  // للتنقل داخل الصفحة المكبَّرة.
  bool _zoomed = false;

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
  /// (متمركزًا)، بلا حلقة تغذية راجعة مع التغييرات المحلية.
  void _onExternalZoom() {
    final target = widget.zoomScale.value;
    final current = _zoomController.value.getMaxScaleOnAxis();
    if ((target - current).abs() < 0.01) return;
    _zoomController.value = Matrix4.diagonal3Values(target, target, 1.0);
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

  void _toggleZoom() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    if (scale > 1.01) {
      _zoomController.value = Matrix4.identity();
    } else {
      _zoomController.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.cacheTick,
      builder: (context, _) {
        final bytes = widget.cache[widget.pageNumber];
        if (bytes == null) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF0B6B4F)),
          );
        }
        return InteractiveViewer(
          transformationController: _zoomController,
          minScale: 1.0,
          maxScale: 4.0,
          // بدون زوم: لا تحريك حر للصفحة إطلاقًا (السحب يقلّب الصفحات).
          // بعد التكبير: التحريك مسموح للتنقل داخل الصفحة المكبَّرة.
          panEnabled: _zoomed,
          scaleEnabled: true,
          boundaryMargin: const EdgeInsets.all(40),
          child: GestureDetector(
            onTap: widget.onSingleTap,
            onDoubleTap: _toggleZoom,
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }
}
