// ورقة «الشواهد»: دليل الكلمات الملونة في الصفحة الحالية من
// الشاطبية (الأبيات فقط)، وجنب كل دليل زرار «إظهار الشرح»
// يظهر شرح الأبيات من الوافي (طلب يوسف 2026-12-29).
//
// إصلاحات ملاحظات التجربة (2026-12-29):
// 1) «إظهار الشرح» يفتح في مكانه بسلاسة ولا يقفز بالقائمة ولا
//    يفقد موضع التمرير — كان سبب القفز إعادة إنشاء الـFuture في
//    كل build فيعود مؤشر التحميل ويتصفر التمرير؛ صار التحميل
//    مرة واحدة في initState والشرح يتمدد بـAnimatedSize.
// 2) زرار تكبير/تصغير خط داخل الورقة مثل زرار تكبير الصفحة.

import 'package:flutter/material.dart';

import '../data/shawahid.dart';

void showShawahidSheet(
  BuildContext context, {
  required String bookId,
  required String bookTitle,
  required int page,
}) {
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
        bookId: bookId,
        bookTitle: bookTitle,
        page: page,
        scrollController: scrollController,
      ),
    ),
  );
}

class _ShawahidSheet extends StatefulWidget {
  const _ShawahidSheet({
    required this.bookId,
    required this.bookTitle,
    required this.page,
    required this.scrollController,
  });

  final String bookId;
  final String bookTitle;
  final int page;
  final ScrollController scrollController;

  @override
  State<_ShawahidSheet> createState() => _ShawahidSheetState();
}

class _ShawahidSheetState extends State<_ShawahidSheet> {
  final Set<int> _openSharh = {};

  // التحميل مرة واحدة فقط: إعادة إنشاء الـFuture في build كانت
  // تعيد مؤشر التحميل عند كل ضغطة «إظهار الشرح» فتقفز القائمة
  // ويفقد القارئ مكانه (ملاحظة يوسف على التجريبية).
  late final Future<List<ShawahidEntry>> _entriesFuture;

  /// معامل تكبير خط الشواهد (زرارا +/− مثل تكبير الصفحة).
  double _fontScale = 1.0;

  @override
  void initState() {
    super.initState();
    _entriesFuture = shawahidForPage(widget.bookId, widget.page);
  }

  double _fs(double size) => size * _fontScale;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    return FutureBuilder<List<ShawahidEntry>>(
      future: _entriesFuture,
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
                    '${widget.bookTitle} — صفحة ${widget.page} • ${entries.length} موضعًا ملونًا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  // تكبير/تصغير خط الشواهد مثل زرار تكبير الصفحة.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.zoom_in),
                        tooltip: 'تكبير الخط',
                        color: green,
                        onPressed: _fontScale >= 1.8
                            ? null
                            : () => setState(
                                  () => _fontScale =
                                      (_fontScale + 0.1).clamp(0.8, 1.8),
                                ),
                      ),
                      Text(
                        _fontScale == 1.0
                            ? 'حجم الخط'
                            : 'تكبير ${_fontScale.toStringAsFixed(1)}×',
                        style: TextStyle(
                          fontSize: 13,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.zoom_out),
                        tooltip: 'تصغير الخط',
                        color: green,
                        onPressed: _fontScale <= 0.8
                            ? null
                            : () => setState(
                                  () => _fontScale =
                                      (_fontScale - 0.1).clamp(0.8, 1.8),
                                ),
                      ),
                    ],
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
                      // إبقاء البطاقات المفتوحة حية حتى لا يضيع
                      // موضع التمرير عند تمدد الشرح.
                      cacheExtent: 4000,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: entries.length,
                      itemBuilder: (context, i) => _entryCard(
                        context,
                        entries[i],
                        i,
                        key: ValueKey('shawahid-${widget.page}-$i'),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _entryCard(
    BuildContext context,
    ShawahidEntry entry,
    int index, {
    Key? key,
  }) {
    const gold = Color(0xFFC9A227);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final open = _openSharh.contains(index);
    return Card(
      key: key,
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
                      fontSize: _fs(24),
                      fontWeight: FontWeight.bold,
                      color: entry.color,
                      height: 1.4,
                    ),
                  ),
                ),
                Text(
                  entry.verse,
                  style: TextStyle(
                    fontSize: _fs(13),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Text(
              entry.colorMeaning,
              style: TextStyle(
                fontSize: _fs(13),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (entry.uncertain)
              Text(
                'غير مؤكد — لم يتحقق دليله من الشرح بعد.',
                style: TextStyle(
                  fontSize: _fs(15),
                  color: const Color(0xFFB26A00),
                ),
              )
            else ...[
              if (entry.bab != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    entry.bab!,
                    style: TextStyle(
                      fontSize: _fs(14),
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
                    style: TextStyle(
                      fontSize: _fs(17),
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
                // يتمدد الشرح في مكانه بسلاسة دون قفز بالقائمة.
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  alignment: AlignmentDirectional.topStart,
                  child: open
                      ? SelectableText(
                          entry.sharh,
                          style: TextStyle(fontSize: _fs(16), height: 1.8),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
