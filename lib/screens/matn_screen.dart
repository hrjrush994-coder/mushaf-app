import 'package:flutter/material.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/sharh.dart';
import 'reader_screen.dart';

/// صفحة متن واحد: فهرس الأبواب مباشرة تحت شريط العنوان،
/// مع متابعة قراءة هذا المتن وحده وبحث داخله (أبواب/أبيات).
class MatnScreen extends StatefulWidget {
  const MatnScreen({super.key, required this.book});

  final Book book;

  @override
  State<MatnScreen> createState() => _MatnScreenState();
}

enum _SearchMode { chapters, bayts }

class _MatnScreenState extends State<MatnScreen> {
  final TextEditingController _searchController = TextEditingController();
  int? _lastPage;
  String _query = '';
  _SearchMode _mode = _SearchMode.chapters;
  SharhBook? _sharh;

  @override
  void initState() {
    super.initState();
    _loadLastPage();
    loadSharh(widget.book.id).then((book) {
      if (mounted) setState(() => _sharh = book);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLastPage() async {
    final page = await BookmarkStore.lastPage(widget.book.id);
    if (mounted) {
      setState(
        () => _lastPage = page == null ? null : widget.book.clampPage(page),
      );
    }
  }

  void _openPage(int page, {String? title}) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ReaderScreen(
              book: widget.book,
              initialPage: page,
              title: title,
            ),
          ),
        )
        .then((_) => _loadLastPage());
  }

  List<Chapter> get _filteredChapters {
    final q = normalizeArabic(_query.trim());
    if (q.isEmpty) return widget.book.chapters;
    return widget.book.chapters
        .where((c) => normalizeArabic(c.title).contains(q))
        .toList();
  }

  List<SharhSearchResult> get _baytResults {
    final sharh = _sharh;
    if (sharh == null || _query.trim().isEmpty) {
      return const <SharhSearchResult>[];
    }
    return searchSharhBooks([sharh], _query);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.book.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'فهرس الأبواب',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                if (_lastPage != null)
                  FilledButton.tonalIcon(
                    onPressed: () => _openPage(
                      _lastPage!,
                      title: 'متابعة القراءة — صفحة $_lastPage',
                    ),
                    icon: const Icon(Icons.bookmark, size: 18),
                    label: Text('متابعة القراءة من صفحة $_lastPage'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchController,
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: _mode == _SearchMode.chapters
                    ? 'ابحث عن باب...'
                    : 'ابحث عن كلمة أو بيت...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _searchController.clear();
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('بحث في الأبواب'),
                  selected: _mode == _SearchMode.chapters,
                  onSelected: (_) =>
                      setState(() => _mode = _SearchMode.chapters),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('بحث عن كلمة أو بيت'),
                  selected: _mode == _SearchMode.bayts,
                  onSelected: (_) => setState(() => _mode = _SearchMode.bayts),
                ),
              ],
            ),
          ),
          Expanded(
            child: _mode == _SearchMode.chapters
                ? _buildChapterList()
                : _buildBaytResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterList() {
    final chapters = _filteredChapters;
    if (chapters.isEmpty) {
      return Center(child: Text('لا توجد أبواب مطابقة لـ "${_query.trim()}"'));
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: chapters.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        final number = widget.book.chapters.indexOf(chapter) + 1;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFF0B6B4F),
            foregroundColor: Colors.white,
            child: Text('$number'),
          ),
          title: Text(
            chapter.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          subtitle: Text('صفحة ${chapter.page}'),
          trailing: const Icon(Icons.chevron_left, color: Color(0xFFC9A227)),
          onTap: () => _openPage(chapter.page, title: chapter.title),
        );
      },
    );
  }

  Widget _buildBaytResults() {
    if (_query.trim().isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'اكتب كلمة أو جملة للبحث في أبيات هذا المتن.\n'
            'البحث لا يفرّق بين الحروف بالتشكيل أو بدونه.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        ),
      );
    }
    if (_sharh == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final results = _baytResults;
    if (results.isEmpty) {
      return Center(
        child: Text('لا توجد نتائج مطابقة لـ "${_query.trim()}" في هذا المتن.'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final bayt = results[index].bayt;
        return ListTile(
          title: _highlightedBayt(bayt.t, _query),
          subtitle: Text('${bayt.c} • صفحة ${bayt.p}'),
          trailing: const Icon(Icons.chevron_left, color: Color(0xFFC9A227)),
          onTap: () => _openPage(bayt.p, title: bayt.c),
        );
      },
    );
  }

  Widget _highlightedBayt(String text, String query) {
    final range = findMatchRange(text, query);
    const baseStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
      height: 1.6,
    );
    if (range == null) return Text(text, style: baseStyle);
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
