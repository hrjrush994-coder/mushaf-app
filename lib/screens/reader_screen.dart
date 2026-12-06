import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قارئ المصحف باتجاه عربي صحيح.
///
/// الصفحات تُقلَّب مثل المصحف الورقي تمامًا: السحب باتجاه الشمال
/// (لليسار) ينتقل للصفحة التالية، والصفحة الجديدة تدخل من جهة اليمين
/// متحركة شمالًا. يتحقق ذلك عبر [PageView] عادي (`reverse: false`).
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.initialPage, this.title});

  final int initialPage;
  final String? title;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  static const String _lastPageKey = 'last_read_page';
  static const int _totalPages = 604;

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

  /// رقم الصفحة -> صورة الصفحة (JPEG) في الذاكرة.
  final Map<int, Uint8List> _cache = <int, Uint8List>{};

  /// صفحات قيد التصيير حاليًا (حتى لا نطلب نفس الصفحة مرتين).
  final Set<int> _rendering = <int>{};

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage < 1
        ? 1
        : (widget.initialPage > _totalPages ? _totalPages : widget.initialPage);
    _pageFieldController.text = '$_currentPage';
    _pageController = PageController(initialPage: _currentPage - 1);
    _saveLastPage(_currentPage);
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
      final doc = await PdfDocument.openAsset('assets/mushaf.pdf');
      if (!mounted) {
        await doc.close();
        return;
      }
      setState(() => _doc = doc);
      _precacheAround(_currentPage);
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = 'تعذّر فتح المصحف، حاول مرة أخرى.');
      }
    }
  }

  Future<void> _saveLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page);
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
        const SnackBar(content: Text('رقم الصفحة لازم يكون بين 1 و $_totalPages')),
      );
      return;
    }
    _goToPage(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'المصحف الشريف'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'حفظ موضع القراءة',
            onPressed: () {
              _saveLastPage(_currentPage);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('تم حفظ صفحة $_currentPage')),
              );
            },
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
            Text('جاري فتح المصحف...'),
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
            return _MushafPage(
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

/// صفحة واحدة من المصحف: صورة مصيَّرة مع تكبير باللمس (قرص/نقر مزدوج).
class _MushafPage extends StatefulWidget {
  const _MushafPage({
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
  State<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<_MushafPage> {
  final TransformationController _zoomController = TransformationController();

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
    widget.onZoomChanged(scale > 1.01);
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
