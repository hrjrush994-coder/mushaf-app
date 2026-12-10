// إعادة صياغة صفحة مصحف بخط أكبر — النسخة النهائية لجميع
// المصاحف الواحد والعشرين.
//
// ثلاث عائلات (قيسَت كلها في `tools/measure/<bookId>.json`):
//  1) إطار أخضر (قالون، ورش، قنبل، هشام، شعبة، خلف، خلاد،
//     الحارث): نفس قالب ورش — إطار أخضر مزخرف وترويسة يمينًا
//     وصندوق ألوان وسطر إسلام ويب — مع اختلافات كل مصحف في
//     موضع الترويسة والصندوق وعرض شريط الآيات (شعبة أوسع،
//     والحارث ترويسته أطول، وقالون بلا صندوق أصلًا).
//  2) بلا إطار (البزي، دوري أبي عمرو، السوسي، ذكوان، حفص،
//     دوري الكسائي): صفحات نصّ عارٍ بلا إطار ولا ترويسة ولا
//     صندوق — يُكبَّر النص وحده (كشف موضع النص في كل صفحة
//     على حدة) ولا يُضاف أي إطار لم يطلبه يوسف.
//  3) إطار نجوم زرقاء (وردان، جماز، رويس، روح، إدريس،
//     إسحاق، ورش الأصبهاني): إطار نجوم زرقاء (حلقة مستقلة
//     `assets/star-frame-ring.png`)، وشعار إسلام ويب أعلى
//     اليسار في شريط الترويسة، والترويسة يمينًا وموضعها
//     الرأسي يطفو من صفحة لأخرى (كشف في كل صفحة)، وصندوق
//     ألوان بإطار متهتّر (متقطع) فيروزي، ورقم الصفحة أسفله
//     بدل سطر إسلام ويب.
//
// القاعدة الصارمة: أي صفحة لا يستطيع خط الأنابيب معالجتها
// بثقة يعيد `null` فيستخدم القارئ الصورة الأصلية كما هي —
// لا تُسلَّم صفحة مكسورة أبدًا. النص القرآني نفسه لا يُعاد
// كتابته ولا يُرسم ولا يُمسّ بأي OCR؛ الشرائط تُنسخ 1:1 من
// الصورة المصيَّرة الأصلية ثم تُقوَّى ألوان التجويد فيها فقط.
//
// كل الأبعاد كسور من حجم الصفحة، فتعمل مع أي دقة تصيير.
// هندسة ورش (`WarshPageGeometry` و`enlargeWarshPage` و
// `computeEnlargedLayout`) محفوظة كما اعتمدها يوسف في
// الجزء 18 (فراغان 80/80، الترويسة لازقة فوق، الصندوق
// متمركز، سطر إسلام ويب قريب) — مسار ورش لا يمرّ بالكشف
// العام إطلاقًا.

import 'dart:async';
import 'dart:math' as math;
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
/// - الترويسة «المصحف الشريف برواية ورش عن نافع»:
///   x ‏0.632–0.919‏، y ‏0.088–0.111‏ — ثابتة في كل الصفحات.
/// - شريط الآيات: x ‏0.138–0.859‏ (النص نفسه ‏0.149–0.849‏
///   بهامش 0.008 من كل جهة)، من y ‏0.114‏ (تحت الترويسة)
///   إلى أعلى الصندوق.
/// - شريط الصندوق: x ‏0.068–0.926‏، والصندوق نفسه
///   x ‏0.064–0.923‏ (حدّه الأيسر يلامس الإطار الأخضر،
///   فيُعاد رسمه صراحةً في الصورة النهائية).
/// - الإطار الأخضر: مستطيله الخارجي x ‏0.040–0.958‏،
///   y ‏0.028–0.971‏؛ ثقبه x ‏0.066–0.932‏، y ‏0.047–0.952‏.
/// - صندوق الألوان ثابت في الجزء 18 كله: y ‏0.833–0.919‏
///   (قيس على صفحات 342–361 كلها)، وسطر إسلام ويب حتى 0.949.
class WarshPageGeometry {
  // الترويسة (شريط مستقل).
  static const double headerX0 = 0.620;
  static const double headerX1 = 0.930;
  static const double headerY0 = 0.084;
  static const double headerY1 = 0.114;

  // شريط الآيات (مقصوص على حدّ النص).
  static const double stripX0 = 0.138;
  static const double stripX1 = 0.859;
  static const double stripTop = 0.114;

  // شريط الصندوق.
  static const double legendX0 = 0.068;
  static const double legendX1 = 0.926;

  // إطار صندوق الألوان كما هو في المصدر (لإعادة رسمه).
  static const double boxX0 = 0.064;
  static const double boxX1 = 0.923;
  static const double boxY0 = 0.833;
  static const double boxY1 = 0.919;

  // ثقب الإطار الأخضر في أصل الحلقة (قيس على
  // `assets/warsh-frame-ring.png` ‏1520×2207‏: الثقب
  // x ‏43–1475‏، y ‏44–2161‏).
  static const double ringHoleX0 = 0.02829;
  static const double ringHoleY0 = 0.01994;
  static const double ringHoleX1 = 0.97039;
  static const double ringHoleY1 = 0.97916;

  /// الهوامش البيضاء ككسور من عرض شريط الآيات — الفاصل الواضح
  /// بين النص والإطار. الجانبان متساويان صغيران (64 بكسل عند
  /// تصيير 1440) كما طلب يوسف: اليمين مثل الشمال تمامًا.
  /// الفراغان الرأسيان أصغر (الترويسة لازقة فوق، وسطر إسلام
  /// ويب قريب من الإطار السفلي فلا يطفو خطّه وحده).
  static const double padSideFrac = 64 / 1038;
  static const double padTopFrac = 48 / 1038;
  static const double padBottomFrac = 70 / 1038;
  static const double gapHeaderVersesFrac = 12 / 1038;
  static const double gapVersesLegendFrac = 26 / 1038;
  static const double gapLegendCreditFrac = 24 / 1038;

  /// تقوية ألوان التجويد: تشبّع ×1.45 وتغميق ×0.93، للبكسلات
  /// التي فرق ألوانها (الكروما) أكبر من 36 فقط — فلا تُمسّ
  /// الأسود والأبيض والرمادي.
  static const double boostSaturation = 1.45;
  static const double boostDarken = 0.93;
  static const int boostMinChroma = 36;

  /// عرض تصيير الصفحات المكبَّرة (نحو 247 نقطة في البوصة على
  /// A4 — أعلى من 1440 في تجربة الجزء 18 ليبقى الخط حادًا
  /// عند التكبير بالقرص في القارئ). شرائط الآيات تُنسخ 1:1
  /// فالحدة تأتي من التصيير نفسه، لا من إعادة تحجيم.
  static const double enlargedRenderWidth = 2048;

  /// جودة JPEG لتصيير الصفحات المكبَّرة (الأصل يُفكّ ثم
  /// يُعاد إخراجه PNG، فجودة المصدر هي ما يحدّ الحدة).
  static const int enlargedJpegQuality = 95;
}

/// نوع إطار المصحف.
enum MushafFrameKind {
  /// إطار أخضر مزخرف (عائلة ورش).
  green,

  /// إطار نجوم زرقاء (وردان ومن معه).
  blueStar,

  /// بلا إطار — نصّ عارٍ.
  none,
}

/// هندسة مصحف واحد: القوالب المقيسة (تُستخدم عند فشل الكشف
/// في الصفحة) وحدود الكشف. كل الأرقام كسور من عرض الصفحة
/// أو ارتفاعها، من `tools/measure/<bookId>.json`.
class MushafProfile {
  const MushafProfile({
    required this.bookId,
    required this.frame,
    this.headerX0 = 0.60,
    this.headerX1 = 0.92,
    this.headerY0 = 0.080,
    this.headerY1 = 0.114,
    required this.verseX0,
    required this.verseX1,
    this.hasLegend = true,
    this.legendX0 = 0.068,
    this.legendX1 = 0.926,
    this.legendTop = 0.833,
    this.legendBottom = 0.919,
    this.creditBottom = 0.949,
    this.hasLogo = false,
    this.logoX0 = 0.080,
    this.logoX1 = 0.500,
    this.logoY0 = 0.047,
    this.logoY1 = 0.122,
    this.holeX0 = 0.064,
    this.holeX1 = 0.935,
    this.ringHoleX0 = WarshPageGeometry.ringHoleX0,
    this.ringHoleY0 = WarshPageGeometry.ringHoleY0,
    this.ringHoleX1 = WarshPageGeometry.ringHoleX1,
    this.ringHoleY1 = WarshPageGeometry.ringHoleY1,
    this.ringReferenceWidth = 1440,
    this.detectHeader = true,
    this.redrawLegendBox = false,
  });

