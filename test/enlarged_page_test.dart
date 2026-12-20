// اختبارات تكبير نص المصاحف الواحد والعشرين — النسخة النهائية.
//
// يغطي:
//  - بوابة التفعيل (المصاحف الـ21 كلها، كل الصفحات؛ المتون لا).
//  - جدول الهندسات: 21 ملفًا، ثلاث عائلات، وشرائط تحتوي
//    المواضع المقيسة لكل مصحف.
//  - التخطيط الموحَّد v2.8: لوحة ثابتة الحجم والنسبة
//    لكل المصاحف والصفحات وحالتي الكلمات المفتاحية،
//    إطار أسود منحني بحجم واحد وموضع واحد، خلفية بيضاء
//    دائمًا، آيات مقصوصة الفراغ ومكبَّرة تناسبيًا،
//    وكلمات مفتاحية مثبتة أسفل اللوحة بإطار مزدوج
//    الخطوط أو مخفية أصلًا عند إغلاقها في كل المصاحف.
//  - تدقيق هندسي برمجي: 21 مصحفًا × أنواع صفحات
//    (كاملة/قصيرة/نازلة) × الحالتين، وخيارات بيضاء فقط
//    مع ترحيل المفتاح القديم وذاكرة صفحات v3.
//  - الكشف العام: صندوق رمادي/أسود/أحمر/فيروزي متقطع،
//    وصندوق فاتحة العارية المنفصل، وصندوق مكسور الحدّ،
//    وترويسة تتوقف عند الفجوة، وقصّ فراغ الآيات.
//  - العرض النهائي بالبكسل: إطار أسود منحني، لا أخضر،
//    وخطّا الكلمات المفتاحية المزدوجان.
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
    test('المصاحف الـ21 كلها، كل الصفحات', () {
      for (final book in _allBooks) {
        for (final page in <int>[1, 2, 100, 342, 500, 604]) {
          expect(isEnlargedPage(book, page), isTrue, reason: book);
        }
      }
      expect(enlargedMushafIds.length, 21);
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
    test('21 ملفًا في ثلاث عائلات', () {
      expect(mushafProfiles.length, 21);
      const green = <String>{
        'qaloon', 'warsh', 'qunbol', 'hesham',
        'shuaba', 'khalaf', 'khallad', 'alhareth',
      };
      const bare = <String>{
        'albuzi', 'dori-abi-amr', 'alsosi',
        'thakwaan', 'hafs', 'dori-kisai',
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
      expect(green.length + bare.length + blueStar.length, 21);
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
        // صندوق الفاتحة العارض يُكتشف في الصفحة نفسها.
        expect(mushafProfiles[id]!.occasionalLegend, isTrue,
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

  group('هندسة التخطيط الموحَّدة (ورش)', () {
    test('لوحة ثابتة، آيات متمركزة، صندوق مثبت أسفل', () {
      const pageW = 1440;
      const pageH = 2036;
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      final layout = computeEnlargedLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        legend: legend,
      );

      // اللوحة الموحَّدة: 1166×1943 عند إدخال 1440 في كل
      // صفحة ومصحف وحالة كلمات مفتاحية.
      expect(layout.contentWidth, 1166);
      expect(layout.contentHeight, 1943);
      expect(layout.contentWidth / layout.contentHeight,
          closeTo(WarshPageGeometry.canonicalAspect, 0.001));
      // كسب التكبير = عرض الصفحة الأصلية ÷ عرض اللوحة.
      final gain = pageW / layout.contentWidth;
      expect(gain, greaterThan(1.20));
      expect(gain, lessThan(1.27));

      // الآيات متمركزة بهامشين متساويين (64) وتبدأ تحت
      // صف الترويسة المحجوز مباشرة.
      expect(layout.versesDst.left, closeTo(64, 2));
      expect(layout.contentWidth - layout.versesDst.right,
          closeTo(layout.versesDst.left, 2));
      expect(layout.versesDst.top, closeTo(145, 3));
      // الترويسة يمينًا على حدّ الآيات الأيمن، داخل صفها.
      expect(layout.headerDst.right,
          closeTo(layout.versesDst.right, 2));
      expect(layout.headerDst.top, greaterThanOrEqualTo(64));
      expect(layout.headerDst.bottom, lessThan(layout.versesDst.top));

      // الصندوق مثبت أسفل اللوحة: أسفله على الهامش الأسفل
      // نفسه (64)، وإطاره على عرض الآيات وداخل شريطه.
      expect(layout.showLegend, isTrue);
      expect(layout.contentHeight - layout.legendDst.bottom,
          closeTo(64, 2));
      expect(layout.legendBoxDst.left,
          closeTo(layout.versesDst.left, 2));
      expect(layout.legendBoxDst.right,
          closeTo(layout.versesDst.right, 2));
      expect(layout.legendBoxDst.top,
          greaterThanOrEqualTo(layout.legendDst.top));
      expect(layout.legendBoxDst.bottom,
          lessThanOrEqualTo(layout.legendDst.bottom));
      // لا سطر إسلام ويب.
      expect(layout.creditDst.width, 0);
      expect(layout.creditDst.height, 0);
      // منطقة الآيات تمتد حتى الصندوق لتوزيع الأسطر فيها
      // (final.pdf ص1/ص2) والحروف بتحجيم تناسبي واحد.
      expect(layout.versesDst.bottom,
          lessThan(layout.legendDst.top));
      expect(layout.versesDst.height,
          greaterThan(layout.versesSrc.height *
              layout.versesDst.width /
              layout.versesSrc.width));
    });

    test('إخفاء الكلمات المفتاحية: لوحة نفسها وآيات أكبر', () {
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      final shown = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
      );
      final hidden = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
        keywordsShown: false,
      );
      // الإطار لا يتغير حجمًا ولا موضعًا بين الحالتين.
      expect(hidden.contentWidth, shown.contentWidth);
      expect(hidden.contentHeight, shown.contentHeight);
      // بلا صندوق وبلا خطّيه المزدوجين أصلًا.
      expect(hidden.showLegend, isFalse);
      expect(hidden.legendDst.width, 0);
      expect(hidden.legendBoxDst.width, 0);
      // كما في final.pdf ص2: العرض والهامش نفسهما،
      // والأسطر تتوزع على منطقة أطول بلا صندوق.
      expect(hidden.versesDst.left, closeTo(shown.versesDst.left, 2));
      expect(hidden.versesDst.width, closeTo(shown.versesDst.width, 2));
      expect(hidden.versesDst.height,
          greaterThan(shown.versesDst.height * 1.05));
      expect(hidden.creditDst.width, 0);
    });

    test('صندوق منخفض لا يغيّر اللوحة ولا موضع الصندوق', () {
      const legend =
          LegendBounds(top: 0.88, bottom: 0.95, creditBottom: 0.965);
      final layout = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
      );
      expect(layout.contentWidth, 1166);
      expect(layout.contentHeight, 1943);
      expect(layout.contentHeight - layout.legendDst.bottom,
          closeTo(64, 2));
      expect(layout.legendBoxDst.bottom,
          lessThanOrEqualTo(layout.legendDst.bottom));
      expect(layout.creditDst.width, 0);
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
    });
  });

  group('التخطيط العام الموحَّد', () {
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
      // شريط الصندوق العام يوسَّع أفقيًا قليلًا داخل الثقب
      // فيختلف ارتفاعه المعروض ببكسل واحد تقريبًا.
      expect(general.legendDst!.top, closeTo(legacy.legendDst.top, 2));
      expect(general.legendDst!.bottom,
          closeTo(legacy.legendDst.bottom, 2));
      expect(general.logoSrc, isNull);
      expect(general.logoDst, isNull);
      expect(general.footerSrc, isNull);
      expect(general.footerDst, isNull);
      expect(general.showLegend, isTrue);
    });

    test('العائلة الزرقاء: اللوحة نفسها وآيات تملأ الارتفاع',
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
      // الترويسة يمينًا على حدّ الآيات، والصندوق مثبت أسفل.
      expect(layout.headerDst.right,
          closeTo(layout.versesDst.right, 2));
      expect(layout.legendDst, isNotNull);
      expect(layout.contentHeight - layout.legendDst!.bottom,
          closeTo(WarshPageGeometry.padShownFrac * pageW, 2));
      // الآيات مكبَّرة تناسبيًا فوق حجم مصدرها (شريطها
      // أضيق) وتملأ الارتفاع الداخلي تقريبًا.
      expect(layout.versesDst.width,
          greaterThan(layout.versesSrc.width * 1.1));
      expect(layout.versesDst.height / layout.versesSrc.height,
          closeTo(layout.versesDst.width / layout.versesSrc.width, 0.001));
      expect(layout.legendDst!.top,
          greaterThanOrEqualTo(layout.versesDst.bottom));
      expect(pageW / layout.contentWidth, greaterThan(1.2));
    });

    test('العائلة العارية: اللوحة نفسها وبداية آيات موحَّدة',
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
      // صف الترويسة محجوز رغم غيابها: الآيات تبدأ حيث
      // تبدأ آيات المصاحف المؤطَّرة (هامش + صف + فجوة).
      const pad = WarshPageGeometry.padShownFrac * pageW;
      expect(layout.versesDst.left, closeTo(pad, 2));
      expect(layout.versesDst.top, greaterThan(pad + 50));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      expect(pageW / layout.contentWidth, greaterThan(1.2));
    });

    test('تدقيق هندسي: 21 مصحفًا × أنواع صفحات × الحالتين',
        () {
      // أنواع صفحات ممثلة من تدقيق 604×21: صفحة كاملة،
      // قصيرة (فاتحة/أول بقرة)، وآيات نازلة لأسفل الصفحة.
      const pageTypes = <(double, double)>[
        (0.14, 0.81), // كاملة
        (0.33, 0.62), // قصيرة منزاحة لأسفل في المصدر
        (0.16, 0.86), // آيات نازلة (عارية)
        (0.27, 0.72), // بداية منخفضة (آل عمران حفص)
      ];
      const pageW = 2048;
      const pageH = 2897;
      final canvas = canonicalCanvasSize(pageW);
      var audited = 0;
      for (final book in _allBooks) {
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
            // منطقة الآيات لا تقل عن الشريط المحجَّم تناسبيًا
            // (الأسطر توزَّع فيها، الحروف لا تُمدَّد).
            expect(
                layout.versesDst.height,
                greaterThanOrEqualTo(layout.versesSrc.height *
                        layout.versesDst.width /
                        layout.versesSrc.width -
                    1),
                reason: book);
            // بداية الآيات موحَّدة تقريبًا (عامل التحجيم
            // وحده يحرّكها بضعة بكسلات بين العائلات).
            expect(layout.versesDst.top,
                inInclusiveRange(120, 230),
                reason: '$book shown=$shown');
            if (!shown) {
              // مغلقة: لا صندوق أصلًا في أي مصحف.
              expect(layout.legendDst, isNull, reason: book);
              expect(layout.legendBoxDst, isNull, reason: book);
              expect(layout.showLegend, isFalse, reason: book);
            } else if (profile.hasLegend ||
                profile.occasionalLegend) {
              expect(layout.legendDst, isNotNull, reason: book);
              // مثبت أسفل بهامش واحد، وتحت الآيات.
              expect(
                  layout.contentHeight - layout.legendDst!.bottom,
                  closeTo(
                      WarshPageGeometry.padShownFrac * pageW, 2),
                  reason: book);
              expect(layout.legendDst!.top,
                  greaterThanOrEqualTo(layout.versesDst.bottom - 1),
                  reason: book);
            }
          }
        }
      }
      expect(audited, 21 * pageTypes.length * 2);
    });
  });

  group('v2.8: أبيض فقط وإخفاء فعلي للكلمات المفتاحية', () {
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

    test('ذاكرة الصفحات v4 بلا لون في المفتاح', () {
      expect(PageDiskCache.cacheVersion, 'v4');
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
      // الآيات في موضعها الموحَّد أعلى اللوحة، لا منزاحة
      // لأسفل كما في المصدر.
      expect(layout.versesDst.top, lessThan(90));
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

      Future<int> bottomInk(bool shown) async {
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
        var ink = 0;
        // خطّا الصندوق الرماديان الطويلان أسفل اللوحة فقط
        // (الآيات الموزعة قد تنزل هنا عند الإغلاق).
        for (var y = (image.height * 0.88).round();
            y < image.height - 45;
            y++) {
          var rowGray = 0;
          for (var x = 20; x < image.width - 20; x++) {
            final i = (y * image.width + x) * 4;
            if ((rgba[i] - rgba[i + 1]).abs() < 18 &&
                (rgba[i + 1] - rgba[i + 2]).abs() < 18 &&
                rgba[i] > 130 &&
                rgba[i] < 210) {
              rowGray++;
            }
          }
          if (rowGray > image.width * 0.6) ink++;
        }
        image.dispose();
        return ink;
      }

      expect(await bottomInk(false), lessThan(2),
          reason: 'الصندوق ظاهر رغم إغلاق الكلمات المفتاحية');
      expect(await bottomInk(true), greaterThan(0),
          reason: 'الصندوق غائب رغم فتح الكلمات المفتاحية');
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
    test('إطار أسود منحني، بلا أخضر، وكلمات مفتاحية بخطّين مزدوجين',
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

      // الإطار الأسود منحني الزوايا: الركن أبيض (الانحناء)،
      // ووسط الحواف أسود على بُعد نحو 7 بكسلات، وداخله
      // وخارجه أبيض (لا شريط إطار مزخرف عريض).
      expect(lum(2, 2), greaterThan(240), reason: 'الركن منحني');
      expect(lum(w ~/ 2, 2), greaterThan(240));
      expect(lum(w ~/ 2, 7), lessThan(40), reason: 'الحد الأعلى أسود');
      expect(lum(w ~/ 2, 20), greaterThan(240));
      expect(lum(7, h ~/ 2), lessThan(40), reason: 'الحد الأيسر أسود');
      expect(lum(w - 8, h ~/ 2), lessThan(40),
          reason: 'الحد الأيمن أسود');
      expect(lum(w ~/ 2, h - 8), lessThan(40),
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

      // الكلمات المفتاحية بخطّين مزدوجين: على العمود الأوسط
      // خط خارجي على حدّ الصندوق وخط داخلي بداخله بفاصل
      // أبيض بينهما، أعلى الصندوق وأسفله على السواء.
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
      // الأعلى: خارجي، فاصل أبيض، داخلي (الفاصل نحو 9).
      expect(lum(cx, box.top.round()), lessThan(60),
          reason: 'الخط الخارجي الأعلى');
      expect(lum(cx, box.top.round() + 5), greaterThan(200),
          reason: 'الفاصل بين الخطين');
      expect(lum(cx, box.top.round() + 9), lessThan(60),
          reason: 'الخط الداخلي الأعلى');
      // الأسفل: داخلي، فاصل أبيض، خارجي.
      expect(lum(cx, box.bottom.round() - 9), lessThan(60),
          reason: 'الخط الداخلي الأسفل');
      expect(lum(cx, box.bottom.round() - 5), greaterThan(200),
          reason: 'الفاصل بين الخطين أسفل');
      expect(lum(cx, box.bottom.round()), lessThan(60),
          reason: 'الخط الخارجي الأسفل');
      // وتحت الصندوق الهامش المتساوي فقط: لا سطر إسلام ويب
      // (العمود الأوسط أبيض من أسفل الصندوق حتى الإطار).
      for (var y = box.bottom.round() + 6; y < h - 12; y++) {
        expect(lum(cx, y), greaterThan(200),
            reason: 'لا سطر تحت الصندوق عند y=$y');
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
        // اللوحة الموحَّدة عند إدخال 1439: 1165×2119 في
        // الصفحات العشرين كلها بلا استثناء.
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
      // اللوحة الموحَّدة عند إدخال 2481: 2009×3652
      // (كسب عرض ~1.24).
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
      final legend = detectLegendBounds(
          smallData!.buffer.asUint8List(), small.width, small.height);
      small.dispose();
      final layout = computeEnlargedLayout(
        pageWidth: inImage.width,
        pageHeight: inImage.height,
        legend: legend,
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
      expect(outGx / inGx, greaterThan(0.95),
          reason: 'حدة الآيات هبطت: النسخ ليس 1:1 حادًا');
      // حدّ أعلى سخي في بيئة الاختبار (JIT)؛ على الهاتف
      // (AOT) أسرع. الغرض كشف التدهور لا قياس الهاتف.
      expect(stopwatch.elapsedMilliseconds, lessThan(15000));
      inImage.dispose();
      outImage.dispose();
    }, timeout: const Timeout(Duration(minutes: 5)));
  });
}
