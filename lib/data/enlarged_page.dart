// إعادة صياغة صفحة مصحف ورش بخط أكبر (تجريبي — الجزء 18).
//
// خطوات العمل على صورة الصفحة المصيَّرة:
//  1) كشف موضع صندوق الألوان (التجويد) وسطر إسلام ويب في كل صفحة
//     على حدة (موضعهما يتبع نهاية النص لا موضعًا ثابتًا).
//  2) قصّ ثلاثة أشرطة: الآيات (من أعلى الإطار إلى الصندوق)،
//     والصندوق نفسه، وسطر إسلام ويب — ثم تكديسها رأسيًا مع
//     فراغات بيضاء واضحة بين النص والإطار.
//  3) تركيب الإطار الأخضر المزخرف (أصل مستقل) فوق المحتوى.
// النتيجة صورة PNG بنفس صفحة المصحف كاملة، ونص أكبر بوضوح.
//
// كل الأبعاد كسور من حجم الصفحة، فتعمل مع أي دقة تصيير.
// عند أي فشل يعيد `enlargeWarshPage` قيمة null فيستخدم القارئ
// الصورة الأصلية كما هي.

import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// حدود صندوق الألوان وسطر إسلام ويب، ككسور من ارتفاع الصفحة.
class LegendBounds {
  const LegendBounds({
    required this.top,
    required this.bottom,
    required this.creditBottom,
  });

  /// أعلى حدّ صندوق الألوان.
  final double top;

  /// أسفل حدّ صندوق الألوان.
  final double bottom;

  /// أسفل سطر إسلام ويب (www.islamweb.net).
  final double creditBottom;
}

/// هندسة صفحة ورش (قيسَت على المصحف نفسه، والتحقق عليها في
/// `test/enlarged_page_test.dart`):
///
/// - شريط الآيات: x ‏0.141–0.922‏، من y ‏0.057‏ إلى أعلى الصندوق.
/// - شريط الصندوق: x ‏0.068–0.926‏ (الصندوق نفسه فقط، دون
///   الإطار الأخضر الذي يلامسه من الجانبين).
/// - الإطار الأخضر: مستطيله الخارجي x ‏0.040–0.958‏، y ‏0.028–0.971‏.
class WarshPageGeometry {
  static const double stripX0 = 0.141;
  static const double stripX1 = 0.922;
  static const double stripTop = 0.057;
  static const double legendX0 = 0.068;
  static const double legendX1 = 0.926;

  /// الهوامش البيضاء ككسور من عرض شريط الآيات — الفاصل الواضح
  /// بين النص والإطار الذي طلبه يوسف (بعد أن كانت الكلمات تلامس
  /// الإطار في التجربة الأولى). الجانبان أهم من آخر بضعة بالمئة
  /// من التكبير، فهما أكبر قليلًا من الحد الأدنى.
  static const double padSideFrac = 55 / 970;
  static const double padTopFrac = 55 / 970;
  static const double padBottomFrac = 100 / 970;
  static const double gapFrac = 24 / 970;

  /// عرض تصيير صفحات الجزء 18 المكبَّرة (أعلى من 1080 المعتاد
  /// ليبقى الخط حادًا بعد التكبير).
  static const double enlargedRenderWidth = 1440;
}

/// تخطيط الصفحة المكبَّرة المحسوب من أبعاد الصفحة وحدود الصندوق.
class EnlargedLayout {
  const EnlargedLayout({
    required this.contentWidth,
    required this.contentHeight,
    required this.versesSrc,
    required this.versesDst,
    required this.legendSrc,
    required this.legendDst,
    required this.creditSrc,
    required this.creditDst,
  });

  final int contentWidth;
  final int contentHeight;
  final ui.Rect versesSrc;
  final ui.Rect versesDst;
  final ui.Rect legendSrc;
  final ui.Rect legendDst;
  final ui.Rect creditSrc;
  final ui.Rect creditDst;
}