  final String bookId;
  final MushafFrameKind frame;

  /// شريط الترويسة القالبي (يوسَّع بالكشف عند الحاجة).
  final double headerX0;
  final double headerX1;
  final double headerY0;
  final double headerY1;

  /// شريط الآيات القالبي (x فقط؛ y يُكتشف في كل صفحة).
  final double verseX0;
  final double verseX1;

  /// هل لهذا المصحف صندوق ألوان أصلًا (قالون: لا).
  final bool hasLegend;

  /// شريط الصندوق (x: الصندوق نفسه ± هامش لئلا يُقطع حدّه).
  final double legendX0;
  final double legendX1;

  /// موضع الصندوق القالبي وأسفل سطر إسلام ويب / رقم الصفحة.
  final double legendTop;
  final double legendBottom;
  final double creditBottom;

  /// شعار إسلام ويب أعلى اليسار (العائلة الزرقاء فقط).
  final bool hasLogo;
  final double logoX0;
  final double logoX1;
  final double logoY0;
  final double logoY1;

  /// ثقب الإطار في الصفحة (حدّ توسيع شريط الآيات).
  final double holeX0;
  final double holeX1;

  /// ثقب أصل الحلقة (للتقطيع 9 أجزاء).
  final double ringHoleX0;
  final double ringHoleY0;
  final double ringHoleX1;
  final double ringHoleY1;

  /// عرض التصيير الذي تكون عنده زوايا الحلقة بحجمها الطبيعي
  /// (ورش: 1440 كما اعتُمد؛ النجوم: 1654 وهو عرض تصيير
  /// الصفحة التي استُخرجت منها الحلقة).
  final double ringReferenceWidth;

  /// هل يُكتشف موضع الترويسة في كل صفحة (كل المصاحف عدا
  /// ورش — مساره ثابت كما اعتُمد).
  final bool detectHeader;

  /// هل يُعاد رسم إطار الصندوق صراحةً (ورش وحده: صندوقه
  /// يلامس الإطار الأخضر فيُقطع حدّه بأي قصّ).
  final bool redrawLegendBox;
}

/// ثقب حلقة النجوم الزرقاء (قيس على
/// `assets/star-frame-ring.png` ‏1510×2195‏).
class StarRingGeometry {
  static const double ringHoleX0 = 0.02384;
  static const double ringHoleY0 = 0.01777;
  static const double ringHoleX1 = 0.97483;
  static const double ringHoleY1 = 0.98451;
  static const double ringReferenceWidth = 1654;
}

