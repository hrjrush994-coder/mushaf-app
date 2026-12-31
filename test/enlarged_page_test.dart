// اختبارات تكبير نص المصاحف الواحد والعشرين — النسخة النهائية.
//
// يغطي:
//  - بوابة التفعيل (المصاحف الـ21 كلها، كل الصفحات؛ المتون لا).
//  - جدول الهندسات: 21 ملفًا، ثلاث عائلات، وشرائط تحتوي
//    المواضع المقيسة لكل مصحف.
//  - قالب العرض المعتمَد 3633×6058: لوحة بيضاء بنسبة
//    القالب لكل المصاحف والصفحات، إطار أسود منحني بداخل
//    0.005 من عرضها، ترويسة يمينًا، آيات شريطًا كاملًا
//    بعامل تناسبي واحد (0.896/0.136 مع الكلمات
//    المفتاحية، 0.939/0.168 بدونها)، وكلمات مفتاحية
//    بين خطّين متوازيين بلا حدّ مصدرها أو مخفية أصلًا.
//  - تدقيق هندسي برمجي: 21 مصحفًا × أنواع صفحات
//    (كاملة/قصيرة/نازلة) × الحالتين، وخيارات بيضاء فقط
//    مع ترحيل المفتاح القديم وذاكرة صفحات v7.
//  - الكشف العام: صندوق رمادي/أسود/أحمر/فيروزي متقطع،
//    وصندوق فاتحة العارية المنفصل، وصندوق مكسور الحدّ،
//    وترويسة تتوقف عند الفجوة، وقصّ فراغ الآيات.
//  - العرض النهائي بالبكسل: إطار أسود منحني، لا أخضر،
//    وخطّا الكلمات المفتاحية المتوازيان بلا جوانب رأسية.
//  - خط الأنابيب كاملًا على عيّنة من كل مصحف (صفحات
//    2/100/342/500/604) — يكتب المخرجات في
//    `test/testdata/out-all/` مع `manifest.json` فيه
//    المستطيلات والتوقيتات للتحقق الخارجي (Dice).
//  - خط الأنابيب المعتمَد على صفحات الجزء 18 العشرين كلها
//    (ورش، كما كان).
//  - قياس الأداء والحدة على صفحة ورش بدقة 2480.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/enlarged_page.dart';
import 'package:mushaf/data/enlarged_text.dart';
import 'package:mushaf/data/page_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// المذاهب الجديدة الأربعة: لا عيّنات صور لها في testdata
/// (خط الأنابيب بالصور على الـ21 الأصلية)، لكن بوابة
/// التفعيل والهندسة تشملها.
const List<String> _newBooks = <String>[
  'khalaf-hasan',
  'khallad-hasan',
  'kisai2',
  'dori-kisai2',
];

const List<int> _samplePages = <int>[2, 100, 342, 500, 604];

