// اختبارات تكبير نص مصحف ورش — الجزء 18 (تجريبي).
//
// يغطي:
//  - بوابة التفعيل (ورس فقط، صفحات 342–361 فقط) وتخزين الخيار.
//  - هندسة التخطيط: النص داخل ثقب الإطار الأخضر بفراغ أبيض واضح.
//  - كشف صندوق الألوان على صورة صناعية.
//  - خط الأنابيب كاملًا على صفحات حقيقية من الجزء 18
//    (342 صفحة بداية سورة وبداية جزء، 350 وسط الجزء،
//    352 صفحة 11 سطرًا بفراغ كبير) — يكتب المخرجات في
//    `test/testdata/out/` للمراجعة البصرية.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/enlarged_page.dart';
import 'package:mushaf/data/enlarged_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('بوابة التفعيل', () {
    test('ورس، الجزء 18 فقط', () {
      expect(isEnlargedPage('warsh', 342), isTrue);
      expect(isEnlargedPage('warsh', 350), isTrue);
      expect(isEnlargedPage('warsh', 361), isTrue);
      expect(isEnlargedPage('warsh', 341), isFalse);
      expect(isEnlargedPage('warsh', 362), isFalse);
      expect(isEnlargedPage('warsh', 1), isFalse);
      expect(isEnlargedPage('warsh', 604), isFalse);
      expect(isEnlargedPage('hafs', 350), isFalse);
      expect(isEnlargedPage('qaloon', 342), isFalse);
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

  group('هندسة التخطيط', () {
    test('النص داخل ثقب الإطار بفراغ واضح من كل الجهات', () {
      const pageW = 1440;
      const pageH = 2036;
      const legend =
          LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.939);
      final layout = computeEnlargedLayout(
        pageWidth: pageW,
        pageHeight: pageH,
        legend: legend,
      );

      // حجم المحتوى: كتلة النص مكبَّرة بنسبة واضحة (~15%).
      expect(layout.contentWidth, greaterThan(pageW * 0.8));
      expect(layout.contentWidth, lessThan(pageW));
      // كسب التكبير = عرض الصفحة الأصلية ÷ عرض الصفحة المكبَّرة
      // (النص يُنسخ بمقياس 1:1، والصفحة المكبَّرة أضيق لأن
      // هوامشها البيضاء قُصّت): يقيس كم يكبر الخط عند عرض
      // الصفحتين بنفس عرض الشاشة.
      final gain = pageW / layout.contentWidth;
      expect(gain, greaterThan(1.10));
      expect(gain, lessThan(1.20));

      // ثقب الإطار الأخضر، ككسور من أبعاد المحتوى.
      // الإطار مقصوص على مستطيله الخارجي (x ‏0.040–0.958‏،
      // y ‏0.028–0.971‏ من الصفحة)، فالثقب نسبةً إليه هو:
      const holeX0 = (0.066 - 0.040) / (0.958 - 0.040);
      const holeX1 = (0.932 - 0.040) / (0.958 - 0.040);
      const holeY0 = (0.047 - 0.028) / (0.971 - 0.028);
      const holeY1 = (0.952 - 0.028) / (0.971 - 0.028);

      // شريط الآيات كاملًا داخل الثقب مع فراغ واضح على كل جهة.
      final verses = layout.versesDst;
      expect(verses.left / layout.contentWidth, greaterThan(holeX0 + 0.005));
      expect(verses.right / layout.contentWidth, lessThan(holeX1 - 0.005));
      expect(verses.top / layout.contentHeight, greaterThan(holeY0 + 0.005));
      // سطر إسلام ويب داخل الثقب أيضًا (يفصله عن أسفله فراغ أبيض).
      final credit = layout.creditDst;
      expect(credit.left / layout.contentWidth, greaterThan(holeX0 + 0.005));
      expect(credit.right / layout.contentWidth, lessThan(holeX1 - 0.005));
      expect(credit.bottom / layout.contentHeight, lessThan(holeY1 - 0.005));

      // الفراغ الأيمن عند رأس الصفحة (أبعد نص: 0.918) لا يقل عن 15 بكسل.
      final headerRight =
          layout.versesDst.left + (0.918 - 0.141) * pageW;
      final holeRightPx = holeX1 * layout.contentWidth;
      expect(holeRightPx - headerRight, greaterThan(15));
      // والفراغ الأيسر عند أواخر الأسطر (0.146) لا يقل عن 10 بكسل.
      final textLeft = layout.versesDst.left + (0.146 - 0.141) * pageW;
      final holeLeftPx = holeX0 * layout.contentWidth;
      expect(textLeft - holeLeftPx, greaterThan(10));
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
      const holeY1 = (0.952 - 0.028) / (0.971 - 0.028);
      expect(layout.creditDst.bottom / layout.contentHeight,
          lessThan(holeY1 - 0.005));
      expect(layout.contentHeight, greaterThan(1900));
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
      expect(bounds.creditBottom, 0.952);
    });
  });

  group('خط الأنابيب على صفحات حقيقية', () {
    test('صفحات 342 و350 و352 من الجزء 18', () async {
      final outDir = Directory('test/testdata/out');
      await outDir.create(recursive: true);
      final ringBytes =
          await File('assets/warsh-frame-ring.png').readAsBytes();
      final ring = await decodeUiImage(ringBytes);
      for (final page in <int>[342, 350, 352]) {
        final jpeg =
            await File('test/testdata/warsh-$page.jpg').readAsBytes();
        final out = await enlargeWarshPage(jpeg, ring);
        expect(out, isNotNull,
            reason: 'فشل خط الأنابيب على الصفحة $page');
        final outImage = await decodeUiImage(out!);
        // المحتوى مكبَّر العرض (~1260) وأطول قليلًا من الصفحة الأصلية
        // (الفراغات الرأسية) — وأبعاده مطابقة للتخطيط المحسوب.
        expect(outImage.width, greaterThan(1200));
        expect(outImage.width, lessThan(1440));
        expect(outImage.height, greaterThan(1900));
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
}
