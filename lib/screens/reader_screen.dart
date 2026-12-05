import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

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

  final PdfViewerController _controller = PdfViewerController();
  final TextEditingController _pageFieldController = TextEditingController();
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _pageFieldController.text = '$_currentPage';
    _saveLastPage(_currentPage);
  }

  @override
  void dispose() {
    _controller.dispose();
    _pageFieldController.dispose();
    super.dispose();
  }

  Future<void> _saveLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page);
  }

  void _onPageChanged(PdfPageChangedDetails details) {
    final page = details.newPageNumber;
    if (page != _currentPage) {
      setState(() {
        _currentPage = page;
        _pageFieldController.text = '$page';
      });
      _saveLastPage(page);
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
        const SnackBar(content: Text('رقم الصفحة لازم يكون بين 1 و $_totalPages')),
      );
      return;
    }
    _controller.jumpToPage(value);
    FocusScope.of(context).unfocus();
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
          Expanded(
            child: SfPdfViewer.asset(
              'assets/mushaf.pdf',
              controller: _controller,
              initialPageNumber: widget.initialPage,
              onPageChanged: _onPageChanged,
              enableDoubleTapZooming: true,
              enableTextSelection: false,
              canShowScrollHead: true,
              canShowScrollStatus: true,
              pageLayoutMode: PdfPageLayoutMode.single,
            ),
          ),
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
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    tooltip: 'الصفحة السابقة',
                    onPressed: _currentPage > 1
                        ? () => _controller.previousPage()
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
                        ? () => _controller.nextPage()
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
}
