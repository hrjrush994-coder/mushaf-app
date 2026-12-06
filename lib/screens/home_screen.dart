import 'package:flutter/material.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import 'matn_screen.dart';
import 'mushaf_detail_screen.dart';
import 'reader_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  /// آخر صفحة لكل كتاب (بحسب معرّفه).
  Map<String, int> _lastPages = {};
  Bookmark? _wird;
  Bookmark? _ijazah;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _reload();
  }

  Future<void> _reload() async {
    final lastPages = <String, int>{};
    for (final book in allBooks) {
      final page = await BookmarkStore.lastPage(book.id);
      if (page != null && page > book.startPage) {
        lastPages[book.id] = page;
      }
    }
    final wird = await BookmarkStore.wird();
    final ijazah = await BookmarkStore.ijazah();
    if (mounted) {
      setState(() {
        _lastPages = lastPages;
        _wird = wird;
        _ijazah = ijazah;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Book> get _filteredMushafs {
    final q = _query.trim();
    if (q.isEmpty) return mushafs;
    return mushafs.where((b) {
      return b.title.contains(q) || b.subtitle.contains(q);
    }).toList();
  }

  void _openBook(Book book, int page, {String? title}) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) =>
                ReaderScreen(book: book, initialPage: page, title: title),
          ),
        )
        .then((_) => _reload());
  }

  void _openBookmark(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    if (book == null) return;
    _openBook(book, bookmark.page);
  }

  void _openMushafDetail(Book book) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (_) => MushafDetailScreen(book: book)),
        )
        .then((_) => _reload());
  }

  void _openMatn(Book book) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => MatnScreen(book: book)))
        .then((_) => _reload());
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);

    return Scaffold(
      appBar: AppBar(
        // بلا عنوان: التبويبان (المصاحف / المتون) أول حاجة فوق في الواجهة.
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: gold,
          tabs: const [
            Tab(icon: Icon(Icons.menu_book), text: 'المصاحف'),
            Tab(icon: Icon(Icons.library_books), text: 'المتون'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Header banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            decoration: const BoxDecoration(
              color: green,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                const Text(
                  'مصاحف القراءات العشر',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '21 مصحفًا بروايات القراءات العشر • 3 متون',
                  style: TextStyle(color: Color(0xFFE8D98A), fontSize: 15),
                ),
                const SizedBox(height: 12),
                if (_wird != null || _ijazah != null)
                  Row(
                    children: [
                      if (_wird != null)
                        Expanded(
                          child: _bookmarkChip(
                            icon: Icons.bookmark,
                            label: 'الورد',
                            detail: _bookmarkDetail(_wird!),
                            onTap: () => _openBookmark(_wird!),
                          ),
                        ),
                      if (_wird != null && _ijazah != null)
                        const SizedBox(width: 8),
                      if (_ijazah != null)
                        Expanded(
                          child: _bookmarkChip(
                            icon: Icons.school,
                            label: 'الإجازة',
                            detail: _bookmarkDetail(_ijazah!),
                            onTap: () => _openBookmark(_ijazah!),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildMushafList(),
                _buildMatnList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _bookmarkDetail(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    final name = book?.title ?? '';
    return '$name • صفحة ${bookmark.page}';
  }

  Widget _bookmarkChip({
    required IconData icon,
    required String label,
    required String detail,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFC9A227),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.black87, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMushafList() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: 'ابحث عن رواية...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: _filteredMushafs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final book = _filteredMushafs[index];
              final lastPage = _lastPages[book.id];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF0B6B4F),
                  foregroundColor: Colors.white,
                  child: Text('${mushafs.indexOf(book) + 1}'),
                ),
                title: Text(
                  book.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  lastPage != null
                      ? '${book.subtitle} • متابعة من صفحة $lastPage'
                      : book.subtitle,
                ),
                trailing: const Icon(
                  Icons.chevron_left,
                  color: Color(0xFFC9A227),
                ),
                onTap: () => _openMushafDetail(book),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMatnList() {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: mutun.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final book = mutun[index];
        final lastPage = _lastPages[book.id];
        return InkWell(
          onTap: () => _openMatn(book),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC9A227), width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_stories,
                  color: Color(0xFF0B6B4F),
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0B6B4F),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        book.subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                        ),
                      ),
                      if (lastPage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'متابعة من صفحة $lastPage',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0B6B4F),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'فهرس الأبواب: ${book.chapters.length} بابًا',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left, color: Color(0xFFC9A227)),
              ],
            ),
          ),
        );
      },
    );
  }
}
