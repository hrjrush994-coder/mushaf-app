// ورقة «الشواهد»: دليل الكلمات الملونة في صفحة ورش الحالية من
// الشاطبية (الأبيات فقط)، وجنب كل دليل زرار «إظهار الشرح»
// يظهر شرح الأبيات من الوافي (طلب يوسف 2026-12-29).

import 'package:flutter/material.dart';

import '../data/shawahid.dart';

void showShawahidSheet(BuildContext context, {required int page}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollController) => _ShawahidSheet(
        page: page,
        scrollController: scrollController,
      ),
    ),
  );
}

class _ShawahidSheet extends StatefulWidget {
  const _ShawahidSheet({required this.page, required this.scrollController});

  final int page;
  final ScrollController scrollController;

  @override
  State<_ShawahidSheet> createState() => _ShawahidSheetState();
}

class _ShawahidSheetState extends State<_ShawahidSheet> {
  final Set<int> _openSharh = {};

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    return FutureBuilder<List<ShawahidEntry>>(
      future: shawahidForPage(widget.page),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: green),
                SizedBox(height: 12),
                Text('جاري تحميل الشواهد...'),
              ],
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'تعذّر تحميل الشواهد، حاول مرة أخرى.',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final entries = snapshot.data!;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  Text(
                    'شواهد هذه الصفحة من الشاطبية',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.primary
                          : green,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ورش عن نافع — صفحة ${widget.page} • ${entries.length} موضعًا ملونًا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: entries.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد كلمات ملونة في هذه الصفحة.',
                          style: TextStyle(fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: widget.scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: entries.length,
                      itemBuilder: (context, i) =>
                          _entryCard(context, entries[i], i),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _entryCard(BuildContext context, ShawahidEntry entry, int index) {
    const gold = Color(0xFFC9A227);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final open = _openSharh.contains(index);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    entry.word,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: entry.color,
                      height: 1.4,
                    ),
                  ),
                ),
                Text(
                  entry.verse,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Text(
              entry.colorMeaning,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (entry.uncertain)
              const Text(
                'غير مؤكد — لم يتحقق دليله من الشرح بعد.',
                style: TextStyle(fontSize: 15, color: Color(0xFFB26A00)),
              )
            else ...[
              if (entry.bab != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    entry.bab!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: dark
                          ? Theme.of(context).colorScheme.primary
                          : const Color(0xFF0B6B4F),
                    ),
                  ),
                ),
              for (final bayt in entry.bayts)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: dark ? 0.14 : 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${bayt.n} — ${bayt.text}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.7,
                    ),
                  ),
                ),
              if (entry.sharh.isNotEmpty) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      open ? _openSharh.remove(index) : _openSharh.add(index);
                    }),
                    icon: Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                    ),
                    label: Text(open ? 'إخفاء الشرح' : 'إظهار الشرح'),
                  ),
                ),
                if (open)
                  SelectableText(
                    entry.sharh,
                    style: const TextStyle(fontSize: 16, height: 1.8),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
