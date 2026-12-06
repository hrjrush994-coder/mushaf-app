import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/widget_sync.dart';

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
    if (book.id == _primary.book.id ||
        book.id == _secondary?.book.id) {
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
    setState(() => _fullScreen = true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _exitFullScreen() {
    if (!_fullScreen) return;
    setState(() => _fullScreen = false);
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
  }

  // ---------- وضع المقارنة ----------

  /// يفتح قائمة اختيار الرواية الثانية للمقارنة.
  void _pickCompareBook() {
    final candidates = mushafs
        .where((b) => b.id != _primary.book.id)
        .toList(growable: false);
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
                    'قارن مع رواية تانية',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    itemCount: candidates.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final book = candidates[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF0B6B4F),
                          foregroundColor: Colors.white,
                          child: Text('${mushafs.indexOf(book) + 1}'),
                        ),
                        title: Text(
                          book.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(book.subtitle),
                        trailing: const Icon(
                          Icons.chevron_left,
                          color: Color(0xFFC9A227),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          _startCompare(book);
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

  void _startCompare(Book book) {
    _secondary?.dispose();
    final session = _BookSession(book, _currentPage);
    setState(() => _secondary = session);
    _openSession(session);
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
    return Scaffold(
      appBar: _fullScreen
          ? null
          : AppBar(
              title: Text(widget.title ?? _primary.book.title),
              actions: [
                IconButton(
                  icon: const Icon(Icons.fullscreen),
                  tooltip: 'ملء الشاشة',
                  onPressed: _enterFullScreen,
                ),
                if (_primary.book.isMushaf && _secondary == null)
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
              Expanded(child: _buildReaderBody()),
              // Bottom bar: page indicator + jump to page
              if (!_fullScreen)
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
        ],
      ),
    );
  }

  Widget _buildReaderBody() {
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
    if (_primary.doc == null) {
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
    final secondary = _secondary;
    if (secondary == null) {
      return _buildBookView(_primary);
    }
    // وضع المقارنة: الأساسي يمينًا والثاني شمالًا (ترتيب الأبناء في
    // الـ Row مع اتجاه RTL يضع الأول على اليمين).
    return Row(
      children: [
        Expanded(child: _buildCompareHalf(_primary, isMain: true)),
        Expanded(child: _buildCompareHalf(secondary, isMain: false)),
      ],
    );
  }

  /// نصف شاشة في وضع المقارنة: عنوان الرواية فوق صفحاتها.
  Widget _buildCompareHalf(_BookSession session, {required bool isMain}) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: const Color(0xFF0B6B4F),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  session.book.title,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (!isMain) ...[
                IconButton(
                  icon: const Icon(Icons.swap_horiz, color: Colors.white),
                  iconSize: 20,
                  tooltip: 'تبديل الجانبين',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _swapCompare,
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.compare_arrows, color: Colors.white),
                  iconSize: 20,
                  tooltip: 'تغيير الرواية الثانية',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _pickCompareBook,
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  iconSize: 20,
                  tooltip: 'إنهاء المقارنة',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _exitCompare,
                ),
              ],
            ],
          ),
        ),
        Expanded(child: _buildBookView(session)),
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
              onRequestRender: () => _renderPage(session, pageNumber),
              onZoomChanged: (zoomedIn) {
                if (_isZoomed.value != zoomedIn) {
                  _isZoomed.value = zoomedIn;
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

/// صفحة واحدة من الكتاب: صورة مصيَّرة مع تكبير باللمس (قرص/نقر مزدوج).
class _BookPage extends StatefulWidget {
  const _BookPage({
    required this.pageNumber,
    required this.cache,
    required this.cacheTick,
    required this.onRequestRender,
    required this.onZoomChanged,
    this.onSingleTap,
  });

  final int pageNumber;
  final Map<int, Uint8List> cache;
  final ValueNotifier<int> cacheTick;
  final VoidCallback onRequestRender;
  final ValueChanged<bool> onZoomChanged;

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
    _zoomController.addListener(_onZoomChanged);
  }

  @override
  void dispose() {
    _zoomController.removeListener(_onZoomChanged);
    _zoomController.dispose();
    super.dispose();
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final zoomedIn = scale > 1.01;
    widget.onZoomChanged(zoomedIn);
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
