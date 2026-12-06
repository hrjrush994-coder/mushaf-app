import 'package:flutter/material.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/surahs.dart';
import 'reader_screen.dart';

/// صفحة مصحف واحد: زر متابعة القراءة + فهرس السور + الأجزاء.
/// فهرس السور والأجزاء على ترقيم المصحف المدني (604 صفحات) وينطبق على
/// المصاحف الـ 21 جميعًا.
class MushafDetailScreen extends StatefulWidget {
  const MushafDetailScreen({super.key, required this.book});

  final Book book;

  @override
  State<MushafDetailScreen> createState() => _MushafDetailScreenState();
}

class _MushafDetailScreenState extends State<MushafDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int? _lastPage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadLastPage();
  }

  Future<void> _loadLastPage() async {
    final page = await BookmarkStore.lastPage(widget.book.id);
    if (mounted) {
      setState(() => _lastPage = page);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Surah> get _filteredSurahs {
    final q = _query.trim();
    if (q.isEmpty) return surahs;
    return surahs.where((s) {
      return s.name.contains(q) ||
          s.number.toString() == q ||
          s.startPage.toString() == q;
    }).toList();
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

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: gold,
          tabs: const [
            Tab(icon: Icon(Icons.menu_book), text: 'فهرس السور'),
            Tab(icon: Icon(Icons.grid_view), text: 'الأجزاء'),
          ],
        ),
      ),
      body: Column(
        children: [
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
                Text(
                  widget.book.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.book.subtitle,
                  style: const TextStyle(color: Color(0xFFE8D98A), fontSize: 15),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _openPage(
                    _lastPage ?? widget.book.startPage,
                    title: _lastPage != null
                        ? 'متابعة القراءة — صفحة $_lastPage'
                        : widget.book.title,
                  ),
                  icon: const Icon(Icons.bookmark),
                  label: Text(
                    _lastPage != null
                        ? 'متابعة القراءة من صفحة $_lastPage'
                        : 'ابدأ القراءة',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildSurahIndex(),
                _buildJuzGrid(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahIndex() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: 'ابحث عن سورة...',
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
            itemCount: _filteredSurahs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final s = _filteredSurahs[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF0B6B4F),
                  foregroundColor: Colors.white,
                  child: Text('${s.number}'),
                ),
                title: Text(
                  s.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  '${s.type} • ${s.ayahs} آية • صفحة ${s.startPage}',
                ),
                trailing: const Icon(
                  Icons.chevron_left,
                  color: Color(0xFFC9A227),
                ),
                onTap: () => _openPage(
                  s.startPage,
                  title: 'سورة ${s.name}',
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJuzGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.15,
      ),
      itemCount: ajza.length,
      itemBuilder: (context, index) {
        final j = ajza[index];
        return InkWell(
          onTap: () => _openPage(
            j.startPage,
            title: 'الجزء ${j.number}',
          ),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC9A227), width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.auto_stories,
                  color: Color(0xFF0B6B4F),
                  size: 28,
                ),
                const SizedBox(height: 6),
                Text(
                  'الجزء ${j.number}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0B6B4F),
                  ),
                ),
                Text(
                  'صفحة ${j.startPage}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