/// هندسة المصاحف الواحد والعشرين. ورش هنا للمرجع فقط —
/// مساره في `enlargeWarshPage` ثابت ولا يستخدم هذا الجدول.
const Map<String, MushafProfile> mushafProfiles =
    <String, MushafProfile>{
  'qaloon': MushafProfile(
    bookId: 'qaloon',
    frame: MushafFrameKind.green,
    headerX0: 0.600, headerX1: 0.920,
    headerY0: 0.072, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
    creditBottom: 0.949,
    holeX0: 0.0645, holeX1: 0.9347,
  ),
  'warsh': MushafProfile(
    bookId: 'warsh',
    frame: MushafFrameKind.green,
    headerX0: 0.620, headerX1: 0.930,
    headerY0: 0.084, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.068, legendX1: 0.926,
    legendTop: 0.833, legendBottom: 0.919,
    creditBottom: 0.949,
    holeX0: 0.0645, holeX1: 0.9347,
    detectHeader: false,
    redrawLegendBox: true,
  ),
  'albuzi': MushafProfile(
    bookId: 'albuzi',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
  ),
  'qunbol': MushafProfile(
    bookId: 'qunbol',
    frame: MushafFrameKind.green,
    headerX0: 0.600, headerX1: 0.920,
    headerY0: 0.080, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.119, legendX1: 0.882,
    legendTop: 0.8746, legendBottom: 0.9197,
    creditBottom: 0.953,
    holeX0: 0.0645, holeX1: 0.9347,
  ),
  'dori-abi-amr': MushafProfile(
    bookId: 'dori-abi-amr',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
  ),
  'alsosi': MushafProfile(
    bookId: 'alsosi',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
  ),
  'hesham': MushafProfile(
    bookId: 'hesham',
    frame: MushafFrameKind.green,
    headerX0: 0.590, headerX1: 0.925,
    headerY0: 0.082, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.086, legendX1: 0.912,
    legendTop: 0.8769, legendBottom: 0.9134,
    creditBottom: 0.947,
    holeX0: 0.0645, holeX1: 0.9347,
  ),
  'thakwaan': MushafProfile(
    bookId: 'thakwaan',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
  ),
  'shuaba': MushafProfile(
    bookId: 'shuaba',
    frame: MushafFrameKind.green,
    headerX0: 0.615, headerX1: 0.905,
    headerY0: 0.080, headerY1: 0.114,
    verseX0: 0.129, verseX1: 0.866,
    legendX0: 0.100, legendX1: 0.892,
    legendTop: 0.853, legendBottom: 0.9009,
    creditBottom: 0.941,
    holeX0: 0.0621, holeX1: 0.9355,
  ),
  'hafs': MushafProfile(
    bookId: 'hafs',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
  ),
  'khalaf': MushafProfile(
    bookId: 'khalaf',
    frame: MushafFrameKind.green,
    headerX0: 0.595, headerX1: 0.890,
    headerY0: 0.082, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.075, legendX1: 0.923,
    legendTop: 0.8547, legendBottom: 0.9014,
    creditBottom: 0.948,
    holeX0: 0.0621, holeX1: 0.9355,
  ),
  'khallad': MushafProfile(
    bookId: 'khallad',
    frame: MushafFrameKind.green,
    headerX0: 0.590, headerX1: 0.900,
    headerY0: 0.082, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.077, legendX1: 0.926,
    legendTop: 0.8615, legendBottom: 0.9083,
    creditBottom: 0.948,
    holeX0: 0.0621, holeX1: 0.9355,
  ),
  'alhareth': MushafProfile(
    bookId: 'alhareth',
    frame: MushafFrameKind.green,
    headerX0: 0.550, headerX1: 0.910,
    headerY0: 0.078, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.091, legendX1: 0.911,
    legendTop: 0.8513, legendBottom: 0.9071,
    creditBottom: 0.948,
    holeX0: 0.0621, holeX1: 0.9355,
  ),
  'dori-kisai': MushafProfile(
    bookId: 'dori-kisai',
    frame: MushafFrameKind.none,
    verseX0: 0.150, verseX1: 0.846,
    hasLegend: false,
  ),
  'wardan': MushafProfile(
    bookId: 'wardan',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.600, headerX1: 0.810,
    headerY0: 0.082, headerY1: 0.112,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.143, legendX1: 0.852,
    legendTop: 0.875, legendBottom: 0.922,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'jammaz': MushafProfile(
    bookId: 'jammaz',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.580, headerX1: 0.810,
    headerY0: 0.096, headerY1: 0.112,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.143, legendX1: 0.852,
    legendTop: 0.875, legendBottom: 0.922,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'ruwis': MushafProfile(
    bookId: 'ruwis',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.635, headerX1: 0.830,
    headerY0: 0.098, headerY1: 0.128,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.135, legendX1: 0.870,
    legendTop: 0.868, legendBottom: 0.914,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'rawh': MushafProfile(
    bookId: 'rawh',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.625, headerX1: 0.790,
    headerY0: 0.099, headerY1: 0.112,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.166, legendX1: 0.835,
    legendTop: 0.874, legendBottom: 0.916,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'edris': MushafProfile(
    bookId: 'edris',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.610, headerX1: 0.815,
    headerY0: 0.099, headerY1: 0.127,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.137, legendX1: 0.871,
    legendTop: 0.871, legendBottom: 0.918,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'eshaq': MushafProfile(
    bookId: 'eshaq',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.610, headerX1: 0.815,
    headerY0: 0.099, headerY1: 0.127,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.137, legendX1: 0.871,
    legendTop: 0.871, legendBottom: 0.918,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0637, holeX1: 0.9347,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
  'warsh-asbahani': MushafProfile(
    bookId: 'warsh-asbahani',
    frame: MushafFrameKind.blueStar,
    headerX0: 0.585, headerX1: 0.925,
    headerY0: 0.075, headerY1: 0.106,
    verseX0: 0.192, verseX1: 0.804,
    legendX0: 0.129, legendX1: 0.862,
    legendTop: 0.870, legendBottom: 0.920,
    creditBottom: 0.948,
    hasLogo: true,
    holeX0: 0.0572, holeX1: 0.9404,
    ringHoleX0: StarRingGeometry.ringHoleX0,
    ringHoleY0: StarRingGeometry.ringHoleY0,
    ringHoleX1: StarRingGeometry.ringHoleX1,
    ringHoleY1: StarRingGeometry.ringHoleY1,
    ringReferenceWidth: StarRingGeometry.ringReferenceWidth,
  ),
};

/// هندسة مصحف بمعرّفه، أو null لغير المصاحف (المتون).
MushafProfile? mushafProfileFor(String bookId) =>
    mushafProfiles[bookId];

/// تخطيط الصفحة المكبَّرة المحسوب من أبعاد الصفحة وحدود الصندوق.
class EnlargedLayout {
  const EnlargedLayout({
    required this.contentWidth,
    required this.contentHeight,
    required this.headerSrc,
    required this.headerDst,
    required this.versesSrc,
    required this.versesDst,
    required this.legendSrc,
    required this.legendDst,
    required this.legendBoxDst,
    required this.creditSrc,
    required this.creditDst,
  });

  final int contentWidth;
  final int contentHeight;
  final ui.Rect headerSrc;
  final ui.Rect headerDst;
  final ui.Rect versesSrc;
  final ui.Rect versesDst;
  final ui.Rect legendSrc;
  final ui.Rect legendDst;

  /// إطار صندوق الألوان كما يُرسم في الصورة النهائية
  /// (متمركز على شريط الصندوق، لا على موضعه في المصدر).
  final ui.Rect legendBoxDst;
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
  final gapHdrVer = WarshPageGeometry.gapHeaderVersesFrac * stripW;
  final gapVerLeg = WarshPageGeometry.gapVersesLegendFrac * stripW;
  final gapLegCred = WarshPageGeometry.gapLegendCreditFrac * stripW;

  final headerSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.headerX0 * pageWidth,
    WarshPageGeometry.headerY0 * pageHeight,
    (WarshPageGeometry.headerX1 - WarshPageGeometry.headerX0) * pageWidth,
    (WarshPageGeometry.headerY1 - WarshPageGeometry.headerY0) * pageHeight,
  );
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
          headerSrc.height +
          gapHdrVer +
          versesSrc.height +
          gapVerLeg +
          legendH +
          gapLegCred +
          creditSrc.height +
          padBottom)
      .round();

  // الترويسة يمينًا على حدّ شريط الآيات الأيمن (لا تلامس الإطار).
  final headerDst = ui.Rect.fromLTWH(
      padSide + stripW - headerSrc.width, padTop,
      headerSrc.width, headerSrc.height);
  var y = padTop + headerSrc.height + gapHdrVer;
  final versesDst = ui.Rect.fromLTWH(
      padSide, y, stripW, versesSrc.height);
  y += versesSrc.height + gapVerLeg;
  final legendDst = ui.Rect.fromLTWH(padSide, y, stripW, legendH);
  y += legendH + gapLegCred;
  final creditDst = ui.Rect.fromLTWH(
      padSide, y, stripW, creditSrc.height);

  // إطار الصندوق متمركز على شريط الصندوق؛ حدّاه الأفقيان من
  // موضعهما في المصدر، وحدّاه الرأسيان على حدّي الشريط.
  final legendBoxDst = ui.Rect.fromLTWH(
    legendDst.left,
    legendDst.top +
        (WarshPageGeometry.boxY0 - (legend.top - 0.002)) /
            (legend.bottom + 0.002 - (legend.top - 0.002)) *
            legendH,
    stripW,
    (WarshPageGeometry.boxY1 - WarshPageGeometry.boxY0) /
            (legend.bottom + 0.002 - (legend.top - 0.002)) *
            legendH,
  );

  return EnlargedLayout(
    contentWidth: contentWidth,
    contentHeight: contentHeight,
    headerSrc: headerSrc,
    headerDst: headerDst,
    versesSrc: versesSrc,
    versesDst: versesDst,
    legendSrc: legendSrc,
    legendDst: legendDst,
    legendBoxDst: legendBoxDst,
    creditSrc: creditSrc,
    creditDst: creditDst,
  );
}

/// هندسة صفحة مكتشفة (كسور من أبعاد الصفحة) للمسار العام.
class DetectedPageGeometry {
  const DetectedPageGeometry({
    required this.headerX0,
    required this.headerX1,
    required this.headerY0,
    required this.headerY1,
    this.logoX0,
    this.logoX1,
    this.logoY0,
    this.logoY1,
    required this.verseX0,
    required this.verseX1,
    required this.verseTop,
    required this.verseBottom,
    this.legendTop,
    this.legendBottom,
    required this.footerBottom,
  });

  /// الترويسة (أو الشعار+الترويسة معًا في العائلة الزرقاء).
  final double headerX0;
  final double headerX1;
  final double headerY0;
  final double headerY1;

  /// شريط الشعار (العائلة الزرقاء فقط، وإلا null).
  final double? logoX0;
  final double? logoX1;
  final double? logoY0;
  final double? logoY1;

  /// شريط الآيات.
  final double verseX0;
  final double verseX1;
  final double verseTop;
  final double verseBottom;

  /// صندوق الألوان (null إن لم يوجد في هذه الصفحة).
  final double? legendTop;
  final double? legendBottom;

  /// أسفل شريط التذييل (سطر إسلام ويب أو رقم الصفحة).
  final double footerBottom;
}

/// تخطيط المسار العام (شرائط اختيارية بحسب عائلة المصحف).
class GeneralLayout {
  const GeneralLayout({
    required this.contentWidth,
    required this.contentHeight,
    required this.headerSrc,
    required this.headerDst,
    this.logoSrc,
    this.logoDst,
    required this.versesSrc,
    required this.versesDst,
    this.legendSrc,
    this.legendDst,
    this.legendBoxDst,
    this.footerSrc,
    this.footerDst,
  });

  final int contentWidth;
  final int contentHeight;
  final ui.Rect headerSrc;
  final ui.Rect headerDst;
  final ui.Rect? logoSrc;
  final ui.Rect? logoDst;
  final ui.Rect versesSrc;
  final ui.Rect versesDst;
  final ui.Rect? legendSrc;
  final ui.Rect? legendDst;

  /// إطار الصندوق كما يُرسم (ورش وحده — يُعاد رسمه صراحةً).
  final ui.Rect? legendBoxDst;
  final ui.Rect? footerSrc;
  final ui.Rect? footerDst;
}

/// يحسب تخطيط المسار العام من أبعاد الصفحة والهندسة
/// المكتشفة. دالة صرفة لتُختبَر وحدها.
///
/// الصف العلوي: الشعار يسارًا والترويسة يمينًا في صف واحد
/// (العائلة الزرقاء) أو الترويسة وحدها (الإطار الأخضر)؛
/// عرضهما معًا قد يتجاوز شريط الآيات فيتّسع المحتوى لهما
/// ويبقى شريط الآيات متمركزًا بفراغين متساويين. في غياب
/// الإطار (العائلة العارية) لا صف علوي ولا صندوق ولا تذييل
/// — شريط الآيات وحده.
GeneralLayout computeGeneralLayout({
  required int pageWidth,
  required int pageHeight,
  required MushafProfile profile,
  required DetectedPageGeometry geo,
}) {
  final stripW = (geo.verseX1 - geo.verseX0) * pageWidth;
  final padSide = WarshPageGeometry.padSideFrac * stripW;
  final padTop = WarshPageGeometry.padTopFrac * stripW;
  final padBottom = WarshPageGeometry.padBottomFrac * stripW;
  final gapHdrVer = WarshPageGeometry.gapHeaderVersesFrac * stripW;
  final gapVerLeg = WarshPageGeometry.gapVersesLegendFrac * stripW;
  final gapLegCred = WarshPageGeometry.gapLegendCreditFrac * stripW;

  ui.Rect? logoSrc;
  ui.Rect? logoDst;
  var topRowW = 0.0;
  var topRowH = 0.0;
  double headerW;
  double headerH;
  if (profile.frame == MushafFrameKind.none) {
    // بلا ترويسة: لا صف علوي.
    headerW = 0;
    headerH = 0;
  } else {
    headerW = (geo.headerX1 - geo.headerX0) * pageWidth;
    headerH = (geo.headerY1 - geo.headerY0) * pageHeight;
    topRowW = headerW;
    topRowH = headerH;
    if (geo.logoX0 != null) {
      final logoW = (geo.logoX1! - geo.logoX0!) * pageWidth;
      final logoH = (geo.logoY1! - geo.logoY0!) * pageHeight;
      topRowW = logoW + gapHdrVer + headerW;
      topRowH = math.max(logoH, headerH);
      logoSrc = ui.Rect.fromLTWH(
        geo.logoX0! * pageWidth,
        geo.logoY0! * pageHeight,
        logoW,
        logoH,
      );
    }
  }

  final contentWidth =
      (math.max(stripW, topRowW) + 2 * padSide).round();

  final headerSrc = ui.Rect.fromLTWH(
    geo.headerX0 * pageWidth,
    geo.headerY0 * pageHeight,
    headerW,
    headerH,
  );

  final versesSrc = ui.Rect.fromLTWH(
    geo.verseX0 * pageWidth,
    geo.verseTop * pageHeight,
    stripW,
    (geo.verseBottom - geo.verseTop) * pageHeight,
  );

  double? legendH;
  ui.Rect? legendSrc;
  if (geo.legendTop != null && geo.legendBottom != null) {
    final legendSrcW = (profile.legendX1 - profile.legendX0) * pageWidth;
    legendSrc = ui.Rect.fromLTWH(
      profile.legendX0 * pageWidth,
      (geo.legendTop! - 0.002) * pageHeight,
      legendSrcW,
      (geo.legendBottom! + 0.002 - (geo.legendTop! - 0.002)) * pageHeight,
    );
    legendH = legendSrc.height * stripW / legendSrc.width;
  }

  ui.Rect? footerSrc;
  double footerH = 0;
  if (geo.footerBottom > 0) {
    final footerTop =
        (geo.legendBottom ?? geo.verseBottom) + 0.002;
    footerSrc = ui.Rect.fromLTWH(
      geo.verseX0 * pageWidth,
      footerTop * pageHeight,
      stripW,
      (geo.footerBottom + 0.004 - footerTop) * pageHeight,
    );
    footerH = footerSrc.height;
  }

  final contentHeight = (padTop +
          topRowH +
          (topRowH > 0 ? gapHdrVer : 0) +
          versesSrc.height +
          (legendH != null ? gapVerLeg + legendH : 0) +
          (footerSrc != null
              ? (legendH != null ? gapLegCred : gapVerLeg) + footerH
              : 0) +
          padBottom)
      .round();

  // الصف العلوي: الشعار يسارًا، والترويسة يمينًا متمركزة
  // رأسيًا في الصف (أقصر من الشعار عادةً).
  var headerDst = const ui.Rect.fromLTWH(0, 0, 0, 0);
  if (topRowH > 0) {
    headerDst = ui.Rect.fromLTWH(
      contentWidth - padSide - headerW,
      padTop + (topRowH - headerH) / 2,
      headerW,
      headerH,
    );
    if (logoSrc != null) {
      logoDst = ui.Rect.fromLTWH(
        padSide,
        padTop,
        logoSrc.width,
        logoSrc.height,
      );
    }
  }

  var y = padTop + topRowH + (topRowH > 0 ? gapHdrVer : 0);
  final versesDst = ui.Rect.fromLTWH(
    (contentWidth - stripW) / 2,
    y,
    stripW,
    versesSrc.height,
  );
  y += versesSrc.height;
  ui.Rect? legendDst;
  ui.Rect? legendBoxDst;
  if (legendH != null && legendSrc != null) {
    y += gapVerLeg;
    legendDst = ui.Rect.fromLTWH(
      versesDst.left, y, stripW, legendH);
    y += legendH;
    if (profile.redrawLegendBox) {
      // ورش وحده (عبر المسار العام في الاختبارات): إطار
      // الصندوق متمركز على شريطه.
      legendBoxDst = ui.Rect.fromLTWH(
        legendDst.left,
        legendDst.top,
        stripW,
        legendH,
      );
    }
  }
  ui.Rect? footerDst;
  if (footerSrc != null) {
    y += legendH != null ? gapLegCred : gapVerLeg;
    footerDst = ui.Rect.fromLTWH(
      versesDst.left, y, stripW, footerH);
  }

  return GeneralLayout(
    contentWidth: contentWidth,
    contentHeight: contentHeight,
    headerSrc: headerSrc,
    headerDst: headerDst,
    logoSrc: logoSrc,
    logoDst: logoDst,
    versesSrc: versesSrc,
    versesDst: versesDst,
    legendSrc: legendSrc,
    legendDst: legendDst,
    legendBoxDst: legendBoxDst,
    footerSrc: footerSrc,
    footerDst: footerDst,
  );
}

/// بكسل حبر (نص أو علامة)؟ أي قناة داكنة أو ملوّنة بوضوح.
/// الأبيض الناصع وشبه الأبيض فقط هما «لا حبر».
bool _isInkPixel(int r, int g, int b) {
  final mn = math.min(r, math.min(g, b));
  if (mn < 200) return true;
  final mx = math.max(r, math.max(g, b));
  return mx - mn > 60;
}

/// بكسل حدّ صندوق ألوان؟ رمادي، أو أسود، أو أحمر، أو
/// فيروزي/أزرق (الحدّ المتقطع في العائلة الزرقاء).
bool _isBorderPixel(int r, int g, int b) {
  if ((r - g).abs() < 18 && (g - b).abs() < 18 && r > 105 && r < 220) {
    return true; // رمادي
  }
  if (r < 120 && g < 120 && b < 120) return true; // أسود
  if (r > 140 && (r - g) > 60 && (r - b) > 60) return true; // أحمر
  if (b > 110 && (b - r) > 40) return true; // فيروزي/أزرق
  return false;
}

/// يكشف موضع صندوق الألوان وسطر إسلام ويب في نسخة مصغّرة من
/// الصفحة (بكسلات RGBA خام، صفًا بعد صف).
///
/// صندوق الألوان مستطيل رمادي رفيع الحواف يمتد على معظم عرض
/// الصفحة؛ حدّاه الأفقيان (الأعلى والأسفل) صفّان فيهما بكسلات
/// رمادية كثيرة. يُبحث عنهما في الثلث الأسفل من الصفحة.
/// سطر إسلام ويب تحته مباشرة (نص أزرق/أسود).
/// عند عدم العثور عليهما يُرجَع الموضع القالبي المقيس
/// (0.833 / 0.919 / 0.949) فلا تفشل الصفحة أبدًا — وهو
/// موضع الصندوق الثابت في الجزء 18 كله (قيس على 342–361).
LegendBounds detectLegendBounds(
    Uint8List rgba, int width, int height) {
  const fallback = LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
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

/// يكشف موضع صندوق الألوان في نسخة مصغّرة (المسار العام):
/// حدّاه صفّان كثيفا بكسلات الحدّ (رمادي/أسود/أحمر/فيروزي)
/// قرب موضعيهما المقيسين (±0.012) — فلا يخلطهما بسطر
/// إسلام ويب أو رقم الصفحة تحتهما (صفوفهما أيضًا كثيفة
/// الحبر الأزرق/الداكن)، ولا بنصّ الصندوق نفسه بينهما.
/// الحدّ العلوي في بعض المصاحف باهت جدًا عند التصغير
/// (هشام: ≤147 بكسلًا في الصف مقابل عتبة 178) فيُقبل
/// القالب المقيس عندئذ؛ والغياب التام لصفوف حدّ في
/// النافذتين معًا يعني غياب الصندوق في هذه الصفحة
/// فيُرجَع null (فتُعامَل كبلا صندوق).
/// ويرجع معه أسفل التذييل (سطر إسلام ويب أو رقم الصفحة).
({double top, double bottom, double footerBottom})?
    detectLegendBoundsGeneralized(
        Uint8List rgba, int width, int height, MushafProfile profile) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  final x0 = (profile.legendX0 * width).round();
  final x1 = (profile.legendX1 * width).round();
  final stripW = math.max(1, x1 - x0);
  final strongThreshold = (stripW * 0.30).round();
  final weakThreshold = (stripW * 0.12).round();

  // عدد بكسلات الحدّ في كل صف (يُحسب مرة واحدة).
  final counts = <int>[];
  final yStart = (height * 0.82).round();
  final yEnd = (height * 0.96).round();
  for (var y = yStart; y < yEnd; y++) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isBorderPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
      }
      base += 4;
    }
    counts.add(count);
  }
  int rowAt(double frac) => (frac * height).round() - yStart;

  int? firstAtLeast(int fromRow, int toRow, int threshold) {
    for (var i = fromRow; i <= toRow && i < counts.length; i++) {
      if (i >= 0 && counts[i] >= threshold) return yStart + i;
    }
    return null;
  }

  int? lastAtLeast(int fromRow, int toRow, int threshold) {
    int? found;
    for (var i = fromRow; i <= toRow && i < counts.length; i++) {
      if (i >= 0 && counts[i] >= threshold) found = yStart + i;
    }
    return found;
  }

  final topWindow0 = rowAt(profile.legendTop - 0.012);
  final topWindow1 = rowAt(profile.legendTop + 0.012);
  final bottomWindow0 = rowAt(profile.legendBottom - 0.012);
  final bottomWindow1 = rowAt(profile.legendBottom + 0.012);

  final topStrong =
      firstAtLeast(topWindow0, topWindow1, strongThreshold);
  final bottomStrong =
      lastAtLeast(bottomWindow0, bottomWindow1, strongThreshold);
  // وجود الصندوق: أي صف حدّ (ولو باهتًا) في إحدى النافذتين.
  final topWeak = topStrong ??
      firstAtLeast(topWindow0, topWindow1, weakThreshold);
  final bottomWeak = bottomStrong ??
      lastAtLeast(bottomWindow0, bottomWindow1, weakThreshold);
  if (topWeak == null && bottomWeak == null) return null;

  // الحدّ القوي حيث وُجد، وإلا القالب المقيس (الموضع ثابت
  // في المصحف كله) — لا يُستخدم الكشف الباهت حدًا.
  var topF = topStrong == null
      ? profile.legendTop
      : topStrong / height;
  var bottomF = bottomStrong == null
      ? profile.legendBottom
      : bottomStrong / height;
  if (bottomF - topF < 0.015 ||
      bottomF - topF > 0.12 ||
      (topF - profile.legendTop).abs() > 0.02 ||
      (bottomF - profile.legendBottom).abs() > 0.02) {
    // شذوذ في الكشف: القالب المقيس أسلم.
    topF = profile.legendTop;
    bottomF = profile.legendBottom;
  }
  final bottom = (bottomF * height).round();
  // التذييل: آخر صف حبر داخل الثقب تحت الصندوق حتى 0.955.
  final fx0 = (width * 0.10).round();
  final fx1 = (width * 0.90).round();
  var footerRow = -1;
  final footerEnd = (height * 0.955).round();
  for (var y = bottom + 1; y < footerEnd; y++) {
    var base = (y * width + fx0) * 4;
    var found = false;
    for (var x = fx0; x < fx1; x++) {
      final r = rgba[base];
      final g = rgba[base + 1];
      final b = rgba[base + 2];
      if (_isInkPixel(r, g, b)) {
        found = true;
        break;
      }
      base += 4;
    }
    if (found) footerRow = y;
  }
  var footerBottom = footerRow < 0
      ? profile.creditBottom
      : footerRow / height + 0.004;
  if (footerBottom <= bottomF + 0.005 || footerBottom > 0.955) {
    footerBottom = profile.creditBottom;
  }
  return (top: topF, bottom: bottomF, footerBottom: footerBottom);
}

/// يكشف موضع الترويسة في نسخة مصغّرة (المسار العام): أول
/// صف حبر في نطاق الترويسة y ‏0.05–0.175‏، ويمتدّ نزولًا
/// ما دامت الفجوات بين صفوف الحبر أقل من 0.008 من الارتفاع
/// (فيتوقف قبل عنوان السورة أو الآيات). ويوسَّع أفقيًا
/// لحدّ الحبر الفعلي. عند أي شك يُرجَع القالب.
({double x0, double x1, double y0, double y1})? detectHeaderBounds(
    Uint8List rgba, int width, int height, MushafProfile profile) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  final scanX0Min = profile.frame == MushafFrameKind.blueStar ? 0.50 : 0.45;
  final x0 = math.max((scanX0Min * width).round(),
      ((profile.headerX0 - 0.03) * width).round());
  // الحد الأيمن داخل ثقب الإطار حصرًا (نجوم الإطار الجانبية
  // حبر أزرق فيُظنّ أنها امتداد للترويسة).
  final x1 = math.min(
      ((profile.holeX1 - 0.005) * width).round(),
      math.min((0.94 * width).round(),
          ((profile.headerX1 + 0.03) * width).round()));
  if (x1 <= x0) return null;
  final scanW = x1 - x0;
  final rowThreshold = math.max(4, (scanW * 0.015).round());
  final yStart = (height * 0.05).round();
  final yEnd = (height * 0.175).round();
  final maxGap = (height * 0.008).round().clamp(1, 1 << 30);

  bool rowHasInk(int y) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= rowThreshold) return true;
      }
      base += 4;
    }
    return false;
  }

  int? first;
  for (var y = yStart; y < yEnd; y++) {
    if (rowHasInk(y)) {
      first = y;
      break;
    }
  }
  if (first == null) return null;
  var last = first;
  var prev = first;
  for (var y = first + 1; y < yEnd; y++) {
    if (!rowHasInk(y)) continue;
    if (y - prev > maxGap) break;
    prev = y;
    last = y;
  }
  final y0 = first / height - 0.001;
  final y1 = last / height + 0.002;
  if (y1 - y0 < 0.004 || y1 - y0 > 0.09 || y1 > 0.175) return null;
  if ((y0 - profile.headerY0).abs() > 0.03 ||
      (y1 - profile.headerY1).abs() > 0.03) {
    return null;
  }
  // الامتداد الأفقي الفعلي للحبر في صفوف الترويسة.
  var minCol = x1;
  var maxCol = x0;
  for (var y = first; y <= last; y++) {
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        if (x < minCol) minCol = x;
        if (x > maxCol) maxCol = x;
      }
      base += 4;
    }
  }
  if (maxCol < minCol) return null;
  var hx0 = minCol / width - 0.004;
  var hx1 = maxCol / width + 0.004;
  if (hx0 < scanX0Min) hx0 = scanX0Min;
  if (hx0 > profile.headerX0) hx0 = profile.headerX0;
  if (hx1 < profile.headerX1) hx1 = profile.headerX1;
  if (hx1 > 0.94) hx1 = 0.94;
  if (hx1 - hx0 < 0.05) return null;
  return (x0: hx0, x1: hx1, y0: y0, y1: y1);
}

