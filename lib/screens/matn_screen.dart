import 'package:flutter/material.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import 'reader_screen.dart';

/// صفحة متن واحد: زر متابعة القراءة + فهرس الأبواب.
class MatnScreen extends StatefulWidget {
  const MatnScreen({super.key, required this.book});

  final Book book;

  @override
  State<MatnScreen> createState() => _MatnScreenState();
}

class _MatnScreenState extends State<MatnScreen> {
  int? _lastPage;

  @override
  void initState() {
    super.initState();
    _loadLastPage();
  }

  Future<void> _loadLastPage() async {
    final page = await BookmarkStore.lastPage(widget.book.id);
    if (mounted) {
      // صفحة محفوظة من إصدار سابق قد تقع خارج نطاق المتن
      // الحالي (صفحة الملحق 12) فتُقصّ إلى النطاق.
      setState(() => _lastPage = page == null
          ? null
          : widget.book.clampPage(page));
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

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);
    final chapters = widget.book.chapters;

    return Scaffold(
      appBar: AppBar(title: Text(widget.book.title)),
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
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                'فهرس الأبواب',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: chapters.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final chapter = chapters[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF0B6B4F),
                    foregroundColor: Colors.white,
                    child: Text('${index + 1}'),
                  ),
                  title: Text(
                    chapter.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text('صفحة ${chapter.page}'),
                  trailing: const Icon(
                    Icons.chevron_left,
                    color: Color(0xFFC9A227),
                  ),
                  onTap: () => _openPage(
                    chapter.page,
                    title: chapter.title,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