/// يحسب تخطيط الصفحة المكبَّرة من أبعاد الصفحة وحدود الصندوق.
/// دالة صرفة (بلا دخول/خروج) لتُختبَر وحدها.
EnlargedLayout computeEnlargedLayout({
  required int pageWidth,
  required int pageHeight,
  required LegendBounds legend,
}) {
  final stripW = (WarshPageGeometry.stripX1 - WarshPageGeometry.stripX0) *
      pageWidth;
  final padSide = WarshPageGeometry.padSideFrac * stripW;
  final padTop = WarshPageGeometry.padTopFrac * stripW;
  final padBottom = WarshPageGeometry.padBottomFrac * stripW;
  final gap = WarshPageGeometry.gapFrac * stripW;

  final versesSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.stripX0 * pageWidth,
    WarshPageGeometry.stripTop * pageHeight,
    stripW,
    (legend.top - 0.002 - WarshPageGeometry.stripTop) * pageHeight,
  );
  final legendSrcW =
      (WarshPageGeometry.legendX1 - WarshPageGeometry.legendX0) * pageWidth;
  final legendSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.legendX0 * pageWidth,
    (legend.top - 0.002) * pageHeight,
    legendSrcW,
    (legend.bottom + 0.002 - (legend.top - 0.002)) * pageHeight,
  );
  final legendH = legendSrc.height * stripW / legendSrc.width;
  final creditSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.stripX0 * pageWidth,
    (legend.bottom + 0.002) * pageHeight,
    stripW,
    (legend.creditBottom + 0.004 - (legend.bottom + 0.002)) * pageHeight,
  );

  final contentWidth = (stripW + 2 * padSide).round();
  final contentHeight = (padTop +
          versesSrc.height +
          gap +
          legendH +
          gap +
          creditSrc.height +
          padBottom)
      .round();

  var y = padTop;
  final versesDst = ui.Rect.fromLTWH(
      padSide, y, stripW, versesSrc.height);
  y += versesSrc.height + gap;
  final legendDst = ui.Rect.fromLTWH(padSide, y, stripW, legendH);
  y += legendH + gap;
  final creditDst = ui.Rect.fromLTWH(
      padSide, y, stripW, creditSrc.height);

  return EnlargedLayout(
    contentWidth: contentWidth,
    contentHeight: contentHeight,
    versesSrc: versesSrc,
    versesDst: versesDst,
    legendSrc: legendSrc,
    legendDst: legendDst,
    creditSrc: creditSrc,
    creditDst: creditDst,
  );
}

/// يكشف موضع صندوق الألوان وسطر إسلام ويب في نسخة مصغّرة من
/// الصفحة (بكسلات RGBA خام، صفًا بعد صف).
///
/// صندوق الألوان مستطيل رمادي رفيع الحواف يمتد على معظم عرض
/// الصفحة؛ حدّاه الأفقيان (الأعلى والأسفل) صفّان فيهما بكسلات
/// رمادية كثيرة. يُبحث عنهما في الثلث الأسفل من الصفحة.
/// سطر إسلام ويب تحته مباشرة (نص أزرق/أسود).
/// عند عدم العثور عليهما يُرجَع الموضع القالبي المقيس
/// (0.833 / 0.919 / 0.952) فلا تفشل الصفحة أبدًا.
LegendBounds detectLegendBounds(
    Uint8List rgba, int width, int height) {
  const fallback = LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.952);
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return fallback;
  }

  bool isGray(int r, int g, int b) =>
      (r - g).abs() < 18 && (g - b).abs() < 18 && r > 105 && r < 220;
  bool isGreen(int r, int g, int b) =>
      g > 70 && (g - r) > 30 && (g - b) > 30;
  bool isDark(int r, int g, int b) => r < 150 && g < 150 && b < 150;
  bool isBlue(int r, int g, int b) =>
      b > 120 && (b - r) > 60 && (b - g) > 40;

  final y0 = (height * 0.60).round();
  final y1 = (height * 0.97).round();
  final threshold = (width * 0.35).round();

  int? top;
  int? bottom;
  for (var y = y0; y < y1; y++) {
    var grayCount = 0;
    var base = y * width * 4;
    for (var x = 0; x < width; x++) {
      final r = rgba[base];
      final g = rgba[base + 1];
      final b = rgba[base + 2];
      if (isGray(r, g, b)) grayCount++;
      base += 4;
    }
    if (grayCount <= threshold) continue;
    top ??= y;
    if (y - top > (height * 0.03).round()) bottom = y;
  }
  if (top == null) return fallback;
  bottom ??= top;
  if (bottom <= top) return fallback;

  // سطر إسلام ويب: آخر صف تحته فيه نص داكن أو أزرق (دون الأخضر).
  var creditRow = -1;
  final creditEnd = (height * 0.96).round();
  for (var y = bottom + 1; y < creditEnd; y++) {
    var base = y * width * 4;
    var found = false;
    for (var x = 0; x < width; x++) {
      final r = rgba[base];
      final g = rgba[base + 1];
      final b = rgba[base + 2];
      if ((isDark(r, g, b) || isBlue(r, g, b)) && !isGreen(r, g, b)) {
        found = true;
        break;
      }
      base += 4;
    }
    if (found) creditRow = y;
  }
  final creditBottom = creditRow < 0
      ? bottom / height + 0.033
      : creditRow / height + 0.004;

  final result = LegendBounds(
    top: top / height,
    bottom: bottom / height,
    creditBottom: creditBottom,
  );
  if (result.top <= 0.05 ||
      result.bottom <= result.top ||
      result.creditBottom <= result.bottom ||
      result.creditBottom > 0.97) {
    return fallback;
  }
  return result;
}