/// يكشف موضع النص في صفحة عارية (المسار بلا إطار): إطار
/// الحبر الكامل (صفوف وأعمدة فيها ≥3 بكسلات حبر) بهامش
/// صغير. عند أي شك يُرجَع null (فيُستخدم الشريط القالبي).
({double x0, double x1, double y0, double y1})? detectVerseBounds(
    Uint8List rgba, int width, int height) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  int? firstRow;
  int? lastRow;
  for (var y = (height * 0.02).round(); y < (height * 0.98).round(); y++) {
    var count = 0;
    var base = y * width * 4;
    for (var x = 0; x < width; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
      base += 4;
    }
    if (count >= 3) {
      firstRow ??= y;
      lastRow = y;
    }
  }
  if (firstRow == null || lastRow == null) return null;
  int? firstCol;
  int? lastCol;
  for (var x = (width * 0.02).round(); x < (width * 0.98).round(); x++) {
    var count = 0;
    for (var y = firstRow; y <= lastRow; y++) {
      final base = (y * width + x) * 4;
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
    }
    if (count >= 3) {
      firstCol ??= x;
      lastCol = x;
    }
  }
  if (firstCol == null || lastCol == null) return null;
  final box = (
    x0: firstCol / width - 0.006,
    x1: lastCol / width + 0.006,
    y0: firstRow / height - 0.004,
    y1: lastRow / height + 0.004,
  );
  if (box.x1 - box.x0 < 0.25 ||
      box.x1 - box.x0 > 0.85 ||
      box.y1 - box.y0 < 0.04 ||
      box.y1 - box.y0 > 0.95 ||
      box.y0 < 0.02 ||
      box.y1 > 0.98) {
    return null;
  }
  return box;
}