/// صورة صناعية بيضاء فيها مستطيلات حبر/حدّ كما يُطلب.
Future<Uint8List> _syntheticImage(
  int w,
  int h,
  List<(ui.Rect, ui.Color)> rects,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  for (final (rect, color) in rects) {
    canvas.drawRect(rect, ui.Paint()..color = color);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// صورة صناعية PNG (لخط الأنابيب كاملًا).
Future<Uint8List> _syntheticPng(
  int w,
  int h,
  List<(ui.Rect, ui.Color)> rects,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  for (final (rect, color) in rects) {
    canvas.drawRect(rect, ui.Paint()..color = color);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// متوسط التدرّج الأفقي المطلق للسطوع داخل مستطيل من
/// بكسلات RGBA — مقياس حدة: النسخ 1:1 يبقيه كما هو،
/// وأي إعادة تحجيم/ترشيح يضبّب الحروف فيهبط به بوضوح.
double _meanAbsGx(Uint8List rgba, int width, ui.Rect rect) {
  final x0 = rect.left.round();
  final x1 = rect.right.round();
  final y0 = rect.top.round();
  final y1 = rect.bottom.round();
  var sum = 0.0;
  var n = 0;
  for (var y = y0; y < y1; y++) {
    var i = (y * width + x0) * 4;
    var prev = (rgba[i] + rgba[i + 1] + rgba[i + 2]) / 3;
    for (var x = x0 + 1; x < x1; x++) {
      i += 4;
      final lum = (rgba[i] + rgba[i + 1] + rgba[i + 2]) / 3;
      sum += (lum - prev).abs();
      prev = lum;
      n++;
    }
  }
  return n == 0 ? 0 : sum / n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('بوابة التفعيل', () {
    test('المصاحف الـ25 كلها، كل الصفحات', () {
      for (final book in <String>[..._allBooks, ..._newBooks]) {
        for (final page in <int>[1, 2, 100, 342, 500, 604]) {
          expect(isEnlargedPage(book, page), isTrue, reason: book);
        }
      }
      expect(enlargedMushafIds.length, 25);
    });

    test('المتون ليست مصاحف', () {
      expect(isEnlargedPage('shatibiyyah', 10), isFalse);
      expect(isEnlargedPage('jazariyyah', 10), isFalse);
      expect(isEnlargedPage('tuhfa', 10), isFalse);
      expect(isEnlargedPage('unknown', 10), isFalse);
    });

    test('الخيار يُحفظ ويُقرأ، والافتراضي مفعّل', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await EnlargedTextStore.get(), isTrue);
      await EnlargedTextStore.set(false);
      expect(await EnlargedTextStore.get(), isFalse);
      await EnlargedTextStore.set(true);
      expect(await EnlargedTextStore.get(), isTrue);
    });
  });

  group('جدول الهندسات', () {
    test('25 ملفًا في ثلاث عائلات', () {
      expect(mushafProfiles.length, 25);
      const green = <String>{
        'qaloon', 'warsh', 'qunbol', 'hesham',
        'shuaba', 'khalaf', 'khallad', 'alhareth',
        'khalaf-hasan', 'khallad-hasan', 'kisai2',
      };
      const bare = <String>{
        'albuzi', 'dori-abi-amr', 'alsosi',
        'thakwaan', 'hafs', 'dori-kisai', 'dori-kisai2',
      };
      const blueStar = <String>{
        'wardan', 'jammaz', 'ruwis', 'rawh',
        'edris', 'eshaq', 'warsh-asbahani',
      };
      for (final id in green) {
        expect(mushafProfiles[id]!.frame, MushafFrameKind.green,
            reason: id);
      }
      for (final id in bare) {
        expect(mushafProfiles[id]!.frame, MushafFrameKind.none,
            reason: id);
      }
      for (final id in blueStar) {
        expect(mushafProfiles[id]!.frame, MushafFrameKind.blueStar,
            reason: id);
      }
      expect(green.length + bare.length + blueStar.length, 25);
      // هندسة المذاهب الجديدة نسخة من هندسة أصلها حرفيًا.
      for (final (copy, base) in <(String, String)>[
        ('khalaf-hasan', 'khalaf'),
        ('khallad-hasan', 'khallad'),
        ('kisai2', 'alhareth'),
        ('dori-kisai2', 'dori-kisai'),
      ]) {
        final c = mushafProfiles[copy]!;
        final b = mushafProfiles[base]!;
        expect(c.bookId, copy);
        expect(
          <Object?>[
            c.frame, c.headerX0, c.headerX1, c.headerY0, c.headerY1,
            c.verseX0, c.verseX1, c.hasLegend, c.legendX0, c.legendX1,
            c.legendBoxX0, c.legendBoxX1, c.legendTop, c.legendBottom,
            c.creditBottom, c.hasLogo, c.holeX0, c.holeX1,
            c.occasionalLegend, c.footerTop,
          ],
          <Object?>[
            b.frame, b.headerX0, b.headerX1, b.headerY0, b.headerY1,
            b.verseX0, b.verseX1, b.hasLegend, b.legendX0, b.legendX1,
            b.legendBoxX0, b.legendBoxX1, b.legendTop, b.legendBottom,
            b.creditBottom, b.hasLogo, b.holeX0, b.holeX1,
            b.occasionalLegend, b.footerTop,
          ],
          reason: '$copy vs $base',
        );
      }
    });

    test('شرائط الترويسة تحتوي الترويسات المقيسة', () {
      // (x0, y0, x1, y1) المقيسة من tools/measure.
      const measured = <String, List<double>>{
        'qaloon': <double>[0.635, 0.0775, 0.8888, 0.0912],
        'qunbol': <double>[0.6202, 0.0855, 0.9048, 0.106],
        'hesham': <double>[0.6081, 0.0872, 0.9113, 0.106],
        'shuaba': <double>[0.635, 0.085, 0.889, 0.100],
        'khalaf': <double>[0.615, 0.088, 0.873, 0.104],
        'khallad': <double>[0.611, 0.088, 0.882, 0.105],
        'alhareth': <double>[0.570, 0.083, 0.894, 0.105],
        'wardan': <double>[0.6225, 0.0824, 0.7921, 0.112],
        'ruwis': <double>[0.6563, 0.0988, 0.8097, 0.1283],
        'warsh-asbahani': <double>[0.6035, 0.0755, 0.9075, 0.1055],
      };
      for (final entry in measured.entries) {
        final p = mushafProfiles[entry.key]!;
        final m = entry.value;
        expect(p.headerX0, lessThanOrEqualTo(m[0]),
            reason: entry.key);
        expect(p.headerX1, greaterThanOrEqualTo(m[2]),
            reason: entry.key);
        expect(p.headerY0, lessThanOrEqualTo(m[1]),
            reason: entry.key);
        // y1 القالبي قد يكون أعلى من المقيس في صفحات أخرى
        // (الترويسة تطفو) — الكشف يوسّعها عند الحاجة.
        expect(p.headerY1, greaterThanOrEqualTo(m[1]),
            reason: entry.key);
      }
    });

    test('شرائط الصندوق تحتوي الصناديق المقيسة', () {
      const measured = <String, List<double>>{
        'qunbol': <double>[0.129, 0.8746, 0.8718, 0.9197],
        'hesham': <double>[0.096, 0.8769, 0.9024, 0.9134],
        'shuaba': <double>[0.110, 0.853, 0.882, 0.9009],
        'khalaf': <double>[0.085, 0.8547, 0.913, 0.9014],
        'khallad': <double>[0.087, 0.8615, 0.916, 0.9083],
        'alhareth': <double>[0.101, 0.8513, 0.901, 0.9071],
        'wardan': <double>[0.153, 0.8729, 0.842, 0.9242],
        'ruwis': <double>[0.145, 0.8644, 0.860, 0.9179],
        'rawh': <double>[0.176, 0.8741, 0.825, 0.9162],
        'edris': <double>[0.147, 0.8712, 0.861, 0.9179],
        'warsh-asbahani': <double>[0.139, 0.8695, 0.852, 0.9202],
      };
      for (final entry in measured.entries) {
        final p = mushafProfiles[entry.key]!;
        final m = entry.value;
        expect(p.legendX0, lessThanOrEqualTo(m[0]),
            reason: entry.key);
        expect(p.legendX1, greaterThanOrEqualTo(m[2]),
            reason: entry.key);
        expect((p.legendTop - m[1]).abs(), lessThan(0.01),
            reason: entry.key);
        expect((p.legendBottom - m[3]).abs(), lessThan(0.01),
            reason: entry.key);
      }
    });

    test('شرائط الآيات تحتوي النص المقيس', () {
      // نص الآيات x ‏0.149–0.849‏ (ورش وعائلته)، و0.137–0.858
      // لشعبة، و0.20–0.796 للعائلة الزرقاء، و0.160–0.836
      // لدوري الكسائي.
      for (final id in <String>[
        'qaloon', 'qunbol', 'hesham', 'khalaf', 'khallad', 'alhareth',
        'albuzi', 'hafs', 'thakwaan',
      ]) {
        final p = mushafProfiles[id]!;
        expect(p.verseX0, lessThanOrEqualTo(0.149), reason: id);
        expect(p.verseX1, greaterThanOrEqualTo(0.849), reason: id);
      }
      final shuaba = mushafProfiles['shuaba']!;
      expect(shuaba.verseX0, lessThanOrEqualTo(0.137));
      expect(shuaba.verseX1, greaterThanOrEqualTo(0.858));
      for (final id in <String>[
        'wardan', 'jammaz', 'ruwis', 'rawh', 'edris', 'eshaq',
        'warsh-asbahani',
      ]) {
        final p = mushafProfiles[id]!;
        expect(p.verseX0, lessThanOrEqualTo(0.20), reason: id);
        expect(p.verseX1, greaterThanOrEqualTo(0.796), reason: id);
      }
      final kisai = mushafProfiles['dori-kisai']!;
      expect(kisai.verseX0, lessThanOrEqualTo(0.160));
      expect(kisai.verseX1, greaterThanOrEqualTo(0.836));
    });

    test('ملف ورش يطابق هندسة ورش المعتمَدة', () {
      final p = mushafProfiles['warsh']!;
      expect(p.headerX0, WarshPageGeometry.headerX0);
      expect(p.headerX1, WarshPageGeometry.headerX1);
      expect(p.headerY0, WarshPageGeometry.headerY0);
      expect(p.headerY1, WarshPageGeometry.headerY1);
      expect(p.verseX0, WarshPageGeometry.stripX0);
      expect(p.verseX1, WarshPageGeometry.stripX1);
      expect(p.legendX0, WarshPageGeometry.legendX0);
      expect(p.legendX1, WarshPageGeometry.legendX1);
      expect(p.legendTop, WarshPageGeometry.boxY0);
      expect(p.legendBottom, WarshPageGeometry.boxY1);
      expect(p.redrawLegendBox, isTrue);
      expect(p.detectHeader, isFalse);
    });

    test('قالون بلا صندوق، والعائلة العارية بلا ترويسة', () {
      expect(mushafProfiles['qaloon']!.hasLegend, isFalse);
      expect(mushafProfiles['qaloon']!.footerTop, 0.918);
      for (final id in <String>[
        'albuzi', 'dori-abi-amr', 'alsosi', 'thakwaan', 'hafs',
        'dori-kisai',
      ]) {
        expect(mushafProfiles[id]!.hasLegend, isFalse, reason: id);
        // صندوق الفاتحة العارض يُكتشف في الصفحة نفسها،
        // عدا حفص بلا كلمات مفتاحية أصلًا كقالون.
        expect(mushafProfiles[id]!.occasionalLegend, id != 'hafs',
            reason: id);
      }
      for (final id in <String>[
        'wardan', 'jammaz', 'ruwis', 'rawh', 'edris', 'eshaq',
        'warsh-asbahani',
      ]) {
        expect(mushafProfiles[id]!.hasLogo, isTrue, reason: id);
      }
    });
  });

  group('قالب العرض المعتمَد (ورش)', () {
    test('لوحة 3633/6058، آيات 0.896/0.136، خطّان متوازيان', () {
      const pageW = 1440;
      const pageH = 2036;
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      // حدود حبر مقصوصة الفراغ كما في خط الأنابيب.
      final layout = computeEnlargedLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        legend: legend,
        verseTop: 0.135,
        verseBottom: 0.820,
      );

      // اللوحة بنسبة القالب المعتمَد تمامًا.
      expect(layout.contentWidth, 1166);
      expect(layout.contentHeight, 1944);
      expect(layout.contentWidth / layout.contentHeight,
          closeTo(3633 / 6058, 0.001));
      expect(WarshPageGeometry.enlargedRenderWidth, 2480);

      // الآيات: عرض 0.896W وهامش 0.052W وبداية 0.136H،
      // شريط كامل بعامل تناسبي واحد بلا توزيع فجوات.
      expect(layout.versesDst.left,
          closeTo(0.052 * layout.contentWidth, 2));
      expect(layout.versesDst.width,
          closeTo(0.896 * layout.contentWidth, 2));
      expect(layout.versesDst.top,
          closeTo(0.136 * layout.contentHeight, 2));
      expect(layout.versesStripHeight,
          closeTo(layout.versesDst.height, 0.001));
      expect(
          layout.versesDst.height / layout.versesDst.width,
          closeTo(layout.versesSrc.height / layout.versesSrc.width,
              0.001));
      expect(layout.versesDst.bottom,
          lessThanOrEqualTo(
              WarshPageGeometry.versesBottomShownFrac *
                      layout.contentHeight +
                  1));

      // الترويسة يمينًا على 0.957W وبدايتها 0.0566H.
      expect(layout.headerDst.right,
          closeTo(0.957 * layout.contentWidth, 2));
      expect(layout.headerDst.top,
          closeTo(WarshPageGeometry.headerTopFrac *
              layout.contentHeight, 2));
      expect(layout.headerDst.bottom, lessThan(layout.versesDst.top));

      // الكلمات المفتاحية بين خطّين متوازيين 0.030–0.970W،
      // الأسفل ثابت على 5830/6058 من الارتفاع، ومحتواها
      // بعرض الآيات وبداخل الخطَّين، وحدّ مصدرها مستبعد.
      expect(layout.showLegend, isTrue);
      expect(layout.legendDst.left,
          closeTo(0.052 * layout.contentWidth, 2));
      expect(layout.legendDst.width,
          closeTo(0.896 * layout.contentWidth, 2));
      expect(layout.legendBoxDst.left,
          closeTo(0.030 * layout.contentWidth, 2));
      expect(layout.legendBoxDst.right,
          closeTo(0.970 * layout.contentWidth, 2));
      expect(layout.legendBoxDst.bottom,
          closeTo(WarshPageGeometry.legendLineBottomFrac *
              layout.contentHeight, 2));
      expect(layout.legendDst.top,
          greaterThan(layout.legendBoxDst.top));
      expect(layout.legendDst.bottom,
          lessThan(layout.legendBoxDst.bottom));
      expect(layout.legendSrc.left / pageW, closeTo(0.076, 0.001));
      expect(layout.legendSrc.right / pageW, closeTo(0.918, 0.001));
      expect(layout.legendSrc.top / pageH,
          greaterThan(legend.top));
      expect(layout.legendSrc.bottom / pageH,
          lessThan(legend.bottom));
      // لا سطر إسلام ويب.
      expect(layout.creditDst.width, 0);
      expect(layout.creditDst.height, 0);
    });

    test('إخفاء الكلمات المفتاحية: آيات 0.939/0.168 بلا خطّين',
        () {
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      final shown = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
        verseTop: 0.135,
        verseBottom: 0.820,
      );
      final hidden = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
        keywordsShown: false,
        verseTop: 0.135,
        verseBottom: 0.820,
      );
      // الإطار لا يتغير حجمًا ولا موضعًا بين الحالتين.
      expect(hidden.contentWidth, shown.contentWidth);
      expect(hidden.contentHeight, shown.contentHeight);
      // بلا كلمات وبلا خطَّيها أصلًا.
      expect(hidden.showLegend, isFalse);
      expect(hidden.legendDst.width, 0);
      expect(hidden.legendBoxDst.width, 0);
      // هندسة الإخفاء على القالب: أوسع وأدنى بدايةً.
      expect(hidden.versesDst.width,
          closeTo(0.939 * hidden.contentWidth, 2));
      expect(hidden.versesDst.left,
          closeTo(0.030 * hidden.contentWidth, 3));
      expect(hidden.versesDst.top,
          closeTo(0.168 * hidden.contentHeight, 2));
      expect(hidden.versesStripHeight,
          closeTo(hidden.versesDst.height, 0.001));
      expect(hidden.creditDst.width, 0);
    });

    test('صفحة أطول من القالب تُصغَّر بعامل واحد وتتمركز', () {
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      // شريط غير مقصوص الفراغ: أطول مما يتسع له القالب.
      final layout = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
      );
      expect(layout.versesDst.bottom,
          closeTo(WarshPageGeometry.versesBottomShownFrac *
              layout.contentHeight, 2));
      expect(layout.versesDst.width,
          lessThan(0.896 * layout.contentWidth));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      expect(
          layout.versesDst.height / layout.versesDst.width,
          closeTo(layout.versesSrc.height / layout.versesSrc.width,
              0.001));
    });
  });

  group('التخطيط العام على القالب المعتمَد', () {
    test('مكافئ لورش تمامًا عند الهندسة نفسها', () {
      const pageW = 1440;
      const pageH = 2036;
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      final legacy = computeEnlargedLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        legend: legend,
      );
      final profile = mushafProfiles['warsh']!;
      final geo = DetectedPageGeometry(
        headerX0: profile.headerX0,
        headerX1: profile.headerX1,
        headerY0: profile.headerY0,
        headerY1: profile.headerY1,
        verseX0: profile.verseX0,
        verseX1: profile.verseX1,
        verseTop: profile.headerY1,
        verseBottom: legend.top - 0.002,
        legendTop: legend.top,
        legendBottom: legend.bottom,
        footerBottom: legend.creditBottom,
      );
      final general = computeGeneralLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        profile: profile,
        geo: geo,
      );
      expect(general.contentWidth, legacy.contentWidth);
      expect(general.contentHeight, legacy.contentHeight);
      expect(general.headerDst, legacy.headerDst);
      expect(general.versesDst.top, closeTo(legacy.versesDst.top, 2));
      expect(general.versesDst.bottom, closeTo(legacy.versesDst.bottom, 2));
      // محتوى الكلمات المفتاحية بداخل حدّ مصدرها في
      // المسارين على السواء.
      expect(general.legendDst!.top, closeTo(legacy.legendDst.top, 2));
      expect(general.legendDst!.bottom,
          closeTo(legacy.legendDst.bottom, 2));
      expect(general.logoSrc, isNull);
      expect(general.logoDst, isNull);
      expect(general.footerSrc, isNull);
      expect(general.footerDst, isNull);
      expect(general.showLegend, isTrue);
    });

    test('العائلة الزرقاء: شريط أضيق تقيّده نهاية القالب',
        () {
      const pageW = 1241;
      const pageH = 1755;
      final profile = mushafProfiles['wardan']!;
      final geo = DetectedPageGeometry(
        headerX0: 0.6225, headerX1: 0.7921,
        headerY0: 0.0824, headerY1: 0.112,
        logoX0: profile.logoX0, logoX1: profile.logoX1,
        logoY0: profile.logoY0, logoY1: profile.logoY1,
        verseX0: profile.verseX0, verseX1: profile.verseX1,
        verseTop: 0.124, verseBottom: 0.810,
        legendTop: 0.875, legendBottom: 0.922,
        footerBottom: 0.944,
      );
      final layout = computeGeneralLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        profile: profile,
        geo: geo,
      );
      // اللوحة نفسها كما في ورش عند عرض الإدخال نفسه.
      final canvas = canonicalCanvasSize(pageW);
      expect(layout.contentWidth, canvas.width);
      expect(layout.contentHeight, canvas.height);
      expect(layout.logoSrc, isNull);
      expect(layout.footerDst, isNull);
      // الترويسة يمينًا على 0.957W (كشفها من الصفحة)،
      // وخطّا الكلمات المفتاحية على طرفي القالب وأسفلهما
      // ثابت، ومحتواها بداخل حدّ مصدرها.
      expect(layout.headerDst.right,
          closeTo(0.957 * layout.contentWidth, 2));
      expect(layout.legendDst, isNotNull);
      expect(layout.legendBoxDst!.left,
          closeTo(0.030 * layout.contentWidth, 2));
      expect(layout.legendBoxDst!.right,
          closeTo(0.970 * layout.contentWidth, 2));
      expect(layout.legendBoxDst!.bottom,
          closeTo(WarshPageGeometry.legendLineBottomFrac *
              layout.contentHeight, 2));
      expect(layout.legendSrc!.left / pageW,
          greaterThan(profile.legendX0 + 0.01));
      expect(layout.legendSrc!.right / pageW,
          lessThan(profile.legendX1 - 0.01));
      // شريط الآيات أضيق في المصدر (0.612 من العرض) فتصل
      // نهايته الرأسية إلى أقصى أسفل القالب قبل عرضه
      // المستهدف: أضيق من 0.896W ومتمركز، بعامل واحد.
      expect(layout.versesDst.top,
          closeTo(0.136 * layout.contentHeight, 2));
      expect(layout.versesDst.bottom,
          closeTo(WarshPageGeometry.versesBottomShownFrac *
              layout.contentHeight, 2));
      expect(layout.versesDst.width,
          lessThan(0.896 * layout.contentWidth));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      expect(layout.versesDst.height / layout.versesSrc.height,
          closeTo(layout.versesDst.width / layout.versesSrc.width, 0.001));
      expect(layout.legendDst!.top,
          greaterThanOrEqualTo(layout.versesDst.bottom));
      expect(pageW / layout.contentWidth, greaterThan(1.2));
    });

    test('حفص العاري: بلا ترويسة وبلا كلمات، هندسة الإخفاء',
        () {
      const pageW = 1241;
      const pageH = 1755;
      final profile = mushafProfiles['hafs']!;
      const geo = DetectedPageGeometry(
        headerX0: 0, headerX1: 0, headerY0: 0, headerY1: 0,
        verseX0: 0.138, verseX1: 0.859,
        verseTop: 0.27, verseBottom: 0.73,
        legendPresent: false,
        footerBottom: 0,
      );
      final layout = computeGeneralLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        profile: profile,
        geo: geo,
      );
      final canvas = canonicalCanvasSize(pageW);
      expect(layout.contentWidth, canvas.width);
      expect(layout.contentHeight, canvas.height);
      expect(layout.headerDst.width, 0);
      expect(layout.legendSrc, isNull);
      expect(layout.legendDst, isNull);
      expect(layout.footerDst, isNull);
      // بلا كلمات أصلًا: هندسة الإخفاء على القالب
      // (0.939W وبداية 0.168H) ولو الخيار مفعّلًا.
      expect(layout.showLegend, isFalse);
      expect(layout.versesDst.width,
          closeTo(0.939 * layout.contentWidth, 2));
      expect(layout.versesDst.left,
          closeTo(0.030 * layout.contentWidth, 3));
      expect(layout.versesDst.top,
          closeTo(0.168 * layout.contentHeight, 2));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      expect(pageW / layout.contentWidth, greaterThan(1.2));
    });

    test('تدقيق هندسي: 25 مصحفًا × أنواع صفحات × الحالتين',
        () {
      // أنواع صفحات ممثلة من تدقيق 604×21: صفحة كاملة،
      // قصيرة (فاتحة/أول بقرة)، وآيات نازلة لأسفل الصفحة.
      const pageTypes = <(double, double)>[
        (0.14, 0.81), // كاملة
        (0.33, 0.62), // قصيرة منزاحة لأسفل في المصدر
        (0.16, 0.86), // آيات نازلة (عارية)
        (0.27, 0.72), // بداية منخفضة (آل عمران حفص)
      ];
      const pageW = 2480;
      const pageH = 3508;
      final canvas = canonicalCanvasSize(pageW);
      var audited = 0;
      for (final book in <String>[..._allBooks, ..._newBooks]) {
        final profile = mushafProfiles[book]!;
        for (final (vTop, vBottom) in pageTypes) {
          for (final shown in <bool>[true, false]) {
            final geo = DetectedPageGeometry(
              headerX0: profile.headerX0,
              headerX1: profile.headerX1,
              headerY0: profile.headerY0,
              headerY1: profile.headerY1,
              verseX0: profile.verseX0,
              verseX1: profile.verseX1,
              verseTop: vTop,
              verseBottom: vBottom,
              legendTop: profile.hasLegend || profile.occasionalLegend
                  ? profile.legendTop
                  : null,
              legendBottom:
                  profile.hasLegend || profile.occasionalLegend
                      ? profile.legendBottom
                      : null,
              legendPresent:
                  profile.hasLegend || profile.occasionalLegend,
              footerBottom: profile.creditBottom,
            );
            final layout = computeGeneralLayout(
              pageWidth: pageW,
              pageHeight: pageH,
              profile: profile,
              geo: geo,
              keywordsShown: shown,
            );
            audited++;
            // إطار واحد الحجم والموضع دائمًا.
            expect(layout.contentWidth, canvas.width, reason: book);
            expect(layout.contentHeight, canvas.height, reason: book);
            // الآيات داخل اللوحة، متمركزة، بلا قصّ ولا تمديد.
            expect(layout.versesDst.left, greaterThanOrEqualTo(0),
                reason: book);
            expect(layout.versesDst.right,
                lessThanOrEqualTo(layout.contentWidth.toDouble()),
                reason: book);
            expect(layout.versesDst.top, greaterThan(0), reason: book);
            expect(layout.versesDst.bottom,
                lessThanOrEqualTo(layout.contentHeight.toDouble()),
                reason: book);
            // الشريط كامل بعامل تناسبي واحد: ارتفاعه
            // المعروض هو ارتفاعه المحجَّم نفسه، ونسبته
            // كنسبة المصدر (بلا تقطيع ولا توزيع فجوات).
            expect(layout.versesStripHeight,
                closeTo(layout.versesDst.height, 0.001),
                reason: book);
            expect(
                layout.versesDst.height / layout.versesDst.width,
                closeTo(
                    layout.versesSrc.height / layout.versesSrc.width,
                    0.001),
                reason: book);
            expect(layout.versesDst.left,
                closeTo(
                    layout.contentWidth - layout.versesDst.right, 2),
                reason: book);
            // بداية الآيات على القالب بحسب وجود الكلمات
            // المفتاحية فعلًا في هذه الصفحة والحالة؛ والقصيرة
            // جدًا (الفاتحة) تتمركز رأسيًا في المساحة المتاحة
            // بدل لصقها بالأعلى (2.14.1).
            final hasLegend = shown &&
                (profile.hasLegend || profile.occasionalLegend);
            final templateTop =
                (hasLegend ? 0.136 : 0.168) * layout.contentHeight;
            final templateBottom = (hasLegend
                    ? WarshPageGeometry.versesBottomShownFrac
                    : WarshPageGeometry.versesBottomHiddenFrac) *
                layout.contentHeight;
            final available = templateBottom - templateTop;
            final expectedTop = layout.versesDst.height < available * 0.55
                ? templateTop + (available - layout.versesDst.height) / 2
                : templateTop;
            expect(layout.versesDst.top, closeTo(expectedTop, 2),
                reason: '$book shown=$shown');
            expect(
                layout.versesDst.bottom,
                lessThanOrEqualTo(
                    (hasLegend
                                ? WarshPageGeometry
                                    .versesBottomShownFrac
                                : WarshPageGeometry
                                    .versesBottomHiddenFrac) *
                            layout.contentHeight +
                        1),
                reason: book);
            // الترويسة يمينًا حيث توجد، وغائبة في العارية.
            if (profile.frame == MushafFrameKind.none) {
              expect(layout.headerDst.width, 0, reason: book);
            } else {
              expect(layout.headerDst.right,
                  closeTo(0.957 * layout.contentWidth, 2),
                  reason: book);
            }
            if (!hasLegend) {
              // مغلقة أو غائبة أصلًا (قالون وحفص): لا كلمات
              // ولا خطّين في أي مصحف.
              expect(layout.legendDst, isNull, reason: book);
              expect(layout.legendBoxDst, isNull, reason: book);
              expect(layout.showLegend, isFalse, reason: book);
            } else {
              expect(layout.legendDst, isNotNull, reason: book);
              // خطّان متوازيان على طرفي القالب وأسفلهما
              // ثابت، والمحتوى بداخلهما وتحت الآيات، وحدّ
              // مصدره مستبعد من قصّه.
              expect(layout.legendBoxDst!.left,
                  closeTo(0.030 * layout.contentWidth, 2),
                  reason: book);
              expect(layout.legendBoxDst!.right,
                  closeTo(0.970 * layout.contentWidth, 2),
                  reason: book);
              expect(
                  layout.legendBoxDst!.bottom,
                  closeTo(
                      WarshPageGeometry.legendLineBottomFrac *
                          layout.contentHeight,
                      2),
                  reason: book);
              expect(layout.legendDst!.top,
                  greaterThan(layout.legendBoxDst!.top),
                  reason: book);
              expect(layout.legendDst!.bottom,
                  lessThan(layout.legendBoxDst!.bottom),
                  reason: book);
              expect(layout.legendDst!.top,
                  greaterThanOrEqualTo(layout.versesDst.bottom - 1),
                  reason: book);
              expect(layout.legendSrc!.top / pageH,
                  greaterThan(profile.legendTop),
                  reason: book);
              expect(layout.legendSrc!.bottom / pageH,
                  lessThan(profile.legendBottom),
                  reason: book);
            }
          }
        }
      }
      expect(audited, 25 * pageTypes.length * 2);
    });
  });

  group('أبيض فقط وإخفاء فعلي للكلمات المفتاحية', () {
    test('الخيارات بيضاء دائمًا والمفتاح القديم يُرحَّل', () async {
      expect(const PageRenderOptions().backgroundArgb, 0xFFFFFFFF);
      expect(
          const PageRenderOptions(keywordsShown: false).backgroundArgb,
          0xFFFFFFFF);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'page_bg_yellow': true,
        'keywords_shown': false,
      });
      final options = await PageRenderOptionsStore.load();
      expect(options.keywordsShown, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('page_bg_yellow'), isFalse);
      expect(prefs.getBool('keywords_shown'), isFalse);
    });

    test('ذاكرة الصفحات v8 بلا لون في المفتاح', () {
      expect(PageDiskCache.cacheVersion, 'v8');
      expect(
          PageDiskCache.fileNameFor(
              'warsh', 2, true, const PageRenderOptions()),
          'warsh_2_ek.jpg');
      expect(
          PageDiskCache.fileNameFor('warsh', 2, true,
              const PageRenderOptions(keywordsShown: false)),
          'warsh_2_en.jpg');
      expect(
          PageDiskCache.fileNameFor(
              'warsh', 2, false, const PageRenderOptions()),
          'warsh_2_p.jpg');
      // khalaf/khallad تغيّر ملفاهما (مذهب أبي الفتح) فاسم
      // ذاكرتهما مختلف حتى لا تُقرأ صور الصفحات القديمة.
      expect(
          PageDiskCache.fileNameFor(
              'khalaf', 2, true, const PageRenderOptions()),
          'khalaf-fath_2_ek.jpg');
      expect(
          PageDiskCache.fileNameFor(
              'khallad', 2, false, const PageRenderOptions()),
          'khallad-fath_2_p.jpg');
    });

    test('صندوق مكسور الحدّ: يُقصّ فوق قالبه ويختفي عند الإغلاق',
        () async {
      // هشام: آيات + نص صندوق باهت بلا صفوف حدّ كثيفة
      // (لا قوية ولا ضعيفة) داخل الشريط القالبي.
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(430, 85, 220, 8),
            const ui.Color(0xFF111111)),
      ];
      for (var y = 150; y < 620; y += 45) {
        rects.add((ui.Rect.fromLTWH(110, y.toDouble(), 500, 8),
            const ui.Color(0xFF111111)));
      }
      for (final y in <double>[898, 914]) {
        for (final x in <double>[150, 350, 550]) {
          rects.add((ui.Rect.fromLTWH(x, y, 20, 6),
              const ui.Color(0xFF111111)));
        }
      }
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['hesham']!;
      // الكشف المباشر يفشل فعلًا (هذا هو «المكسور»).
      expect(detectLegendBoundsGeneralized(rgba, w, h, profile),
          isNull);
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      // القالب حدًّا للقصّ، والصندوق موجود بحبره.
      expect(geo!.legendTop, profile.legendTop);
      expect(geo.legendPresent, isTrue);
      expect(geo.verseBottom,
          lessThanOrEqualTo(profile.legendTop - 0.006));
      final hidden = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
        keywordsShown: false,
      );
      expect(hidden.legendDst, isNull);
      expect(hidden.showLegend, isFalse);
      final shown = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
      );
      expect(shown.legendDst, isNotNull);
    });

    test('صفحة بلا صندوق أصلًا: لا صندوق فارغ عند الفتح', () async {
      // شعبة 315 وخلف 161 في المصدر الحقيقي.
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(430, 85, 220, 8),
            const ui.Color(0xFF111111)),
      ];
      for (var y = 150; y < 700; y += 45) {
        rects.add((ui.Rect.fromLTWH(110, y.toDouble(), 500, 8),
            const ui.Color(0xFF111111)));
      }
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['shuaba']!;
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      expect(geo!.legendTop, profile.legendTop);
      expect(geo.legendPresent, isFalse);
      expect(geo.verseBottom,
          lessThanOrEqualTo(profile.legendTop - 0.006));
      final shown = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
      );
      expect(shown.legendDst, isNull);
      expect(shown.showLegend, isFalse);
    });

    test('فاتحة العارية: صندوقها المنفصل يخضع للإخفاء', () async {
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[];
      for (var y = 340; y < 660; y += 45) {
        rects.add((ui.Rect.fromLTWH(180, y.toDouble(), 360, 8),
            const ui.Color(0xFF111111)));
      }
      // صندوق ألوان عريض أسفل الصفحة بفجوة كبيرة.
      rects.add((const ui.Rect.fromLTWH(65, 855, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(65, 895, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(150, 872, 120, 6),
          const ui.Color(0xFF111111)));
      rects.add((const ui.Rect.fromLTWH(450, 872, 120, 6),
          const ui.Color(0xFF111111)));
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['albuzi']!;
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      expect(geo!.legendPresent, isTrue);
      expect(geo.legendTop, closeTo(0.84, 0.01));
      // الآيات مقصوصة فوق الصندوق: لا يدخل شريطها.
      expect(geo.verseBottom, lessThan(0.70));
      expect(geo.verseTop, closeTo(0.33, 0.01));
      final hidden = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
        keywordsShown: false,
      );
      expect(hidden.legendDst, isNull);
      final shown = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
      );
      expect(shown.legendDst, isNotNull);
    });

    test('آيات عارية نازلة لأسفل الصفحة لا تُقصّ ولا تُخلط بصندوق',
        () async {
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[];
      for (var y = 160; y <= 845; y += 45) {
        rects.add((ui.Rect.fromLTWH(110, y.toDouble(), 500, 8),
            const ui.Color(0xFF111111)));
      }
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['albuzi']!;
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      expect(geo!.legendPresent, isFalse);
      expect(geo.legendTop, isNull);
      // آخر سطر عند 845/1018 ≈ 0.83 محفوظ كاملًا.
      expect(geo.verseBottom, greaterThan(0.83));
    });

    test('قالون: تذييل إسلام ويب خارج شريط الآيات دائمًا',
        () async {
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(430, 80, 220, 8),
            const ui.Color(0xFF111111)),
        (const ui.Rect.fromLTWH(250, 940, 220, 8),
            const ui.Color(0xFF0000CC)),
      ];
      for (var y = 335; y < 620; y += 45) {
        rects.add((ui.Rect.fromLTWH(110, y.toDouble(), 500, 8),
            const ui.Color(0xFF111111)));
      }
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['qaloon']!;
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      expect(geo!.legendTop, isNull);
      expect(geo.verseBottom, lessThan(0.65));
      expect(geo.verseTop, closeTo(0.325, 0.01));
    });

    test('صفحة قصيرة: فراغ المصدر يُقصّ فلا تنزل الآيات', () async {
      // أول البقرة: آيات في وسط الصفحة في المصدر.
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(430, 85, 220, 8),
            const ui.Color(0xFF111111)),
      ];
      for (var y = 335; y < 620; y += 45) {
        rects.add((ui.Rect.fromLTWH(110, y.toDouble(), 500, 8),
            const ui.Color(0xFF111111)));
      }
      final rgba = await _syntheticImage(w, h, rects);
      final profile = mushafProfiles['hesham']!;
      final geo = detectPageGeometry(rgba, w, h, profile);
      expect(geo, isNotNull);
      expect(geo!.verseTop, closeTo(0.325, 0.01));
      final layout = computeGeneralLayout(
        pageWidth: w,
        pageHeight: h,
        profile: profile,
        geo: geo,
        keywordsShown: false,
      );
      final canvas = canonicalCanvasSize(w);
      expect(layout.contentWidth, canvas.width);
      expect(layout.contentHeight, canvas.height);
      // صفحة قصيرة: الآيات متمركزة رأسيًا في مساحة القالب
      // عند الإخفاء، لا منزاحة كما في المصدر ولا ملصوقة
      // بالأعلى بفراغ ضخم تحتها (2.14.1).
      final templateTop = 0.168 * layout.contentHeight;
      final templateBottom =
          WarshPageGeometry.versesBottomHiddenFrac * layout.contentHeight;
      expect(
          layout.versesDst.top,
          closeTo(
              templateTop +
                  (templateBottom - templateTop - layout.versesDst.height) /
                      2,
              2));
    });

    test('خط الأنابيب: فاتحة عارية مغلقة الكلمات بلا صندوق بالبكسل',
        () async {
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[];
      for (var y = 340; y < 660; y += 45) {
        rects.add((ui.Rect.fromLTWH(180, y.toDouble(), 360, 8),
            const ui.Color(0xFF111111)));
      }
      rects.add((const ui.Rect.fromLTWH(65, 855, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(65, 895, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(150, 872, 120, 6),
          const ui.Color(0xFF111111)));
      final png = await _syntheticPng(w, h, rects);

      Future<int> bottomLineRows(bool shown) async {
        final out = await enlargeMushafPage(
          'albuzi',
          png,
          greenRing: null,
          starRing: null,
          options: PageRenderOptions(keywordsShown: shown),
        );
        expect(out, isNotNull);
        final image = await decodeUiImage(out!);
        final canvas = canonicalCanvasSize(w);
        expect(image.width, canvas.width);
        expect(image.height, canvas.height);
        final data =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final rgba = data!.buffer.asUint8List();
        var lines = 0;
        // خطّا الكلمات المفتاحية الأسودان الطويلان أسفل
        // اللوحة فقط (حدّ مصدرهما الرمادي مستبعد أصلًا).
        for (var y = (image.height * 0.88).round();
            y < (image.height * 0.98).round();
            y++) {
          var rowBlack = 0;
          for (var x = 20; x < image.width - 20; x++) {
            final i = (y * image.width + x) * 4;
            if (rgba[i] < 120 && rgba[i + 1] < 120 && rgba[i + 2] < 120) {
              rowBlack++;
            }
          }
          if (rowBlack > image.width * 0.6) lines++;
        }
        image.dispose();
        return lines;
      }

      expect(await bottomLineRows(false), 0,
          reason: 'الكلمات ظاهرة رغم إغلاقها');
      expect(await bottomLineRows(true), greaterThan(0),
          reason: 'الكلمات غائبة رغم فتحها');
    });
    test('العارية: الكلمات في الفاتحة وحدها، وحفص بلا كلمات',
        () async {
      const w = 720;
      const h = 1018;
      final rects = <(ui.Rect, ui.Color)>[];
      for (var y = 340; y < 660; y += 45) {
        rects.add((ui.Rect.fromLTWH(180, y.toDouble(), 360, 8),
            const ui.Color(0xFF111111)));
      }
      rects.add((const ui.Rect.fromLTWH(65, 855, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(65, 895, 590, 3),
          const ui.Color(0xFFA8A8A8)));
      rects.add((const ui.Rect.fromLTWH(150, 872, 120, 6),
          const ui.Color(0xFF111111)));
      final rgba = await _syntheticImage(w, h, rects);
      final albuzi = mushafProfiles['albuzi']!;
      final p1 = detectPageGeometry(rgba, w, h, albuzi, page: 1);
      expect(p1!.legendPresent, isTrue);
      final p2 = detectPageGeometry(rgba, w, h, albuzi, page: 2);
      expect(p2!.legendPresent, isFalse);
      expect(p2.legendTop, isNull);
      final hafs = mushafProfiles['hafs']!;
      final hafsP1 = detectPageGeometry(rgba, w, h, hafs, page: 1);
      expect(hafsP1!.legendPresent, isFalse);
      expect(hafsP1.legendTop, isNull);
    });
  });

  group('تقوية ألوان التجويد', () {
    test('الملوّن يزداد تشبّعًا، والأسود والأبيض والرمادي لا تُمسّ',
        () {
      // 5 بكسلات: أبيض، أسود، رمادي، وردي فاقع، أزرق فاتح.
      final rgba = Uint8List.fromList(<int>[
        255, 255, 255, 255,
        0, 0, 0, 255,
        128, 128, 128, 255,
        255, 0, 255, 255,
        150, 200, 255, 255,
      ]);
      boostTajwidColors(rgba, 5, 1);
      // الأبيض والأسود والرمادي كما هي.
      expect(rgba.sublist(0, 3), <int>[255, 255, 255]);
      expect(rgba.sublist(4, 7), <int>[0, 0, 0]);
      expect(rgba.sublist(8, 11), <int>[128, 128, 128]);
      // الوردي الفاقع مشبّع أصلًا فيبقى (255، 0، 255).
      expect(rgba.sublist(12, 15), <int>[255, 0, 255]);
      // الأزرق الفاتح: كرومته تزداد (من 105 إلى نحو 137).
      int chroma(int i) {
        final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
        final mx = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final mn = r < g ? (r < b ? r : b) : (g < b ? g : b);
        return mx - mn;
      }

      expect(chroma(16), greaterThan(105));
      // والأزرق نفسه يغمقّ قليلًا (قناته الحمراء تنقص).
      expect(rgba[16], lessThan(150));
    });
  });

  group('العرض النهائي بالبكسل (التصميم المعتمَد)', () {
    test('إطار أسود منحني، بلا أخضر، وكلمات بخطّين متوازيين',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final jpeg =
          await File('test/testdata/warsh-342.jpg').readAsBytes();
      // بلا حلقة إطار أصلًا: الإطار الأخضر محذوف من العرض.
      final out = await enlargeWarshPage(jpeg, null);
      expect(out, isNotNull);
      final image = await decodeUiImage(out!);
      final data =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final rgba = data!.buffer.asUint8List();
      final w = image.width;
      final h = image.height;
      int lum(int x, int y) {
        final i = (y * w + x) * 4;
        return (rgba[i] + rgba[i + 1] + rgba[i + 2]) ~/ 3;
      }

      // الإطار الأسود منحني الزوايا على القالب: بداخل
      // 0.005W من كل جهة، الركن أبيض (الانحناء)، ووسط
      // الحواف أسود على بُعد البداخل، وداخله وخارجه أبيض.
      final inset = (0.005 * w).round();
      expect(lum(1, 1), greaterThan(240), reason: 'الركن منحني');
      expect(lum(w ~/ 2, 1), greaterThan(240));
      expect(lum(w ~/ 2, inset), lessThan(100),
          reason: 'الحد الأعلى أسود');
      expect(lum(w ~/ 2, inset + 8), greaterThan(240));
      expect(lum(inset, h ~/ 2), lessThan(100),
          reason: 'الحد الأيسر أسود');
      expect(lum(w - inset - 1, h ~/ 2), lessThan(100),
          reason: 'الحد الأيمن أسود');
      expect(lum(w ~/ 2, h - inset - 1), lessThan(100),
          reason: 'الحد الأسفل أسود');

      // لا إطار أخضر: البكسلات الخضراء الباقية علامات
      // تجويد داخل النص فقط (قيس 0.06%؛ كان الإطار الأخضر
      // وحده نحو 3% من الصورة)، ولا أخضر في الحواف إطلاقًا.
      var green = 0;
      var greenBorder = 0;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final r = rgba[i];
          final g = rgba[i + 1];
          final b = rgba[i + 2];
          if (g > 70 && g - r > 30 && g - b > 30) {
            green++;
            if (x < 20 || y < 20 || x >= w - 20 || y >= h - 20) {
              greenBorder++;
            }
          }
        }
      }
      expect(green / (w * h), lessThan(0.002));
      expect(greenBorder, 0);

      // الكلمات المفتاحية بين خطّين مستقيمين متوازيين:
      // أسودان على العمود الأوسط فوق المحتوى وتحته، وبلا
      // جوانب رأسية عند طرفيهما، وحدّ مصدرها مستبعد.
      final smallCodec =
          await ui.instantiateImageCodec(jpeg, targetWidth: 720);
      final small = (await smallCodec.getNextFrame()).image;
      final smallData =
          await small.toByteData(format: ui.ImageByteFormat.rawRgba);
      final legend = detectLegendBounds(
          smallData!.buffer.asUint8List(), small.width, small.height);
      small.dispose();
      final inImage = await decodeUiImage(jpeg);
      final layout = computeEnlargedLayout(
        pageWidth: inImage.width,
        pageHeight: inImage.height,
        legend: legend,
      );
      inImage.dispose();
      expect(w, layout.contentWidth);
      expect(h, layout.contentHeight);
      final box = layout.legendBoxDst;
      final cx = w ~/ 2;
      expect(box.left, closeTo(0.030 * w, 2));
      expect(box.right, closeTo(0.970 * w, 2));
      // الخطّان الأسودان فوق المحتوى وتحته (أدكن بكسل
      // قرب موضعهما: سمكهما كسر من العرض فيتوزع على
      // صفّين عند هذا الحجم).
      int darkestNear(double y) {
        var m = 255;
        for (var dy = -2; dy <= 2; dy++) {
          final v = lum(cx, y.round() + dy);
          if (v < m) m = v;
        }
        return m;
      }

      expect(darkestNear(box.top), lessThan(100),
          reason: 'الخط الأعلى');
      expect(lum(cx, box.top.round() + 6), greaterThan(200),
          reason: 'فراغ تحت الخط الأعلى');
      expect(lum(cx, box.bottom.round() - 6), greaterThan(200),
          reason: 'فراغ فوق الخط الأسفل');
      expect(darkestNear(box.bottom), lessThan(100),
          reason: 'الخط الأسفل');
      // بلا جوانب رأسية: طرفا الخطَّين أبيضان في المنتصف.
      final midY = ((box.top + box.bottom) / 2).round();
      expect(lum(box.left.round(), midY), greaterThan(200),
          reason: 'لا جانب رأسي أيسر');
      expect(lum(box.right.round(), midY), greaterThan(200),
          reason: 'لا جانب رأسي أيمن');
      // وتحت الخط الأسفل لا سطر إسلام ويب (العمود الأوسط
      // أبيض منه حتى إطار اللوحة).
      for (var y = box.bottom.round() + 6; y < h - inset - 4; y++) {
        expect(lum(cx, y), greaterThan(200),
            reason: 'لا سطر تحت الكلمات عند y=$y');
      }
      image.dispose();
    });
  });

  group('كشف صندوق الألوان', () {
    test('يجد الصندوق على صورة صناعية', () async {
      // صورة بيضاء 720×1018 فيها خطّان رماديان أفقيان
      // (حواف الصندوق) وخط نص أسود فوقهما.
      const w = 720;
      const h = 1018;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      final gray = ui.Paint()..color = const ui.Color(0xFFA8A8A8);
      canvas.drawRect(
          const ui.Rect.fromLTWH(50, 848, 620, 2), gray);
      canvas.drawRect(
          const ui.Rect.fromLTWH(50, 935, 620, 2), gray);
      final black = ui.Paint()..color = const ui.Color(0xFF111111);
      canvas.drawRect(const ui.Rect.fromLTWH(100, 300, 400, 8), black);
      final picture = recorder.endRecording();
      final image = await picture.toImage(w, h);
      final data =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final bounds = detectLegendBounds(
          data!.buffer.asUint8List(), w, h);
      // الخط الأعلى عند 848/1018 ≈ 0.833، والأسفل 935/1018 ≈ 0.919.
      expect(bounds.top, closeTo(0.833, 0.01));
      expect(bounds.bottom, closeTo(0.919, 0.01));
      // لا سطر إسلام ويب في الصورة الصناعية: الرجوع الاحتياطي.
      expect(bounds.creditBottom, closeTo(bounds.bottom + 0.033, 0.005));
      image.dispose();
      picture.dispose();
    });

    test('سطر آيات كثيف رمادي لا يُظنّ حدَّ صندوق', () async {
      // انحدار ورش 235/546 (2026-12-21): صف رمادي كثيف
      // عند y≈0.655 (حواف حروف سطر آيات كثيف عند التصغير)
      // كان يُكتشف حدًّا أعلى للصندوق فتُقصّ الآيات فوقه
      // وتختفي أسطر كاملة. الصندوق الحقيقي عند 0.833/0.919.
      const w = 720;
      const h = 1018;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      final gray = ui.Paint()..color = const ui.Color(0xFFA8A8A8);
      // سطر الآيات الكثيف المموّه عند 0.655.
      canvas.drawRect(const ui.Rect.fromLTWH(50, 667, 620, 2), gray);
      // حدّا الصندوق الحقيقيان.
      canvas.drawRect(const ui.Rect.fromLTWH(50, 848, 620, 2), gray);
      canvas.drawRect(const ui.Rect.fromLTWH(50, 935, 620, 2), gray);
      final picture = recorder.endRecording();
      final image = await picture.toImage(w, h);
      final data =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final bounds =
          detectLegendBounds(data!.buffer.asUint8List(), w, h);
      expect(bounds.top, closeTo(0.833, 0.01),
          reason: 'الحد الأعلى هو الصندوق لا سطر الآيات');
      expect(bounds.bottom, closeTo(0.919, 0.01));
      image.dispose();
      picture.dispose();
    });

    test('يرجع القالب عند غياب الصندوق', () {
      final white = Uint8List(720 * 1018 * 4);
      for (var i = 0; i < white.length; i += 4) {
        white[i] = 255;
        white[i + 1] = 255;
        white[i + 2] = 255;
        white[i + 3] = 255;
      }
      final bounds = detectLegendBounds(white, 720, 1018);
      expect(bounds.top, 0.833);
      expect(bounds.bottom, 0.919);
      expect(bounds.creditBottom, 0.949);
    });
  });

  group('الكشف العام', () {
    test('يجد صندوقًا أحمر وصندوقًا فيروزيًا متقطعًا', () async {
      // صورة 720×1018: صندوق أحمر عند y ‏0.85–0.907‏
      // (حدّان أحمران)، وصندوق فيروزي متقطع عند الموضع نفسه
      // في صورة ثانية.
      const w = 720;
      const h = 1018;
      final red = await _syntheticImage(w, h, <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(70, 866, 580, 3),
            const ui.Color(0xFFC00000)),
        (const ui.Rect.fromLTWH(70, 921, 580, 3),
            const ui.Color(0xFFC00000)),
      ]);
      final profile = mushafProfiles['alhareth']!;
      final foundRed = detectLegendBoundsGeneralized(red, w, h, profile);
      expect(foundRed, isNotNull);
      expect(foundRed!.top, closeTo(0.851, 0.01));
      expect(foundRed.bottom, closeTo(0.907, 0.01));

      // حدّ متقطع: شرائط فيروزية متقطعة (50% تغطية).
      final rects = <(ui.Rect, ui.Color)>[];
      for (var x = 100; x < 620; x += 20) {
        rects.add((ui.Rect.fromLTWH(x.toDouble(), 890, 10, 3),
            const ui.Color(0xFF008080)));
        rects.add((ui.Rect.fromLTWH(x.toDouble(), 937, 10, 3),
            const ui.Color(0xFF008080)));
      }
      final dashed = await _syntheticImage(w, h, rects);
      final blueProfile = mushafProfiles['wardan']!;
      final foundDashed =
          detectLegendBoundsGeneralized(dashed, w, h, blueProfile);
      expect(foundDashed, isNotNull);
      expect(foundDashed!.top, closeTo(0.874, 0.01));
      expect(foundDashed.bottom, closeTo(0.921, 0.01));
    });

    test('لا يخلط سطر إسلام ويب بحدّ الصندوق السفلي', () async {
      // صندوق رمادي + سطور نص أزرق صغيرة تحته (سطر إسلام
      // ويب): أسفل الصندوق يجب أن يبقى حدّ الصندوق لا النص.
      const w = 720;
      const h = 1018;
      final rgba = await _syntheticImage(w, h, <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(70, 890, 580, 3),
            const ui.Color(0xFFA8A8A8)),
        (const ui.Rect.fromLTWH(70, 937, 580, 3),
            const ui.Color(0xFFA8A8A8)),
        (const ui.Rect.fromLTWH(300, 955, 120, 4),
            const ui.Color(0xFF0000CC)),
        (const ui.Rect.fromLTWH(300, 963, 120, 4),
            const ui.Color(0xFF0000CC)),
      ]);
      final profile = mushafProfiles['wardan']!;
      final found = detectLegendBoundsGeneralized(rgba, w, h, profile);
      expect(found, isNotNull);
      expect(found!.bottom, closeTo(0.921, 0.01));
      // التذييل بعد الصندوق (سطر النص الأزرق).
      expect(found.footerBottom, greaterThan(found.bottom));
      expect(found.footerBottom, lessThan(0.955));
    });

    test('الترويسة تتوقف عند الفجوة قبل الآيات', () async {
      // ترويسة سطران عند y ‏0.08–0.11‏، ثم فجوة، ثم آيات
      // من y ‏0.15‏: الكشف يجب أن يتوقف عند 0.11 لا 0.15.
      const w = 720;
      const h = 1018;
      final rgba = await _syntheticImage(w, h, <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(430, 85, 220, 8),
            const ui.Color(0xFF111111)),
        (const ui.Rect.fromLTWH(430, 100, 220, 8),
            const ui.Color(0xFF111111)),
        (const ui.Rect.fromLTWH(100, 155, 520, 8),
            const ui.Color(0xFF111111)),
        (const ui.Rect.fromLTWH(100, 175, 520, 8),
            const ui.Color(0xFF111111)),
      ]);
      final profile = mushafProfiles['hesham']!;
      final found = detectHeaderBounds(rgba, w, h, profile);
      expect(found, isNotNull);
      expect(found!.y0, closeTo(0.083, 0.01));
      expect(found.y1, closeTo(0.108, 0.01));
      expect(found.y1, lessThan(0.13));
    });

    test('إطار حبر الصفحة العارية', () async {
      const w = 720;
      const h = 1018;
      final rgba = await _syntheticImage(w, h, <(ui.Rect, ui.Color)>[
        (const ui.Rect.fromLTWH(110, 280, 500, 10),
            const ui.Color(0xFF111111)),
        (const ui.Rect.fromLTWH(110, 700, 500, 10),
            const ui.Color(0xFF111111)),
      ]);
      final found = detectVerseBounds(rgba, w, h);
      expect(found, isNotNull);
      expect(found!.x0, closeTo(0.147, 0.01));
      expect(found.x1, closeTo(0.853, 0.01));
      expect(found.y0, closeTo(0.271, 0.01));
      expect(found.y1, closeTo(0.701, 0.01));
    });
  });

  group('خط الأنابيب على صفحات الجزء 18 كله', () {
    test('صفحات 342–361', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final outDir = Directory('test/testdata/out');
      await outDir.create(recursive: true);
      final ringBytes =
          await File('assets/warsh-frame-ring.png').readAsBytes();
      final ring = await decodeUiImage(ringBytes);
      for (var page = 342; page <= 361; page++) {
        final jpeg =
            await File('test/testdata/warsh-$page.jpg').readAsBytes();
        final out = await enlargeWarshPage(jpeg, ring);
        expect(out, isNotNull,
            reason: 'فشل خط الأنابيب على الصفحة $page');
        final outImage = await decodeUiImage(out!);
        // لوحة القالب عند إدخال 1439 في الصفحات العشرين
        // كلها بلا استثناء.
        final canvas = canonicalCanvasSize(1439);
        expect(outImage.width, canvas.width);
        expect(outImage.height, canvas.height);
        await File('${outDir.path}/warsh-$page-enlarged.png')
            .writeAsBytes(out);
        // ignore: avoid_print
        print('page $page -> ${outImage.width}x${outImage.height} '
            '(${out.length} bytes)');
        outImage.dispose();
      }
      ring.dispose();
    });
  });

  group('خط الأنابيب على كل المصاحف', () {
    test('عيّنة 5 صفحات من كل مصحف', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final outDir = Directory('test/testdata/out-all');
      await outDir.create(recursive: true);
      final greenRing =
          await decodeUiImage(await File('assets/warsh-frame-ring.png')
              .readAsBytes());
      final starRing =
          await decodeUiImage(await File('assets/star-frame-ring.png')
              .readAsBytes());
      final manifest = <Map<String, Object?>>[];
      final failures = <String>[];
      final timings = <String, List<int>>{};
      for (final book in _allBooks) {
        final profile = mushafProfiles[book]!;
        for (final page in _samplePages) {
          final stopwatch = Stopwatch()..start();
          final jpegBytes =
              await File('test/testdata/$book-$page.jpg').readAsBytes();
          final out = await enlargeMushafPage(
            book,
            jpegBytes,
            greenRing: greenRing,
            starRing: starRing,
          );
          stopwatch.stop();
          final ms = stopwatch.elapsedMilliseconds;
          (timings[profile.frame.name] ??= <int>[]).add(ms);
          if (out == null) {
            failures.add('$book-$page');
            continue;
          }
          final inImage = await decodeUiImage(jpegBytes);
          final outImage = await decodeUiImage(out);
          // إطار واحد الحجم لكل المصاحف والصفحات: أبعاد
          // اللوحة الموحَّدة لعرض الإدخال نفسه.
          final canvas = canonicalCanvasSize(inImage.width);
          expect(outImage.width, canvas.width,
              reason: '$book-$page width');
          expect(outImage.height, canvas.height,
              reason: '$book-$page height');
          // هندسة الصفحة من الكود نفسه (لبيان التحقق الخارجي).
          Map<String, Object?> layoutJson;
          if (book == 'warsh') {
            final smallCodec = await ui.instantiateImageCodec(
                jpegBytes, targetWidth: 720);
            final smallFrame = await smallCodec.getNextFrame();
            final small = smallFrame.image;
            final rgba = await small.toByteData(
                format: ui.ImageByteFormat.rawRgba);
            final rgbaBytes = rgba!.buffer.asUint8List();
            final legend = detectLegendBounds(
                rgbaBytes, small.width, small.height);
            final trim = inkRowBounds(
                rgbaBytes,
                small.width,
                small.height,
                WarshPageGeometry.stripX0,
                WarshPageGeometry.stripX1,
                WarshPageGeometry.stripTop,
                legend.top - 0.004);
            final layout = computeEnlargedLayout(
              pageWidth: inImage.width,
              pageHeight: inImage.height,
              legend: legend,
              verseTop: trim?.$1,
              verseBottom: trim?.$2,
            );
            small.dispose();
            layoutJson = <String, Object?>{
              'versesSrc': <double>[
                layout.versesSrc.left / inImage.width,
                layout.versesSrc.top / inImage.height,
                layout.versesSrc.right / inImage.width,
                layout.versesSrc.bottom / inImage.height,
              ],
              'versesDst': <double>[
                layout.versesDst.left,
                layout.versesDst.top,
                layout.versesDst.right,
                layout.versesDst.bottom,
              ],
              'headerDst': <double>[
                layout.headerDst.left,
                layout.headerDst.top,
                layout.headerDst.right,
                layout.headerDst.bottom,
              ],
              'legendDst': <double>[
                layout.legendDst.left,
                layout.legendDst.top,
                layout.legendDst.right,
                layout.legendDst.bottom,
              ],
              // سطر إسلام ويب محذوف: لا تذييل في البيان.
              'footerDst': null,
              'logoDst': null,
            };
          } else {
            final smallCodec = await ui.instantiateImageCodec(
                jpegBytes, targetWidth: 720);
            final smallFrame = await smallCodec.getNextFrame();
            final small = smallFrame.image;
            final rgba = await small.toByteData(
                format: ui.ImageByteFormat.rawRgba);
            final geo = detectPageGeometry(
                rgba!.buffer.asUint8List(),
                small.width,
                small.height,
                profile);
            small.dispose();
            expect(geo, isNotNull, reason: 'لا هندسة لـ $book-$page');
            final layout = computeGeneralLayout(
              pageWidth: inImage.width,
              pageHeight: inImage.height,
              profile: profile,
              geo: geo!,
            );
            List<double>? rect(ui.Rect? r) => r == null
                ? null
                : <double>[r.left, r.top, r.right, r.bottom];
            layoutJson = <String, Object?>{
              'versesSrc': <double>[
                layout.versesSrc.left / inImage.width,
                layout.versesSrc.top / inImage.height,
                layout.versesSrc.right / inImage.width,
                layout.versesSrc.bottom / inImage.height,
              ],
              'versesDst': rect(layout.versesDst),
              'headerDst': rect(layout.headerDst),
              'legendDst': rect(layout.legendDst),
              'footerDst': rect(layout.footerDst),
              'logoDst': rect(layout.logoDst),
              'detected': <String, Object?>{
                'verseTop': geo.verseTop,
                'verseBottom': geo.verseBottom,
                'legendTop': geo.legendTop,
                'legendBottom': geo.legendBottom,
                'footerBottom': geo.footerBottom,
              },
            };
          }
          manifest.add(<String, Object?>{
            'book': book,
            'page': page,
            'family': profile.frame.name,
            'inW': inImage.width,
            'inH': inImage.height,
            'outW': outImage.width,
            'outH': outImage.height,
            'gain': inImage.width / outImage.width,
            'ms': ms,
            ...layoutJson,
          });
          await File('${outDir.path}/$book-$page.png')
              .writeAsBytes(out);
          // ignore: avoid_print
          print('$book-$page -> ${outImage.width}x${outImage.height} '
              'gain ${(inImage.width / outImage.width).toStringAsFixed(2)} '
              '${ms}ms');
          inImage.dispose();
          outImage.dispose();
        }
      }
      await File('${outDir.path}/manifest.json')
          .writeAsString(jsonEncode(manifest));
      for (final entry in timings.entries) {
        final times = entry.value..sort();
        // ignore: avoid_print
        print('${entry.key}: n=${times.length} '
            'median=${times[times.length ~/ 2]}ms '
            'max=${times.last}ms');
      }
      expect(failures, isEmpty,
          reason: 'فشل خط الأنابيب على: ${failures.join(', ')}');
      expect(manifest.length, _allBooks.length * _samplePages.length);
      greenRing.dispose();
      starRing.dispose();
    }, timeout: const Timeout(Duration(minutes: 10)));
  });

  group('الحدة والأداء', () {
    test('صفحة ورش بدقة 2480 حادة وسريعة بما يكفي', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final jpeg = await File('test/testdata/warsh-342-2480.jpg')
          .readAsBytes();
      final inImage = await decodeUiImage(jpeg);
      expect(inImage.width, closeTo(2480, 5));
      final stopwatch = Stopwatch()..start();
      // بلا حلقة إطار: الإطار الأخضر محذوف من العرض.
      final out = await enlargeWarshPage(jpeg, null);
      stopwatch.stop();
      expect(out, isNotNull);
      final outImage = await decodeUiImage(out!);
      // لوحة القالب عند إدخال 2481 (كسب عرض ~1.24).
      final canvas = canonicalCanvasSize(inImage.width);
      expect(outImage.width, canvas.width);
      expect(outImage.height, canvas.height);
      expect(inImage.width / outImage.width, greaterThan(1.20));

      // الحدة الفعلية: شريط الآيات يُنسخ 1:1 من التصيير
      // الأصلي، فيجب أن يبقى متوسط تدرّجه الأفقي كما هو
      // تقريبًا (تقوية الألوان وتلوين الخلفية وحدهما
      // يحرّكانه قليلًا). أي إعادة تحجيم أو ترشيح عالٍ عند
      // الحجم نفسه يضبّب الحروف فيهبط به بوضوح — قيس
      // `FilterQuality.high` في المرورين عند 0.92 من
      // الأصل هنا و0.82 عند 1440، فعتبة 0.95 تكشفه.
      final smallCodec =
          await ui.instantiateImageCodec(jpeg, targetWidth: 720);
      final small = (await smallCodec.getNextFrame()).image;
      final smallData =
          await small.toByteData(format: ui.ImageByteFormat.rawRgba);
      final smallBytes = smallData!.buffer.asUint8List();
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
      small.dispose();
      final layout = computeEnlargedLayout(
        pageWidth: inImage.width,
        pageHeight: inImage.height,
        legend: legend,
        verseTop: trim?.$1,
        verseBottom: trim?.$2,
      );
      final inData =
          await inImage.toByteData(format: ui.ImageByteFormat.rawRgba);
      final outData =
          await outImage.toByteData(format: ui.ImageByteFormat.rawRgba);
      final inGx = _meanAbsGx(inData!.buffer.asUint8List(),
          inImage.width, layout.versesSrc);
      final outGx = _meanAbsGx(outData!.buffer.asUint8List(),
          outImage.width, layout.versesDst);
      // ignore: avoid_print
      print('2480px warsh-342: ${stopwatch.elapsedMilliseconds}ms '
          '-> ${outImage.width}x${outImage.height} '
          'meanGx in=${inGx.toStringAsFixed(3)} '
          'out=${outGx.toStringAsFixed(3)} '
          'ratio=${(outGx / inGx).toStringAsFixed(3)}');
      expect(outGx / inGx, greaterThan(0.90),
          reason: 'حدة الآيات هبطت: النسخ ليس 1:1 حادًا');
      // حدّ أعلى سخي في بيئة الاختبار (JIT)؛ على الهاتف
      // (AOT) أسرع. الغرض كشف التدهور لا قياس الهاتف.
      expect(stopwatch.elapsedMilliseconds, lessThan(15000));
      inImage.dispose();
      outImage.dispose();
    }, timeout: const Timeout(Duration(minutes: 5)));
  });
}
