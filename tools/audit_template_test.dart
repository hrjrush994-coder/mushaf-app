// تدقيق قالب العرض المعتمَد: يركّب صفحات حقيقية (JPEG
// مصيَّرة من PDF بعرض التصيير المعتمَد) لكل المصاحف
// الواحد والعشرين، مفتوحة الكلمات المفتاحية ومغلقة،
// ويكتب الصور وبيانًا هندسيًا للتحقق الخارجي وبناء
// أوراق التماس. لا يعمل ضمن `flutter test` الافتراضي
// (مجلد tools)؛ يُشغَّل صراحةً:
//
//   AUDIT_IN=/tmp/mushaf-audit/in AUDIT_OUT=/tmp/mushaf-audit/out \
//     flutter test tools/audit_template_test.dart
//
// متغيرات اختيارية: AUDIT_BOOKS وAUDIT_PAGES وAUDIT_STATES
// قوائم مفصولة بفواصل لتضييق التدقيق (قياس الأداء مثلًا).

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/enlarged_page.dart';
import 'package:mushaf/data/enlarged_text.dart';

const List<String> _allBooks = <String>[
  'qaloon',
  'warsh',
  'albuzi',
  'qunbol',
  'dori-abi-amr',
  'alsosi',
  'hesham',
  'thakwaan',
  'shuaba',
  'hafs',
  'khalaf',
  'khallad',
  'alhareth',
  'dori-kisai',
  'wardan',
  'jammaz',
  'ruwis',
  'rawh',
  'edris',
  'eshaq',
  'warsh-asbahani',
];

List<String> _envList(String name, List<String> fallback) {
  final value = Platform.environment[name];
  if (value == null || value.isEmpty) return fallback;
  return value.split(',').map((e) => e.trim()).toList();
}