/// يكشف آخر صف حبر للآيات في مصحف مؤطَّر بلا صندوق
/// (قالون): يُبحث في نطاق الآيات حتى y ‏0.92‏.
double? detectVerseBottom(
    Uint8List rgba, int width, int height, MushafProfile profile) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  final x0 = (profile.verseX0 * width).round();
  final x1 = (profile.verseX1 * width).round();
  int? last;
  for (var y = (height * 0.15).round(); y < (height * 0.92).round(); y++) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
      base += 4;
    }
    if (count >= 3) last = y;
  }
  if (last == null) return null;
  final bottom = last / height + 0.004;
  if (bottom < 0.25 || bottom > 0.92) return null;
  return bottom;
}

/// يوسّع شريط الآيات أفقيًا إن تجاوز الحبر حدّيه القالبيين
/// (زخرفة عنوان سورة مثلًا) — التوسيع فقط، وداخل ثقب
/// الإطار حصرًا. يرجع (x0, x1) الجديدين.
(double, double) expandVerseX(
    Uint8List rgba,
    int width,
    int height,
    MushafProfile profile,
    double verseTop,
    double verseBottom) {
  var x0 = profile.verseX0;
  var x1 = profile.verseX1;
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return (x0, x1);
  }
  final y0 = (verseTop * height).round().clamp(0, height - 1);
  final y1 = (verseBottom * height).round().clamp(0, height - 1);
  if (y1 <= y0) return (x0, x1);
  final cx0 = ((profile.holeX0 + 0.005) * width).round();
  final cx1 = ((profile.holeX1 - 0.005) * width).round();
  int? minCol;
  int? maxCol;
  for (var x = cx0; x < cx1; x++) {
    var count = 0;
    for (var y = y0; y <= y1; y++) {
      final base = (y * width + x) * 4;
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
    }
    if (count >= 3) {
      minCol ??= x;
      maxCol = x;
    }
  }
  if (minCol == null || maxCol == null) return (x0, x1);
  final nx0 = minCol / width - 0.004;
  final nx1 = maxCol / width + 0.004;
  if (nx0 < x0 && nx0 >= profile.holeX0 + 0.005) x0 = nx0;
  if (nx1 > x1 && nx1 <= profile.holeX1 - 0.005) x1 = nx1;
  return (x0, x1);
}

