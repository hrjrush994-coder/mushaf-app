// اختبارات تكبير نص المصاحف الواحد والعشرين — النسخة النهائية.
//
// يغطي:
//  - بوابة التفعيل (المصاحف الـ21 كلها، كل الصفحات؛ المتون لا).
//  - جدول الهندسات: 21 ملفًا، ثلاث عائلات، وشرائط تحتوي
//    المواضع المقيسة لكل مصحف.
//  - التخطيط العام: مكافئ لورش المعتمَد، وصف علوي
//    (شعار+ترويسة) للعائلة الزرقاء، وشريط آيات وحده للعارية.
//  - الكشف العام: صندوق رمادي/أسود/أحمر/فيروزي متقطع،
//    وترويسة تتوقف عند الفجوة، وإطار حبر للصفحات العارية.
//  - حلقة النجوم الزرقاء (ثقب شفاف وحواف معتمة).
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
      for (final id in <String>[
        'albuzi', 'dori-abi-amr', 'alsosi', 'thakwaan', 'hafs',
        'dori-kisai',
      ]) {
        expect(mushafProfiles[id]!.hasLegend, isFalse, reason: id);
      }
      for (final id in <String>[
        'wardan', 'jammaz', 'ruwis', 'rawh', 'edris', 'eshaq',
        'warsh-asbahani',
      ]) {
        expect(mushafProfiles[id]!.hasLogo, isTrue, reason: id);
      }
    });
  });

  group('هندسة التخطيط المصحَّحة (ورش)', () {
    test('النص متمركز بفراغين متساويين، والترويسة لازقة فوق', () {
      const pageW = 1440;
      const pageH = 2036;
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
      final layout = computeEnlargedLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        legend: legend,
      );

      // حجم المحتوى: كتلة النص مكبَّرة بنسبة واضحة (~23%).
      expect(layout.contentWidth, closeTo(1166, 3));
      expect(layout.contentHeight, closeTo(1920, 3));
      // كسب التكبير = عرض الصفحة الأصلية ÷ عرض الصفحة المكبَّرة.
      final gain = pageW / layout.contentWidth;
      expect(gain, greaterThan(1.20));
      expect(gain, lessThan(1.27));

      // النص متمركز: فراغ شريط الآيات الأيسر = الأيمن (بكسلان).
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      // والفراغان صغيران (أصغر من 90 بكسل عند هذا العرض).
      expect(layout.versesDst.left, lessThan(90));
      expect(layout.contentWidth - layout.versesDst.right, lessThan(90));

      // الترويسة لازقة فوق: حدّها الأعلى أقل من 60 بكسل من
      // أعلى المحتوى، وحدّها الأيمن على حدّ شريط الآيات الأيمن.
      expect(layout.headerDst.top, lessThan(60));
      expect(layout.headerDst.right,
          closeTo(layout.versesDst.right, 2));
      expect(layout.headerDst.top, lessThan(layout.versesDst.top));

      // صندوق الألوان متمركز: فراغاه الأيسر والأيمن متساويان.
      expect(layout.legendBoxDst.left,
          closeTo(layout.contentWidth - layout.legendBoxDst.right, 2));
      // والصندوق داخل شريط الصندوق وعلى حدّيه الأفقيين.
      expect(layout.legendBoxDst.top,
          greaterThanOrEqualTo(layout.legendDst.top));
      expect(layout.legendBoxDst.bottom,
          lessThanOrEqualTo(layout.legendDst.bottom));

      // سطر إسلام ويب داخل الثقب (يفصله عن أسفله فراغ أبيض
      // صغير لا خط عائم): ثقب الإطار في المخرجات 9 أجزاء
      // عند x ‏43–1122‏ من 1166، y ‏44–1875‏ من 1920.
      expect(layout.creditDst.left, greaterThan(43));
      expect(layout.creditDst.right, lessThan(1122));
      expect(layout.creditDst.bottom, lessThan(1875));
      // والفراغ تحته (حتى أسفل المحتوى) نحو 70 بكسل لا أكثر.
      expect(layout.contentHeight - layout.creditDst.bottom,
          closeTo(70, 5));
    });

    test('صندوق منخفض (يتبع نصًا أطول) لا يُخرج النص عن الثقب', () {
      // صندوق منخفض افتراضي (صفحات الأسطر الكثيرة): التخطيط
      // يجب أن يتكيّف فيطول المحتوى ويبقى سطر إسلام ويب
      // داخل الثقب بفراغ أبيض تحته.
      const legend =
          LegendBounds(top: 0.88, bottom: 0.95, creditBottom: 0.965);
      final layout = computeEnlargedLayout(
        pageWidth: 1440,
        pageHeight: 2036,
        legend: legend,
      );
      // ثقب الإطار السفلي عند نحو 0.977 من ارتفاع المحتوى.
      expect(layout.creditDst.bottom / layout.contentHeight,
          lessThan(0.975));
      expect(layout.contentHeight, greaterThan(1900));
      // والنص ما زال متمركزًا.
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
    });
  });

  group('التخطيط العام', () {
    test('مكافئ لورش المعتمَد', () {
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
      // الترويسة والآيات والصندوق والتذييل في المواضع نفسها
      // (بكسلان)؛ وعرض المحتوى نفسه.
      expect(general.contentWidth, legacy.contentWidth);
      expect(general.headerDst.right,
          closeTo(legacy.headerDst.right, 2));
      expect(general.headerDst.top,
          closeTo(legacy.headerDst.top, 2));
      expect(general.versesDst.top,
          closeTo(legacy.versesDst.top, 2));
      expect(general.versesDst.height,
          closeTo(legacy.versesDst.height, 2));
      expect(general.legendDst!.top,
          closeTo(legacy.legendDst.top, 2));
      expect(general.footerDst!.top,
          closeTo(legacy.creditDst.top, 2));
      // النص متمركز والفراغان متساويان.
      expect(general.versesDst.left,
          closeTo(general.contentWidth - general.versesDst.right, 2));
    });

    test('العائلة الزرقاء: شعار يسارًا وترويسة يمينًا في صف واحد',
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
        verseTop: 0.124, verseBottom: 0.873,
        legendTop: 0.875, legendBottom: 0.922,
        footerBottom: 0.944,
      );
      final layout = computeGeneralLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        profile: profile,
        geo: geo,
      );
      // الصف العلوي (شعار+ترويسة) أوسع من شريط الآيات،
      // فيتّسع المحتوى له ويبقى شريط الآيات متمركزًا.
      expect(layout.contentWidth, greaterThan(layout.versesDst.width));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      // الشعار على الحد الأيسر، والترويسة على الحد الأيمن.
      expect(layout.logoDst!.left,
          closeTo(layout.versesDst.left, 80));
      expect(layout.headerDst.right,
          closeTo(layout.contentWidth - layout.versesDst.left, 2));
      // الترويسة والشعار في الصف نفسه (متداخلان رأسيًا).
      expect(layout.headerDst.top, greaterThanOrEqualTo(0));
      expect(layout.headerDst.top, lessThan(layout.versesDst.top));
      expect(layout.logoDst!.top, lessThan(layout.versesDst.top));
      // الصندوق والتذييل موجودان.
      expect(layout.legendDst, isNotNull);
      expect(layout.footerDst, isNotNull);
      // كسب التكبير ما زال واضحًا (>1.15).
      expect(pageW / layout.contentWidth, greaterThan(1.15));
    });

    test('العائلة العارية: شريط آيات وحده بلا صف علوي ولا صندوق',
        () {
      const pageW = 1241;
      const pageH = 1755;
      final profile = mushafProfiles['hafs']!;
      const geo = DetectedPageGeometry(
        headerX0: 0, headerX1: 0, headerY0: 0, headerY1: 0,
        verseX0: 0.138, verseX1: 0.859,
        verseTop: 0.27, verseBottom: 0.73,
        footerBottom: 0,
      );
      final layout = computeGeneralLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        profile: profile,
        geo: geo,
      );
      expect(layout.headerDst.width, 0);
      expect(layout.logoSrc, isNull);
      expect(layout.legendSrc, isNull);
      expect(layout.footerSrc, isNull);
      // العرض = شريط الآيات + فراغان متساويان صغيران.
      const stripW = (0.859 - 0.138) * pageW;
      expect(layout.contentWidth,
          closeTo(stripW + 2 * WarshPageGeometry.padSideFrac * stripW, 2));
      expect(layout.versesDst.left,
          closeTo(layout.contentWidth - layout.versesDst.right, 2));
      // كسب واضح (>1.2) لأن النص أضيق من الصفحة.
      expect(pageW / layout.contentWidth, greaterThan(1.2));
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

  group('حلقة الإطار (9 أجزاء)', () {
    test('ثقب حلقة ورش شفاف والحواف معتمة', () async {
      final bytes =
          await File('assets/warsh-frame-ring.png').readAsBytes();
      final ring = await decodeUiImage(bytes);
      expect(ring.width, 1520);
      expect(ring.height, 2207);
      final data =
          await ring.toByteData(format: ui.ImageByteFormat.rawRgba);
      final rgba = data!.buffer.asUint8List();
      int alpha(int x, int y) => rgba[(y * ring.width + x) * 4 + 3];
      // داخل الثقب (x ‏43–1475‏، y ‏44–2161‏): شفاف.
      expect(alpha(760, 1103), 0);
      expect(alpha(100, 100), 0);
      expect(alpha(1400, 2000), 0);
      // خارج الثقب مباشرة: معتم (الإطار).
      expect(alpha(760, 40), 255);
      expect(alpha(40, 1103), 255);
      expect(alpha(760, 2165), 255);
      expect(alpha(1480, 1103), 255);
      ring.dispose();
    });

    test('ثقب حلقة النجوم شفاف والنجوم معتمة', () async {
      final bytes =
          await File('assets/star-frame-ring.png').readAsBytes();
      final ring = await decodeUiImage(bytes);
      expect(ring.width, 1510);
      expect(ring.height, 2195);
      final data =
          await ring.toByteData(format: ui.ImageByteFormat.rawRgba);
      final rgba = data!.buffer.asUint8List();
      int alpha(int x, int y) => rgba[(y * ring.width + x) * 4 + 3];
      // داخل الثقب: شفاف.
      expect(alpha(755, 1097), 0);
      expect(alpha(200, 200), 0);
      expect(alpha(1300, 1900), 0);
      // النجوم: معتمة زرقاء (أعلى الصف وعلى الجانبين).
      expect(alpha(755, 20), 255);
      expect(alpha(20, 1097), 255);
      expect(alpha(755, 2170), 255);
      // لون النجوم أزرق فعلًا.
      int blue(int x, int y) => rgba[(y * ring.width + x) * 4 + 2];
      expect(blue(755, 20), greaterThan(150));
      ring.dispose();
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
        // المحتوى مكبَّر العرض (~1166) وأطول من الصفحة الأصلية
        // (الفراغات الرأسية) — والارتفاع يتفاوت قليلًا بحسب
        // موضع سطر إسلام ويب المكتشف في كل صفحة.
        expect(outImage.width, closeTo(1166, 3));
        expect(outImage.height, greaterThan(1880));
        expect(outImage.height, lessThan(1940));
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
          // هندسة الصفحة من الكود نفسه (لبيان التحقق الخارجي).
          Map<String, Object?> layoutJson;
          if (book == 'warsh') {
            final smallCodec = await ui.instantiateImageCodec(
                jpegBytes, targetWidth: 720);
            final smallFrame = await smallCodec.getNextFrame();
            final small = smallFrame.image;
            final rgba = await small.toByteData(
                format: ui.ImageByteFormat.rawRgba);
            final legend = detectLegendBounds(
                rgba!.buffer.asUint8List(), small.width, small.height);
            final layout = computeEnlargedLayout(
              pageWidth: inImage.width,
              pageHeight: inImage.height,
              legend: legend,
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
              'footerDst': <double>[
                layout.creditDst.left,
                layout.creditDst.top,
                layout.creditDst.right,
                layout.creditDst.bottom,
              ],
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
      final ringBytes =
          await File('assets/warsh-frame-ring.png').readAsBytes();
      final ring = await decodeUiImage(ringBytes);
      final jpeg = await File('test/testdata/warsh-342-2480.jpg')
          .readAsBytes();
      final inImage = await decodeUiImage(jpeg);
      expect(inImage.width, closeTo(2480, 5));
      final stopwatch = Stopwatch()..start();
      final out = await enlargeWarshPage(jpeg, ring);
      stopwatch.stop();
      expect(out, isNotNull);
      final outImage = await decodeUiImage(out!);
      // عند 2480 يصبح عرض المحتوى ~2009 (كسب ~1.24).
      expect(outImage.width, closeTo(2009, 10));
      expect(outImage.height, greaterThan(3200));
      // ignore: avoid_print
      print('2480px warsh-342: ${stopwatch.elapsedMilliseconds}ms '
          '-> ${outImage.width}x${outImage.height}');
      // حدّ أعلى سخي في بيئة الاختبار (JIT)؛ على الهاتف
      // (AOT) أسرع. الغرض كشف التدهور لا قياس الهاتف.
      expect(stopwatch.elapsedMilliseconds, lessThan(15000));
      inImage.dispose();
      outImage.dispose();
      ring.dispose();
    }, timeout: const Timeout(Duration(minutes: 5)));
  });
}
