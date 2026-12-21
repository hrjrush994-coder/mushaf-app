// تدقيق حرفي لكل صفحات المصاحف الواحد والعشرين (604×21):
// لكل صفحة يُفكّ تصييرها بعرض التطبيق (2480 JPEG) إلى
// النسخة المصغّرة 720 كما يفعل التطبيق، ويُشغَّل كشف
// الهندسة الفعلي، وتُفحص ثوابت لا تقبل الكسر:
//  1) حدّا صندوق الكلمات قرب موضعهما المقيس (±0.02).
//  2) شريط الآيات يغطي كل حبر الآيات فوق الصندوق/التذييل
//     (أول وآخر صف حبر داخل القصّ) — لا آية مقصوصة أبدًا.
//  3) قصّ الكلمات لا يبدأ فوق منطقة الصندوق الحقيقية
//     فلا يدخله سطر آيات.
//  4) وجهة الآيات داخل اللوحة وبنسبة مصدرها نفسها
//     (عامل تناسبي واحد، بلا تمديد ولا قصّ عند الحواف).
// يُشغَّل صراحةً:
//   AUDIT_DIR=.tmp/audit-pages AUDIT_OUT=.tmp/audit-report.json \
//     flutter test tools/audit_all_pages_test.dart
// AUDIT_BOOKS لقائمة مصاحف مفصولة بفواصل (اختياري).
// AUDIT_REPORT_ONLY=1 للتدقيق قبل الإصلاح (لا يُفشل الاختبار).

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/enlarged_page.dart';

const List<String> _allBooks = <String>[
  'qaloon', 'warsh', 'albuzi', 'qunbol', 'dori-abi-amr', 'alsosi',
  'hesham', 'thakwaan', 'shuaba', 'hafs', 'khalaf', 'khallad',
  'alhareth', 'dori-kisai', 'wardan', 'jammaz', 'ruwis', 'rawh',
  'edris', 'eshaq', 'warsh-asbahani',
];

bool _isInk(int r, int g, int b) {
  final mn = [r, g, b].reduce((a, c) => a < c ? a : c);
  if (mn < 200) return true;
  final mx = [r, g, b].reduce((a, c) => a > c ? a : c);
  return mx - mn > 60;
}