/// يقوّي ألوان التجويد في بكسلات RGBA خام (في موضعها):
/// كل بكسل ملوّن (فرق قنواته أكبر من الحدّ) تزداد درجة
/// تشبّعه وتُغمَّق قليلًا؛ الأسود والأبيض والرمادي (فرق
/// قنواتها صغير) لا تُمسّ. يعيد القائمة نفسها.
Uint8List boostTajwidColors(Uint8List rgba, int width, int height) {
  const sat = WarshPageGeometry.boostSaturation;
  const dark = WarshPageGeometry.boostDarken;
  const minChroma = WarshPageGeometry.boostMinChroma;
  final n = width * height * 4;
  final len = rgba.length < n ? rgba.length : n;
  for (var i = 0; i + 3 < len; i += 4) {
    final r = rgba[i];
    final g = rgba[i + 1];
    final b = rgba[i + 2];
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    if (mx - mn <= minChroma) continue;
    final mean = (r + g + b) / 3.0;
    rgba[i] = ((mean + (r - mean) * sat) * dark)
        .clamp(0, 255)
        .round();
    rgba[i + 1] = ((mean + (g - mean) * sat) * dark)
        .clamp(0, 255)
        .round();
    rgba[i + 2] = ((mean + (b - mean) * sat) * dark)
        .clamp(0, 255)
        .round();
  }
  return rgba;
}

/// يفكّ ترميز أي صورة (JPEG/PNG) إلى [ui.Image].
Future<ui.Image> decodeUiImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

final Map<String, ui.Image> _cachedRingImages = <String, ui.Image>{};

Future<ui.Image> _loadRingImage(String asset) async {
  final cached = _cachedRingImages[asset];
  if (cached != null) return cached;
  final data = await rootBundle.load(asset);
  final image = await decodeUiImage(data.buffer.asUint8List());
  _cachedRingImages[asset] = image;
  return image;
}

/// صورة الإطار الأخضر (أصل `assets/warsh-frame-ring.png`)،
/// تُحمَّل وتُفكّ مرة واحدة وتُعاد لكل الصفحات.
Future<ui.Image> loadWarshRingImage() =>
    _loadRingImage('assets/warsh-frame-ring.png');

/// صورة إطار النجوم الزرقاء (أصل `assets/star-frame-ring.png`)،
/// تُحمَّل وتُفكّ مرة واحدة وتُعاد لكل الصفحات.
Future<ui.Image> loadStarRingImage() =>
    _loadRingImage('assets/star-frame-ring.png');

/// يقرّب مستطيلًا إلى حدود بكسل صحيحة. الرسم على إحداثيات
/// كسرية يجعل Skia يعيد تحجيم الشريط بترشيح ثنائي الخطية
/// فيضبّب الحروف قليلًا؛ والتقريب يجعل النسخ 1:1 حادًا.
/// التقريب ≤0.5 بكسل على حدود بيضاء (هوامش حول النص)
/// فلا يقصّ حرفًا أبدًا.
ui.Rect _pixelRect(ui.Rect r) => ui.Rect.fromLTRB(
      r.left.roundToDouble(),
      r.top.roundToDouble(),
      r.right.roundToDouble(),
      r.bottom.roundToDouble(),
    );

/// يقصّ [src] من [full] ويكبّر ألوان التجويد فيه، ويعيد صورة
/// بحجم الوجهة. عند أي فشل يعيد الشريط دون تقوية (لا null).
Future<ui.Image?> _boostedStrip(
    ui.Image full, ui.Rect src, int dstW, int dstH) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  // المصدر والوجهة على حدود بكسل صحيحة لنسخ 1:1 حاد.
  final rsrc = _pixelRect(src);
  // إذا كان حجم الوجهة المطلوب مساويًا لحجم المصدر (±1 بكسل
  // من التقريب) فانسخ 1:1 تمامًا بدل إعادة التحجيم — أي فرق
  // بكسل واحد يجعل Skia يعيد تحجيم الشريط فيضبّب الحروف.
  // (الصندوق يُضغَط عمدًا: فرقه كبير فلا يمسّه هذا الشرط.)
  final w = (dstW - rsrc.width).abs() <= 1 ? rsrc.width.round() : dstW;
  final h = (dstH - rsrc.height).abs() <= 1 ? rsrc.height.round() : dstH;
  canvas.drawImageRect(full, rsrc,
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint());
  final picture = recorder.endRecording();
  ui.Image strip;
  try {
    strip = await picture.toImage(dstW, dstH);
  } finally {
    picture.dispose();
  }
  try {
    final data = await strip.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return strip;
    final bytes = data.buffer.asUint8List();
    boostTajwidColors(bytes, dstW, dstH);
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(bytes, dstW, dstH, ui.PixelFormat.rgba8888,
        (img) => completer.complete(img));
    final boosted = await completer.future;
    strip.dispose();
    return boosted;
  } catch (_) {
    return strip;
  }
}