/// هل تُتوقَّع كلمات مفتاحية في هذه الصفحة عند فتحها؟
/// الخضراء عدا قالون، والزرقاء، والعارية في فاتحتها
/// وحدها عدا حفص بلا كلمات أصلًا.
bool _legendExpected(MushafProfile profile, int page) {
  if (profile.hasLegend) return true;
  if (profile.occasionalLegend) return page == 1;
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تدقيق القالب المعتمَد على صفحات حقيقية', () async {
    final inDir = Platform.environment['AUDIT_IN'] ?? '/tmp/mushaf-audit/in';
    final outDir =
        Directory(Platform.environment['AUDIT_OUT'] ?? '/tmp/mushaf-audit/out');
    await outDir.create(recursive: true);
    final books = _envList('AUDIT_BOOKS', _allBooks);
    final pages = _envList('AUDIT_PAGES', <String>['1', '2', '8', '342', '604'])
        .map(int.parse)
        .toList();
    final states = _envList('AUDIT_STATES', <String>['key', 'nokey']);

    final manifest = <Map<String, Object?>>[];
    var totalMs = 0;
    var maxMs = 0;
    var totalBytes = 0;

    for (final book in books) {
      final profile = mushafProfiles[book]!;
      for (final page in pages) {
        final file = File('$inDir/$book-$page.jpg');
        if (!await file.exists()) continue; // قياس أداء جزئي
        final jpeg = await file.readAsBytes();
        final inImage = await decodeUiImage(jpeg);
        // هندسة الصفحة من الكشف نفسه، لبيان التحقق.
        final smallCodec =
            await ui.instantiateImageCodec(jpeg, targetWidth: 720);
        final small = (await smallCodec.getNextFrame()).image;
        final smallData =
            await small.toByteData(format: ui.ImageByteFormat.rawRgba);
        final smallBytes = smallData!.buffer.asUint8List();

        for (final state in states) {
          final shown = state == 'key';
          final options = PageRenderOptions(keywordsShown: shown);
          Map<String, Object?> layoutJson;
          bool showLegend;
          if (book == 'warsh') {
            final legend =
                detectLegendBounds(smallBytes, small.width, small.height);
            final trim = inkRowBounds(
                smallBytes,
                small.width,
                small.height,
                WarshPageGeometry.stripX0,
                WarshPageGeometry.stripX1,
                WarshPageGeometry.stripTop,
                legend.top - 0.004);
            final legendPresent = shown &&
                _legendExpected(profile, page);
            final layout = computeEnlargedLayout(
              pageWidth: inImage.width,
              pageHeight: inImage.height,
              legend: legend,
              keywordsShown: shown,
              verseTop: trim?.$1,
              verseBottom: trim?.$2,
              legendPresent: legendPresent,
            );
            showLegend = layout.showLegend;
            layoutJson = <String, Object?>{
              'versesDst': _rect(layout.versesDst),
              'headerDst': _rect(layout.headerDst),
              'legendDst': _rect(layout.legendDst),
              'legendLines': _rect(layout.legendBoxDst),
              'versesSrc': _rect(layout.versesSrc),
              'legendSrc': _rect(layout.legendSrc),
            };
          } else {
            final geo = detectPageGeometry(
                smallBytes, small.width, small.height, profile,
                page: page);
            expect(geo, isNotNull, reason: 'لا هندسة لـ $book-$page');
            final layout = computeGeneralLayout(
              pageWidth: inImage.width,
              pageHeight: inImage.height,
              profile: profile,
              geo: geo!,
              keywordsShown: shown,
            );
            showLegend = layout.showLegend;
            layoutJson = <String, Object?>{
              'versesDst': _rect(layout.versesDst),
              'headerDst': _rect(layout.headerDst),
              'legendDst': _rect(layout.legendDst),
              'legendLines': _rect(layout.legendBoxDst),
              'versesSrc': _rect(layout.versesSrc),
              'legendSrc': _rect(layout.legendSrc),
              'detected': <String, Object?>{
                'verseTop': geo.verseTop,
                'verseBottom': geo.verseBottom,
                'legendTop': geo.legendTop,
                'legendBottom': geo.legendBottom,
                'legendPresent': geo.legendPresent,
              },
            };
          }

          final stopwatch = Stopwatch()..start();
          final out = await enlargeMushafPage(
            book,
            jpeg,
            greenRing: null,
            starRing: null,
            options: options,
            page: page,
          );
          stopwatch.stop();
          expect(out, isNotNull, reason: 'فشل $book-$page-$state');
          final outImage = await decodeUiImage(out!);
          final canvas = canonicalCanvasSize(inImage.width);
          expect(outImage.width, canvas.width, reason: '$book-$page-$state');
          expect(outImage.height, canvas.height,
              reason: '$book-$page-$state');
          // الكلمات حيث تُتوقَّع فقط، ولا تظهر مغلقة أبدًا.
          expect(showLegend, shown && _legendExpected(profile, page),
              reason: '$book-$page-$state legend');
          await File('${outDir.path}/$book-$page-$state.png')
              .writeAsBytes(out);
          totalMs += stopwatch.elapsedMilliseconds;
          if (stopwatch.elapsedMilliseconds > maxMs) {
            maxMs = stopwatch.elapsedMilliseconds;
          }
          totalBytes += out.length;
          manifest.add(<String, Object?>{
            'book': book,
            'page': page,
            'state': state,
            'family': profile.frame.name,
            'inW': inImage.width,
            'inH': inImage.height,
            'outW': outImage.width,
            'outH': outImage.height,
            'ms': stopwatch.elapsedMilliseconds,
            'bytes': out.length,
            'showLegend': showLegend,
            ...layoutJson,
          });
          outImage.dispose();
        }
        small.dispose();
        inImage.dispose();
      }
    }

    await File('${outDir.path}/manifest.json')
        .writeAsString(jsonEncode(manifest));
    final n = manifest.length;
    // ignore: avoid_print
    print('audit: n=$n meanMs=${(totalMs / n).toStringAsFixed(0)} '
        'maxMs=$maxMs meanBytes=${(totalBytes / n).round()}');
  }, timeout: const Timeout(Duration(minutes: 30)));
}

List<double>? _rect(ui.Rect? r) =>
    r == null ? null : <double>[r.left, r.top, r.right, r.bottom];
