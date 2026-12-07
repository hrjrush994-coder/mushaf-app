// ورقة شرح صفحة المتن الحالية: شرح كل أبيات الصفحة، حتى لو
// امتدت الصفحة على بابين، مع مقدمة الكتاب وخاتمته للجزرية.

import 'package:flutter/material.dart';

import '../data/books.dart';
import '../data/sharh.dart';

/// يفتح ورقة الشرح السفلية لصفحة [page] من متن [book].
/// لا يُستدعى إلا للمتون (isMushaf == false).
void showSharhSheet(
  BuildContext context, {
  required Book book,
  required int page,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (context, scrollController) {
          return _SharhSheet(
            book: book,
            page: page,
            scrollController: scrollController,
          );
        },
      );
    },
  );
}

class _SharhSheet extends StatelessWidget {
  const _SharhSheet({
    required this.book,
    required this.page,
    required this.scrollController,
  });

  final Book book;
  final int page;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SharhBook>(
      future: loadSharh(book.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF0B6B4F)),
                SizedBox(height: 12),
                Text('جاري تحميل الشرح...'),
              ],
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'تعذّر تحميل الشرح، حاول مرة أخرى.',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final sharh = snapshot.data!;
        return _SharhContent(
          book: book,
          page: page,
          sharh: sharh,
          scrollController: scrollController,
        );
      },
    );
  }
}

class _SharhContent extends StatelessWidget {
  const _SharhContent({
    required this.book,
    required this.page,
    required this.sharh,
    required this.scrollController,
  });

  final Book book;
  final int page;
  final SharhBook sharh;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);
    final pageBayts = sharh.baytsForPage(page);
    final blocks = sharh.blocksForPage(page);
    final hasIntro = sharh.intro != null && pageBayts.any((b) => b.n == 1);
    final hasKhatimah =
        sharh.khatimah != null && pageBayts.any((b) => b.n == sharh.totalBayts);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Column(
            children: [
              Text(
                'شرح ${book.title} — صفحة $page',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: green,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sharh.sharhTitle +
                    (sharh.sharhAuthor != null
                        ? ' — ${sharh.sharhAuthor}'
                        : ''),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.black54),
              ),
              Text(
                sharh.source,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black45),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: pageBayts.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'لا يوجد شرح في هذه الصفحة من المتن.',
                      style: TextStyle(fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (hasIntro) ...[
                      _sectionTitle('مقدمة الكتاب'),
                      SelectableText(
                        sharh.intro!,
                        style: const TextStyle(fontSize: 16, height: 1.8),
                      ),
                      const SizedBox(height: 16),
                    ],
                    for (final block in blocks) _blockCard(block, gold),
                    if (hasKhatimah) ...[
                      _sectionTitle('خاتمة الكتاب'),
                      SelectableText(
                        sharh.khatimah!,
                        style: const TextStyle(fontSize: 16, height: 1.8),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0B6B4F),
        ),
      ),
    );
  }

  /// بطاقة بلوك شرح واحد: ترويسته نطاق الأبيات وأسماء الأبواب،
  /// ثم نص البيت (أو الأبيات) الذي يغطيه، ثم نص الشرح كاملًا.
  Widget _blockCard(SharhBlock block, Color gold) {
    final numbers = block.bayts;
    final first = numbers.reduce((a, b) => a < b ? a : b);
    final last = numbers.reduce((a, b) => a > b ? a : b);
    final rangeLabel = first == last ? 'البيت $first' : 'الأبيات $first–$last';
    final covered = numbers
        .map(sharh.baytByNumber)
        .whereType<SharhBayt>()
        .toList(growable: false);
    final chapters = <String>[];
    for (final bayt in covered) {
      if (!chapters.contains(bayt.c)) chapters.add(bayt.c);
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rangeLabel,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0B6B4F),
              ),
            ),
            if (chapters.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  chapters.join('، '),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            for (final bayt in covered)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  bayt.t,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    height: 1.7,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            // نص الشرح يُعرض كما هو تمامًا، بما فيه علامات [تصوير].
            SelectableText(
              block.text,
              style: const TextStyle(fontSize: 16, height: 1.8),
            ),
          ],
        ),
      ),
    );
  }
}