/// يرسم الإطار بتقطيع 9 أجزاء: الزوايا بحجمها الطبيعي
/// (فلا تُشوَّه)، والحواف الأفقية تُمدّ أفقيًا فقط والرأسية
/// رأسيًا فقط، فيبقى سمك الإطار موحّدًا وزخرفته سليمة.
/// الوسط شفاف فيُتخطّى. `cornerScale` يكبّر الزوايا
/// والحواف عند التصيير بدقة أعلى من دقة أصل الحلقة
/// (ورش: 1.0 عند 1440؛ فيبقى المظهر المعتمَد نفسه).
void drawFrame9Slice(
  ui.Canvas canvas,
  ui.Image ring,
  double contentWidth,
  double contentHeight, {
  double holeX0 = WarshPageGeometry.ringHoleX0,
  double holeY0 = WarshPageGeometry.ringHoleY0,
  double holeX1 = WarshPageGeometry.ringHoleX1,
  double holeY1 = WarshPageGeometry.ringHoleY1,
  double cornerScale = 1.0,
}) {
  final rw = ring.width.toDouble();
  final rh = ring.height.toDouble();
  final hx0 = holeX0 * rw;
  final hy0 = holeY0 * rh;
  final hx1 = holeX1 * rw;
  final hy1 = holeY1 * rh;
  final leftW = hx0 * cornerScale;
  final topH = hy0 * cornerScale;
  final rightW = (rw - hx1) * cornerScale;
  final botH = (rh - hy1) * cornerScale;
  final paint = ui.Paint();

  void blit(ui.Rect src, ui.Rect dst) {
    canvas.drawImageRect(ring, src, dst, paint);
  }

  // الزوايا (بحجمها الطبيعي مضروبًا في المقياس).
  blit(ui.Rect.fromLTWH(0, 0, hx0, hy0),
      ui.Rect.fromLTWH(0, 0, leftW, topH));
  blit(ui.Rect.fromLTWH(hx1, 0, rw - hx1, hy0),
      ui.Rect.fromLTWH(contentWidth - rightW, 0, rightW, topH));
  blit(ui.Rect.fromLTWH(0, hy1, hx0, rh - hy1),
      ui.Rect.fromLTWH(0, contentHeight - botH, leftW, botH));
  blit(ui.Rect.fromLTWH(hx1, hy1, rw - hx1, rh - hy1),
      ui.Rect.fromLTWH(
          contentWidth - rightW, contentHeight - botH, rightW, botH));
  // الحواف الأفقية (تمدّد أفقي فقط).
  blit(ui.Rect.fromLTWH(hx0, 0, hx1 - hx0, hy0),
      ui.Rect.fromLTWH(leftW, 0, contentWidth - leftW - rightW, topH));
  blit(ui.Rect.fromLTWH(hx0, hy1, hx1 - hx0, rh - hy1),
      ui.Rect.fromLTWH(leftW, contentHeight - botH,
          contentWidth - leftW - rightW, botH));
  // الحواف الرأسية (تمدّد رأسي فقط).
  blit(ui.Rect.fromLTWH(0, hy0, hx0, hy1 - hy0),
      ui.Rect.fromLTWH(0, topH, leftW, contentHeight - topH - botH));
  blit(ui.Rect.fromLTWH(hx1, hy0, rw - hx1, hy1 - hy0),
      ui.Rect.fromLTWH(contentWidth - rightW, topH, rightW,
          contentHeight - topH - botH));
}

/// يعيد صياغة صورة صفحة ورش (JPEG) بخط أكبر، أو null عند أي
/// فشل (فيستخدم القارئ الصورة الأصلية).
Future<Uint8List?> enlargeWarshPage(
    Uint8List jpegBytes, ui.Image ringImage) async {
  ui.Image? full;
  ui.Image? small;
  ui.Image? out;
  ui.Picture? picture;
  ui.Image? versesImage;
  ui.Image? legendImage;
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

    // شريطا الآيات والصندوق بألوان تجويد مقوّاة؛ الترويسة
    // وسطر إسلام ويب بلا تقوية (نص أسود/أزرق كما هو).
    versesImage = await _boostedStrip(full, layout.versesSrc,
        layout.versesDst.width.round(), layout.versesDst.height.round());
    legendImage = await _boostedStrip(full, layout.legendSrc,
        layout.legendDst.width.round(), layout.legendDst.height.round());
    if (versesImage == null || legendImage == null) return null;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    final paint = ui.Paint();
    // كل المستطيلات على حدود بكسل صحيحة لنسخ 1:1 حاد.
    canvas.drawImageRect(
        full, _pixelRect(layout.headerSrc), _pixelRect(layout.headerDst), paint);
    final versesDst = _pixelRect(layout.versesDst);
    canvas.drawImageRect(
        versesImage,
        ui.Rect.fromLTWH(0, 0, versesImage.width.toDouble(),
            versesImage.height.toDouble()),
        ui.Rect.fromLTWH(versesDst.left, versesDst.top,
            versesImage.width.toDouble(), versesImage.height.toDouble()),
        paint);
    final legendDst = _pixelRect(layout.legendDst);
    canvas.drawImageRect(
        legendImage,
        ui.Rect.fromLTWH(0, 0, legendImage.width.toDouble(),
            legendImage.height.toDouble()),
        ui.Rect.fromLTWH(legendDst.left, legendDst.top,
            legendImage.width.toDouble(), legendImage.height.toDouble()),
        paint);
    canvas.drawImageRect(
        full, _pixelRect(layout.creditSrc), _pixelRect(layout.creditDst), paint);
    // إطار صندوق الألوان كاملًا (حدّه الأيسر مقطوع في أي قصّ).
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
          _pixelRect(layout.legendBoxDst), const ui.Radius.circular(10)),
      ui.Paint()
        ..color = const ui.Color(0xFFC0C0C0)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // الإطار الأخضر بتقطيع 9 أجزاء.
    drawFrame9Slice(canvas, ringImage, layout.contentWidth.toDouble(),
        layout.contentHeight.toDouble(),
        cornerScale: pageW / 1440);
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
    versesImage?.dispose();
    legendImage?.dispose();
  }
}


