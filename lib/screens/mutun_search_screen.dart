// البحث النصي في المتون الثلاثة: يطابق بلا تشكيل ولا تطويل
// (أ/إ/آ ← ا، ة ← ه، ى ← ي) لكنه يعرض نص البيت الأصلي، مع
// تظليل الجزء المطابق. الضغطة على نتيجة تفتح المتن على صفحتها.

import 'package:flutter/material.dart';

import '../data/books.dart';
import '../data/sharh.dart';
import 'reader_screen.dart';

class MutunSearchScreen extends StatefulWidget {
  const MutunSearchScreen({super.key});

  @override
  State<MutunSearchScreen> createState() => _MutunSearchScreenState();
}

class _MutunSearchScreenState extends State<MutunSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  List<SharhBook>? _books;
  String _query = '';

  @override
  void initState() {
    super.initState();
    loadAllSharh().then((books) {
      if (mounted) setState(() => _books = books);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SharhSearchResult> get _results {
    final books = _books;
    if (books == null) return const <SharhSearchResult>[];
    return searchSharhBooks(books, _query);
  }

  void _openResult(SharhSearchResult result) {
    final book = findBook(result.bookId);
    if (book == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(book: book, initialPage: result.bayt.p),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    final query = _query.trim();
    final searching = query.isNotEmpty;
    final results = _results;

    return Scaffold(
      appBar: AppBar(title: const Text('ابحث في المتون')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              textAlign: TextAlign.right,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'اكتب كلمة أو جملة...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (_books == null)
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: green),
                    SizedBox(height: 12),
                    Text('جاري تحميل المتون...'),
                  ],
                ),
              ),
            )
          else if (!searching)
            const Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'اكتب كلمة أو جملة للبحث في المتون الثلاثة:\n'
                    'الشاطبية، والمقدمة الجزرية، وتحفة الأطفال.\n'
                    'البحث لا يفرّق بين الحروف بالتشكيل أو بدونه.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.black54),
                  ),
                ),
              ),
            )
          else if (results.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'لا توجد نتائج مطابقة لـ "$query" في المتون.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: results.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final result = results[index];
                  final bayt = result.bayt;
                  return ListTile(
                    title: _highlightedBayt(bayt.t, query),
                    subtitle: Text(
                      '${result.matnTitle} • ${bayt.c} • صفحة ${bayt.p}',
                    ),
                    trailing: const Icon(
                      Icons.chevron_left,
                      color: Color(0xFFC9A227),
                    ),
                    onTap: () => _openResult(result),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// نص البيت مع تظليل الجزء المطابق للاستعلام (إن أمكن تحديده).
  Widget _highlightedBayt(String text, String query) {
    final range = findMatchRange(text, query);
    const baseStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
      height: 1.6,
    );
    if (range == null) {
      return Text(text, style: baseStyle);
    }
    return RichText(
      text: TextSpan(
        style: baseStyle.copyWith(color: Colors.black87),
        children: [
          if (range.start > 0) TextSpan(text: text.substring(0, range.start)),
          TextSpan(
            text: text.substring(range.start, range.end),
            style: const TextStyle(backgroundColor: Color(0xFFFFE58A)),
          ),
          if (range.end < text.length)
            TextSpan(text: text.substring(range.end)),
        ],
      ),
    );
  }
}
