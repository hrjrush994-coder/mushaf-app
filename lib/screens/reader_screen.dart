import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';

/// قارئ الكتب باتجاه عربي صحيح.
///
/// الصفحات تُقلَّب مثل المصحف الورقي تمامًا: السحب باتجاه الشمال
/// (لليسار) ينتقل للصفحة التالية، والصفحة الجديدة تدخل من جهة اليمين
/// متحركة شمالًا. يتحقق ذلك عبر [PageView] عادي (`reverse: false`).
///
/// القارئ عام: يعمل للمصاحف (604 صفحات) وللمتون (صفحات أقل)، ويحفظ آخر
/// صفحة لكل كتاب على حدة، ويوفّر إشارتي الورد والإجازة العامتين.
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

class _ReaderScreenState extends State<ReaderScreen> {
  /// عرض الصفحة المُصيَّرة بالبكسل (الارتفاع يُحسب من نسبة الصفحة).
  static const double _renderWidth = 1080;

  /// أقصى عدد صفحات مصيَّرة نحتفظ بها في الذاكرة.
  static const int _maxCachedPages = 9;

  final TextEditingController _pageFieldController = TextEditingController();
  final ValueNotifier<int> _cacheTick = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isZoomed = ValueNotifier<bool>(false);
  late final PageController _pageController;

  PdfDocument? _doc;
  String? _loadError;
  int _currentPage = 1;
  Bookmark? _wird;
  Bookmark? _ijazah;

  /// رقم الصفحة -> صورة الصفحة (JPEG) في الذاكرة.
  final Map<int, Uint8List> _cache = <int, Uint8List>{};

  /// صفحات قيد التصيير حاليًا (حتى لا نطلب نفس الصفحة مرتين).
  final Set<int> _rendering = <int>{};

  int get _totalPages => widget.book.totalPages;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage < 1
        ? 1
        : (widget.initialPage > _totalPages
            ? _totalPages
            : widget.initialPage);
    _pageFieldController.text = '$_currentPage';
    _pageController = PageController(initialPage: _currentPage - 1);
    _saveLastPage(_currentPage);
    _loadBookmarks();
    _openDocument();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pageFieldController.dispose();
    _cacheTick.dispose();
    _isZoomed.dispose();
    _doc?.close();
    super.dispose();
  }

  Future<void> _openDocument() async {
    try {
      final doc = await PdfDocument.openAsset(widget.book.asset);
      if (!mounted) {
        await doc.close();
        return;
      }
      setState(() => _doc = doc);
      _precacheAround(_currentPage);
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = 'تعذّر فتح الكتاب، حاول مرة أخرى.');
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

  Future<void> _saveLastPage(int page) async {
    await BookmarkStore.saveLastPage(widget.book.id, page);
  }

  /// يصيّر صفحة إلى صورة ويحفظها في الذاكرة، ثم يُشعِر واجهة الصفحة.
  Future<void> _renderPage(int pageNumber) async {
    final doc = _doc;
    if (doc == null ||
        _cache.containsKey(pageNumber) ||
        _rendering.contains(pageNumber) ||
        pageNumber < 1 ||
        pageNumber > _totalPages) {
      return;
    }
    _rendering.add(pageNumber);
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
        _cache[pageNumber] = image.bytes;
        _pruneCache();
        _cacheTick.value++;
      }
    } catch (_) {
      // تبقى الصفحة غير مصيَّرة؛ تُعاد المحاولة عند ظهورها.
    } finally {
      _rendering.remove(pageNumber);
    }
  }

  /// يصيّر الصفحة الحالية وجيرانها مسبقًا ليكون التقليب سلسًا.
  ///
  /// التقليب السلس على شاشات 120Hz (ProMotion): الصفحة التالية تكون
  /// مصيَّرة وجاهزة قبل وصول السحبة إليها، فلا ينتظر التمرير أي تصيير.
  /// لا يوجد أي تحديد لمعدل الإطارات في التطبيق؛ Flutter على iOS يعرض
  /// بمعدل تحديث الشاشة نفسه (حتى 120 إطارًا في الثانية على أجهزة
  /// ProMotion).
  void _precacheAround(int page) {
    for (final p in <int>[page, page + 1, page - 1, page + 2, page - 2]) {
      if (p >= 1 && p <= _totalPages) {
        unawaited(_renderPage(p));
      }
    }
  }

  /// يحتفظ فقط بالصفحات القريبة من الصفحة الحالية.
  void _pruneCache() {
    if (_cache.length <= _maxCachedPages) return;
    final keep = <int>{
      for (var p = _currentPage - 4; p <= _currentPage + 4; p++) p,
    };
    _cache.removeWhere((page, _) => !keep.contains(page));
  }

  void _onPageChanged(int index) {
    final page = index + 1;
    if (page == _currentPage) return;
    setState(() {
      _currentPage = page;
      _pageFieldController.text = '$page';
    });
    _saveLastPage(page);
    _precacheAround(page);
  }

  void _goToPage(int page) {
    if (page < 1 || page > _totalPages) return;
    FocusScope.of(context).unfocus();
    _pageController.animateToPage(
      page - 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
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
      await BookmarkStore.setWird(widget.book.id, _currentPage);
    } else {
      await BookmarkStore.setIjazah(widget.book.id, _currentPage);
    }
    await _loadBookmarks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isWird
                ? 'تم حفظ الورد: ${widget.book.title} — صفحة $_currentPage'
                : 'تم حفظ الإجازة: ${widget.book.title} — صفحة $_currentPage',
          ),
        ),
      );
    }
  }

  void _jumpToBookmark(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    if (book == null) return;
    if (book.id == widget.book.id) {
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

  void _showChapters() {
    final chapters = widget.book.chapters;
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
      appBar: AppBar(
        title: Text(widget.title ?? widget.book.title),
        actions: [
          if (widget.book.chapters.isNotEmpty)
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
                  child: Text('الذهاب إلى الورد: ${_bookmarkLabel(_wird!)}'),
                ),
              if (_ijazah != null)
                PopupMenuItem<String>(
                  value: 'ijazah_go',
                  child: Text('الذهاب إلى الإجازة: ${_bookmarkLabel(_ijazah!)}'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildReaderBody()),
          // Bottom bar: page indicator + jump to page
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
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
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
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
    );
  }

  Widget _buildReaderBody() {
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                setState(() => _loadError = null);
                _openDocument();
              },
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    if (_doc == null) {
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
    // أثناء التكبير يُمنع تقليب الصفحات حتى لا يتعارض مع تحريك الصورة.
    return ValueListenableBuilder<bool>(
      valueListenable: _isZoomed,
      builder: (context, zoomed, _) {
        return PageView.builder(
          controller: _pageController,
          // مثل المصحف الورقي: السحب للشمال = الصفحة التالية،
          // والصفحة الجديدة تدخل من جهة اليمين.
          reverse: false,
          physics: zoomed
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          itemCount: _totalPages,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, index) {
            final pageNumber = index + 1;
            return _BookPage(
              pageNumber: pageNumber,
              cache: _cache,
              cacheTick: _cacheTick,
              onRequestRender: () => _renderPage(pageNumber),
              onZoomChanged: (zoomedIn) {
                if (_isZoomed.value != zoomedIn) {
                  _isZoomed.value = zoomedIn;
                }
              },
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
  });

  final int pageNumber;
  final Map<int, Uint8List> cache;
  final ValueNotifier<int> cacheTick;
  final VoidCallback onRequestRender;
  final ValueChanged<bool> onZoomChanged;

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