/// أول وآخر صف حبر (كسور ارتفاع) داخل منطقة، بعتبة 3 بكسلات.
(double, double)? _inkRows(
    List<int> rgba, int w, int h, double x0f, double x1f,
    double y0f, double y1f) {
  final x0 = (x0f * w).round().clamp(0, w - 1);
  final x1 = (x1f * w).round().clamp(0, w);
  final y0 = (y0f * h).round().clamp(0, h - 1);
  final y1 = (y1f * h).round().clamp(0, h);
  int? first;
  int? last;
  for (var y = y0; y < y1; y++) {
    var count = 0;
    var base = (y * w + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInk(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
      base += 4;
    }
    if (count >= 3) {
      first ??= y;
      last = y;
    }
  }
  if (first == null || last == null) return null;
  return (first / h, last / h);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تدقيق كل الصفحات حرفيًا', () async {
    final dir = Platform.environment['AUDIT_DIR'] ?? '.tmp/audit-pages';
    final outPath =
        Platform.environment['AUDIT_OUT'] ?? '.tmp/audit-report.json';
    final booksEnv = Platform.environment['AUDIT_BOOKS'];
    final books = (booksEnv == null || booksEnv.isEmpty)
        ? _allBooks
        : booksEnv.split(',').map((e) => e.trim()).toList();
    final reportOnly = Platform.environment['AUDIT_REPORT_ONLY'] == '1';

    final failures = <Map<String, Object?>>[];
    final stats = <String, Map<String, Object?>>{};
    var checked = 0;

    void fail(String book, int page, String kind, String detail) {
      failures.add(<String, Object?>{
        'book': book,
        'page': page,
        'kind': kind,
        'detail': detail,
      });
    }

    for (final book in books) {
      final profile = mushafProfiles[book]!;
      var bookChecked = 0;
      var legendTopMin = 1.0, legendTopMax = 0.0;
      var verseBottomMax = 0.0;
      for (var page = 1; page <= 604; page++) {
        final name = page.toString().padLeft(3, '0');
        final file = File('$dir/$book/p-$name.jpg');
        if (!await file.exists()) {
          fail(book, page, 'missing-render', file.path);
          continue;
        }
        final jpeg = await file.readAsBytes();
        final codec =
            await ui.instantiateImageCodec(jpeg, targetWidth: 720);
        final small = (await codec.getNextFrame()).image;
        final data =
            await small.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) {
          fail(book, page, 'decode', 'no rgba');
          small.dispose();
          continue;
        }
        final rgba = data.buffer.asUint8List();
        final w = small.width, h = small.height;
        // أبعاد الصفحة المصيَّرة في التطبيق: 2480×3508 تقريبًا.
        const pageW = 2480;
        final pageH = (2480 * h / w).round();
        checked++;
        bookChecked++;

        // منطقة حبر الآيات الحقيقية (فوق الصندوق/التذييل).
        final double inkZoneTop;
        final double inkZoneBottom;
        final double inkX0, inkX1;
        if (book == 'warsh') {
          inkZoneTop = WarshPageGeometry.stripTop;
          inkZoneBottom = 0.833 - 0.004;
          inkX0 = WarshPageGeometry.stripX0;
          inkX1 = WarshPageGeometry.stripX1;
        } else if (profile.frame == MushafFrameKind.none) {
          inkZoneTop = 0.02;
          inkZoneBottom = page == 1 && profile.occasionalLegend
              ? profile.legendTop - 0.01
              : 0.96;
          inkX0 = profile.verseX0 - 0.02;
          inkX1 = profile.verseX1 + 0.02;
        } else {
          // أسفل الترويسة المكتشفة فعليًا (تطفو في بعض
          // الصفحات: شعبة 315 وخلف 161) والشعار، حتى لا
          // يُحسب حبرهما آيات مقصوصة. وأعلى منطقة الآيات
          // فوق حدّ الصندوق الفعلي بهامش: حدّه قد يعلو
          // موضعه المقيس بنحو 0.012 (وردان/جماز) فلا
          // يُحسب حدُّه آخرَ حبر آيات.
          final detectedHeader =
              detectHeaderBounds(rgba, w, h, profile);
          final headerBottom = detectedHeader?.y1 ?? profile.headerY1;
          final logoBottom = profile.hasLogo ? profile.logoY1 : 0.0;
          inkZoneTop =
              (headerBottom > logoBottom ? headerBottom : logoBottom) +
                  0.003;
          inkZoneBottom = profile.hasLegend
              ? profile.legendTop - 0.014
              : profile.footerTop;
          inkX0 = profile.verseX0 - 0.02;
          inkX1 = profile.verseX1 + 0.02;
        }
        final ink = _inkRows(rgba, w, h, inkX0, inkX1,
            inkZoneTop, inkZoneBottom);
        if (ink == null) {
          fail(book, page, 'no-ink', 'zone $inkZoneTop-$inkZoneBottom');
          small.dispose();
          continue;
        }

        // هندسة الكشف الفعلية + التخطيط بالحالتين.
        final layouts = <({ui.Rect src, ui.Rect dst, ui.Rect? legendSrc,
            bool showLegend, int cw, int ch})>[];
        if (book == 'warsh') {
          final legend = detectLegendBounds(rgba, w, h);
          if (legend.top < legendTopMin) legendTopMin = legend.top;
          if (legend.top > legendTopMax) legendTopMax = legend.top;
          if ((legend.top - 0.833).abs() > 0.02 ||
              (legend.bottom - 0.919).abs() > 0.02) {
            fail(book, page, 'legend-bounds',
                'top=${legend.top.toStringAsFixed(3)} '
                'bottom=${legend.bottom.toStringAsFixed(3)}');
          }
          final trim = inkRowBounds(rgba, w, h,
              WarshPageGeometry.stripX0, WarshPageGeometry.stripX1,
              WarshPageGeometry.stripTop, legend.top - 0.004);
          for (final shown in [true, false]) {
            final layout = computeEnlargedLayout(
              pageWidth: pageW,
              pageHeight: pageH,
              legend: legend,
              keywordsShown: shown,
              verseTop: trim?.$1,
              verseBottom: trim?.$2,
              legendPresent: true,
            );
            layouts.add((
              src: layout.versesSrc,
              dst: layout.versesDst,
              legendSrc: layout.legendSrc,
              showLegend: layout.showLegend,
              cw: layout.contentWidth,
              ch: layout.contentHeight,
            ));
          }
        } else {
          final geo =
              detectPageGeometry(rgba, w, h, profile, page: page);
          if (geo == null) {
            fail(book, page, 'no-geometry', '');
            small.dispose();
            continue;
          }
          if (profile.hasLegend) {
            final lt = geo.legendTop ?? -1;
            if (lt < legendTopMin) legendTopMin = lt;
            if (lt > legendTopMax) legendTopMax = lt;
            if ((lt - profile.legendTop).abs() > 0.02 ||
                ((geo.legendBottom ?? -1) - profile.legendBottom)
                        .abs() >
                    0.02) {
              fail(book, page, 'legend-bounds',
                  'top=$lt bottom=${geo.legendBottom} '
                  'expected ${profile.legendTop}/${profile.legendBottom}');
            }
          }
          for (final shown in [true, false]) {
            final layout = computeGeneralLayout(
              pageWidth: pageW,
              pageHeight: pageH,
              profile: profile,
              geo: geo,
              keywordsShown: shown,
            );
            layouts.add((
              src: layout.versesSrc,
              dst: layout.versesDst,
              legendSrc: layout.legendSrc,
              showLegend: layout.showLegend,
              cw: layout.contentWidth,
              ch: layout.contentHeight,
            ));
          }
        }

        for (final l in layouts) {
          final srcTopF = l.src.top / pageH;
          final srcBottomF = l.src.bottom / pageH;
          if (srcBottomF > verseBottomMax) verseBottomMax = srcBottomF;
          // 2) تغطية الحبر كاملًا (هامش صفّين للمصغّرة).
          if (srcTopF > ink.$1 + 0.002) {
            fail(book, page, 'verse-top-cut',
                'srcTop=${srcTopF.toStringAsFixed(3)} '
                'firstInk=${ink.$1.toStringAsFixed(3)}');
          }
          if (srcBottomF < ink.$2 - 0.002) {
            fail(book, page, 'verse-bottom-cut',
                'srcBottom=${srcBottomF.toStringAsFixed(3)} '
                'lastInk=${ink.$2.toStringAsFixed(3)}');
          }
          // 3) قصّ الكلمات لا يبتلع آيات.
          if (l.showLegend && l.legendSrc != null) {
            final legendTopF = l.legendSrc!.top / pageH;
            final zoneFloor = profile.hasLegend || book == 'warsh'
                ? (book == 'warsh' ? 0.833 : profile.legendTop) - 0.02
                : profile.legendTop - 0.02;
            if (legendTopF < zoneFloor) {
              fail(book, page, 'legend-swallows-verses',
                  'legendSrcTop=${legendTopF.toStringAsFixed(3)}');
            }
          }
          // 4) الوجهة داخل اللوحة وبنسبة المصدر.
          if (l.dst.left < -0.5 ||
              l.dst.top < -0.5 ||
              l.dst.right > l.cw + 0.5 ||
              l.dst.bottom > l.ch + 0.5) {
            fail(book, page, 'dst-overflow', '${l.dst} in ${l.cw}x${l.ch}');
          }
          final srcAspect = l.src.width / l.src.height;
          final dstAspect = l.dst.width / l.dst.height;
          if ((srcAspect - dstAspect).abs() / srcAspect > 0.01) {
            fail(book, page, 'aspect-stretch',
                'src=$srcAspect dst=$dstAspect');
          }
        }
        small.dispose();
      }
      stats[book] = <String, Object?>{
        'checked': bookChecked,
        'legendTopMin': legendTopMin == 1.0 ? null : legendTopMin,
        'legendTopMax': legendTopMax == 0.0 ? null : legendTopMax,
        'verseSrcBottomMax': verseBottomMax,
        'failures': failures.where((f) => f['book'] == book).length,
      };
      // ignore: avoid_print
      print('audit $book checked=$bookChecked '
          'failures=${stats[book]!['failures']} '
          'legendTop=[${stats[book]!['legendTopMin']},'
          '${stats[book]!['legendTopMax']}]');
    }

    await File(outPath).writeAsString(jsonEncode(<String, Object?>{
      'checked': checked,
      'failureCount': failures.length,
      'stats': stats,
      'failures': failures,
    }));
    // ignore: avoid_print
    print('AUDIT checked=$checked failures=${failures.length} -> $outPath');
    if (!reportOnly) {
      expect(failures, isEmpty,
          reason: '${failures.length} فشلًا، أولها: '
              '${failures.take(10).toList()}');
    }
  }, timeout: const Timeout(Duration(minutes: 60)));
}