/// يكشف هندسة صفحة واحدة من نسختها المصغّرة (بكسلات RGBA
/// خام): الترويسة والصندوق والتذييل وحدود شريط الآيات.
/// دالة صرفة لتُختبَر وتُستخدم في التحقق من المخرجات.
/// يرجع null عند فشل بنيوي (فيستخدم القارئ الأصل).
DetectedPageGeometry? detectPageGeometry(
    Uint8List rgba, int width, int height, MushafProfile profile) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  if (profile.frame == MushafFrameKind.none) {
    // بلا إطار: إطار الحبر الكامل هو شريط الآيات.
    final box = detectVerseBounds(rgba, width, height);
    final vx0 = box?.x0 ?? profile.verseX0;
    final vx1 = box?.x1 ?? profile.verseX1;
    final vy0 = box?.y0 ?? 0.12;
    final vy1 = box?.y1 ?? 0.80;
    if (vy1 - vy0 < 0.04 || vx1 - vx0 < 0.25) return null;
    return DetectedPageGeometry(
      headerX0: 0, headerX1: 0, headerY0: 0, headerY1: 0,
      verseX0: vx0, verseX1: vx1,
      verseTop: vy0, verseBottom: vy1,
      footerBottom: 0,
    );
  }
  // الترويسة (بالكشف أو القالب).
  var hx0 = profile.headerX0;
  var hx1 = profile.headerX1;
  var hy0 = profile.headerY0;
  var hy1 = profile.headerY1;
  if (profile.detectHeader) {
    final detected = detectHeaderBounds(rgba, width, height, profile);
    if (detected != null) {
      hx0 = detected.x0;
      hx1 = detected.x1;
      hy0 = detected.y0;
      hy1 = detected.y1;
    }
  }
  // الصندوق والتذييل (بالكشف أو القالب).
  double? legTop;
  double? legBottom;
  var footerBottom = profile.creditBottom;
  if (profile.hasLegend) {
    final detected =
        detectLegendBoundsGeneralized(rgba, width, height, profile);
    if (detected != null) {
      legTop = detected.top;
      legBottom = detected.bottom;
      footerBottom = detected.footerBottom;
    } else {
      // لم يُكتشف الصندوق في هذه الصفحة: عامِلها كبلا
      // صندوق (الآيات حتى آخر حبر) بدل إسقاطها.
      legTop = null;
      legBottom = null;
    }
  }
  // نهاية الآيات: أعلى الصندوق، أو آخر حبر (بلا صندوق).
  double verseBottom;
  if (legTop != null) {
    verseBottom = legTop - 0.002;
  } else {
    verseBottom =
        detectVerseBottom(rgba, width, height, profile) ?? 0.90;
  }
  var verseTop = hy1;
  if (verseBottom - verseTop < 0.05) return null;
  // توسيع شريط الآيات أفقيًا عند الحاجة (زخرفة عنوان).
  final (vx0, vx1) =
      expandVerseX(rgba, width, height, profile, verseTop, verseBottom);
  // شريط الآيات يجب أن يبدأ تحت الصف العلوي كله (الشعار
  // أطول من الترويسة في العائلة الزرقاء).
  if (profile.hasLogo && verseTop < profile.logoY1) {
    verseTop = profile.logoY1 + 0.002;
  }
  if (verseBottom - verseTop < 0.05) return null;
  return DetectedPageGeometry(
    headerX0: hx0, headerX1: hx1, headerY0: hy0, headerY1: hy1,
    logoX0: profile.hasLogo ? profile.logoX0 : null,
    logoX1: profile.hasLogo ? profile.logoX1 : null,
    logoY0: profile.hasLogo ? profile.logoY0 : null,
    logoY1: profile.hasLogo ? profile.logoY1 : null,
    verseX0: vx0, verseX1: vx1,
    verseTop: verseTop, verseBottom: verseBottom,
    legendTop: legTop, legendBottom: legBottom,
    footerBottom: footerBottom,
  );
}

/// يعيد صياغة صورة صفحة أي مصحف (JPEG) بخط أكبر، أو null
/// عند أي فشل (فيستخدم القارئ الصورة الأصلية).
///
/// ورش يمرّ بمساره المعتمَد (`enlargeWarshPage`) دون أي
/// تغيير؛ باقي المصاحف بالمسار العام (كشف في كل صفحة +
/// قوالب مقيسة عند الشك). `greenRing` للإطار الأخضر و
/// `starRing` لإطار النجوم؛ العائلة العارية لا تحتاج حلقة.
Future<Uint8List?> enlargeMushafPage(
  String bookId,
  Uint8List jpegBytes, {
  required ui.Image? greenRing,
  required ui.Image? starRing,
}) async {
  final profile = mushafProfileFor(bookId);
  if (profile == null) return null;
  if (bookId == 'warsh') {
    if (greenRing == null) return null;
    return enlargeWarshPage(jpegBytes, greenRing);
  }
  ui.Image? full;
  ui.Image? small;
  try {
    full = await decodeUiImage(jpegBytes);
    final pageW = full.width;
    final pageH = full.height;
    if (pageW <= 0 || pageH <= 0) return null;

    final smallCodec =
        await ui.instantiateImageCodec(jpegBytes, targetWidth: 720);
    final smallFrame = await smallCodec.getNextFrame();
    small = smallFrame.image;
    final rgbaData =
        await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (rgbaData == null) return null;
    final rgba = rgbaData.buffer.asUint8List();
    final sw = small.width;
    final sh = small.height;

    final geo = detectPageGeometry(rgba, sw, sh, profile);
    if (geo == null) return null;
    // يُنتظَر التركيب هنا لا يُرجَع مستقبله مباشرةً: إرجاع
    // مستقبل دون await كان يشغّل finally (والتخلص من full)
    // قبل انتهاء التركيب.
    final result = await _composeGeneral(
        full, pageW, pageH, profile, geo, greenRing, starRing);
    return result;
  } catch (_) {
    return null;
  } finally {
    full?.dispose();
    small?.dispose();
  }
}

/// يركّب الصفحة المكبَّرة من التخطيط العام (بعد الكشف).
/// دالة داخلية: `enlargeMushafPage` تملك الصور وتتخلص منها.
Future<Uint8List?> _composeGeneral(
  ui.Image full,
  int pageW,
  int pageH,
  MushafProfile profile,
  DetectedPageGeometry geo,
  ui.Image? greenRing,
  ui.Image? starRing,
) async {
  ui.Image? out;
  ui.Picture? picture;
  ui.Image? versesImage;
  ui.Image? legendImage;
  try {
    final layout = computeGeneralLayout(
      pageWidth: pageW,
      pageHeight: pageH,
      profile: profile,
      geo: geo,
    );
    if (layout.contentWidth <= 0 ||
        layout.contentHeight <= 0 ||
        layout.contentWidth > pageW ||
        layout.versesSrc.height <= 0 ||
        layout.versesDst.height <= 0) {
      return null;
    }
    final ui.Image? ring = profile.frame == MushafFrameKind.green
        ? greenRing
        : profile.frame == MushafFrameKind.blueStar
            ? starRing
            : null;
    if (profile.frame != MushafFrameKind.none && ring == null) {
      return null;
    }

    versesImage = await _boostedStrip(full, layout.versesSrc,
        layout.versesDst.width.round(), layout.versesDst.height.round());
    if (layout.legendSrc != null && layout.legendDst != null) {
      legendImage = await _boostedStrip(full, layout.legendSrc!,
          layout.legendDst!.width.round(), layout.legendDst!.height.round());
    }
    if (versesImage == null) return null;
    if (layout.legendSrc != null && legendImage == null) return null;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    final paint = ui.Paint();
    // كل المستطيلات على حدود بكسل صحيحة لنسخ 1:1 حاد.
    if (layout.logoSrc != null && layout.logoDst != null) {
      canvas.drawImageRect(
          full, _pixelRect(layout.logoSrc!), _pixelRect(layout.logoDst!), paint);
    }
    if (profile.frame != MushafFrameKind.none) {
      canvas.drawImageRect(
          full, _pixelRect(layout.headerSrc), _pixelRect(layout.headerDst), paint);
    }
    final versesDst = _pixelRect(layout.versesDst);
    canvas.drawImageRect(
        versesImage,
        ui.Rect.fromLTWH(0, 0, versesImage.width.toDouble(),
            versesImage.height.toDouble()),
        ui.Rect.fromLTWH(versesDst.left, versesDst.top,
            versesImage.width.toDouble(), versesImage.height.toDouble()),
        paint);
    if (legendImage != null &&
        layout.legendSrc != null &&
        layout.legendDst != null) {
      final legendDst = _pixelRect(layout.legendDst!);
      canvas.drawImageRect(
          legendImage,
          ui.Rect.fromLTWH(0, 0, legendImage.width.toDouble(),
              legendImage.height.toDouble()),
          ui.Rect.fromLTWH(legendDst.left, legendDst.top,
              legendImage.width.toDouble(), legendImage.height.toDouble()),
          paint);
    }
    if (layout.footerSrc != null && layout.footerDst != null) {
      canvas.drawImageRect(full, _pixelRect(layout.footerSrc!),
          _pixelRect(layout.footerDst!), paint);
    }
    if (layout.legendBoxDst != null) {
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(
            _pixelRect(layout.legendBoxDst!), const ui.Radius.circular(10)),
        ui.Paint()
          ..color = const ui.Color(0xFFC0C0C0)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    if (ring != null) {
      drawFrame9Slice(canvas, ring, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble(),
          holeX0: profile.ringHoleX0,
          holeY0: profile.ringHoleY0,
          holeX1: profile.ringHoleX1,
          holeY1: profile.ringHoleY1,
          cornerScale: pageW / profile.ringReferenceWidth);
    }
    picture = recorder.endRecording();
    out = await picture.toImage(
        layout.contentWidth, layout.contentHeight);
    final bytes =
        await out.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  } catch (_) {
    return null;
  } finally {
    out?.dispose();
    picture?.dispose();
    versesImage?.dispose();
    legendImage?.dispose();
  }
}