/// يفكّ ترميز أي صورة (JPEG/PNG) إلى [ui.Image].
Future<ui.Image> decodeUiImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

ui.Image? _cachedRingImage;

/// صورة الإطار الأخضر (أصل `assets/warsh-frame-ring.png`)،
/// تُحمَّل وتُفكّ مرة واحدة وتُعاد لكل الصفحات.
Future<ui.Image> loadWarshRingImage() async {
  final cached = _cachedRingImage;
  if (cached != null) return cached;
  final data = await rootBundle.load('assets/warsh-frame-ring.png');
  final image = await decodeUiImage(data.buffer.asUint8List());
  _cachedRingImage = image;
  return image;
}

/// يعيد صياغة صورة صفحة ورش (JPEG) بخط أكبر، أو null عند أي
/// فشل (فيستخدم القارئ الصورة الأصلية).
Future<Uint8List?> enlargeWarshPage(
    Uint8List jpegBytes, ui.Image ringImage) async {
  ui.Image? full;
  ui.Image? small;
  ui.Image? out;
  ui.Picture? picture;
  try {
    full = await decodeUiImage(jpegBytes);
    final pageW = full.width;
    final pageH = full.height;
    if (pageW <= 0 || pageH <= 0) return null;

    // نسخة مصغّرة للكشف عن موضع الصندوق.
    final smallCodec =
        await ui.instantiateImageCodec(jpegBytes, targetWidth: 720);
    final smallFrame = await smallCodec.getNextFrame();
    small = smallFrame.image;
    final rgba = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (rgba == null) return null;
    final legend = detectLegendBounds(
        rgba.buffer.asUint8List(), small.width, small.height);

    final layout = computeEnlargedLayout(
      pageWidth: pageW,
      pageHeight: pageH,
      legend: legend,
    );
    if (layout.contentWidth <= 0 || layout.contentHeight <= 0) return null;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    final paint = ui.Paint();
    canvas.drawImageRect(full, layout.versesSrc, layout.versesDst, paint);
    canvas.drawImageRect(full, layout.legendSrc, layout.legendDst, paint);
    canvas.drawImageRect(full, layout.creditSrc, layout.creditDst, paint);
    canvas.drawImageRect(
      ringImage,
      ui.Rect.fromLTWH(
          0, 0, ringImage.width.toDouble(), ringImage.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      paint,
    );
    picture = recorder.endRecording();
    out = await picture.toImage(
        layout.contentWidth, layout.contentHeight);
    final bytes =
        await out.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  } catch (_) {
    return null;
  } finally {
    full?.dispose();
    small?.dispose();
    out?.dispose();
    picture?.dispose();
  }
}
