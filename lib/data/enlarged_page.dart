// إعادة صياغة صفحة مصحف بخط أكبر — النسخة النهائية لجميع
// المصاحف الواحد والعشرين.
//
// ثلاث عائلات في المصدر (قيسَت كلها في
// `tools/measure/<bookId>.json`)، لكن العرض النهائي قالب
// واحد معتمَد (عينة الجزء الأول عالية الدقة 3633×6058):
// لوحة بيضاء بنسبة 3633/6058 لكل الصفحات والمصاحف،
// إطار أسود منحني الزوايا بداخل 0.005 من عرضها، ترويسة
// يمينًا، وشريط الآيات كاملًا بعامل تحجيم تناسبي واحد
// (بلا تقطيع أسطر وبلا توزيع فجوات): عرضه 0.896 من
// اللوحة وبدايته 0.136 من ارتفاعها عند إظهار الكلمات
// المفتاحية، و0.939 و0.168 عند إخفائها أو غيابها أصلًا
// (قالون وحفص والعارية عدا فاتحتها). الكلمات المفتاحية
// بين خطّين مستقيمين متوازيين (0.030–0.970 من العرض،
// بلا صندوق وبلا جوانب رأسية، وحدّ صندوق المصدر مستبعد
// من القصّ). بلا الإطار الأخضر/النجوم وبلا سطر/شعار
// إسلام ويب وبلا رقم صفحة سفلي.
//  1) عائلة ورش في المصدر (قالون، ورش، قنبل، هشام، شعبة،
//     خلف، خلاد، الحارث): ترويسة يمينًا وصندوق ألوان —
//     مع اختلافات كل مصحف في موضعهما وعرض شريط الآيات
//     (شعبة أوسع، والحارث ترويسته أطول، وقالون بلا صندوق).
//  2) بلا إطار في المصدر (البزي، دوري أبي عمرو، السوسي،
//     ذكوان، حفص، دوري الكسائي): نصّ عارٍ بلا ترويسة —
//     وصندوق ألوانه في صفحة الفاتحة وحدها (عدا حفص)،
//     يُكتشف كشريط منفصل أسفل الصفحة فيخضع لخيار
//     الكلمات المفتاحية كغيره، ولا يُخلط بآيات تنزل
//     إلى أسفل الصفحة في صفحات أخرى.
//  3) عائلة النجوم في المصدر (وردان، جماز، رويس، روح،
//     إدريس، إسحاق، ورش الأصبهاني): الترويسة يمينًا
//     وموضعها الرأسي يطفو من صفحة لأخرى (كشف في كل صفحة)
//     وصندوق ألوان؛ شعار إسلام ويب أعلى اليسار يُحذف.
//
// القاعدة الصارمة: أي صفحة لا يستطيع خط الأنابيب معالجتها
// بثقة يعيد `null` فيستخدم القارئ الصورة الأصلية كما هي —
// لا تُسلَّم صفحة مكسورة أبدًا. النص القرآني نفسه لا يُعاد
// كتابته ولا يُرسم ولا يُمسّ بأي OCR؛ الشرائط تُقصّ من
// الصورة المصيَّرة الأصلية وتُحجَّم تناسبيًا فقط (عامل
// واحد للعرض والارتفاع، بترشيح عالي الجودة عند أي
// تحجيم فعلي، ونسخ 1:1 حاد عند تساوي الحجمين) ثم تُقوَّى
// ألوان التجويد فيها فقط. تدقيق 2026-12-20 شمل صفحات
// المصاحف الواحد والعشرين كلها (604×21) هندسيًا.
//
// كل الأبعاد كسور من حجم الصفحة، فتعمل مع أي دقة تصيير.
// هندسة ورش (`WarshPageGeometry` و`enlargeWarshPage` و
// `computeEnlargedLayout`) أصلها المعتمَد في الجزء 18،
// ومسار ورش لا يمرّ بالكشف العام إطلاقًا؛ التغيير في
// العرض فقط (خلفية وإطار أسود وحذف الأخضر وإسلام ويب).

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'enlarged_text.dart';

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

  /// اللوحة الموحَّدة لكل الصفحات والمصاحف، ككسور من عرض
  /// الصفحة المصيَّرة، وبنسبة القالب المعتمَد 3633×6058
  /// تمامًا. عرضها 1166 عند إدخال 1440 كما في v2.9 فلا
  /// يتغير حجم الإطار على الشاشة، وارتفاعها يتبع النسبة.
  static const double canonicalWidthFrac = 1166 / 1440;
  static const double canonicalAspect = 3633 / 6058;
  static const double canonicalHeightFrac =
      canonicalWidthFrac / canonicalAspect;

  // قالب العرض المعتمَد (كسور من عرض اللوحة W أو ارتفاعها
  // H، مقيسة على عينة 3633×6058):
  /// بداخل الإطار الأسود من كل جهة (18/3633 ≈ 0.005W).
  static const double borderInsetFrac = 0.005;

  /// نصف قطر زوايا الإطار (55/3633 ≈ 0.0151W).
  static const double borderRadiusFrac = 0.0151;

  /// سمك خط الإطار (5/3633 ≈ 0.0014W).
  static const double borderStrokeFrac = 0.0014;

  /// عرض شريط الآيات عند إظهار الكلمات المفتاحية.
  static const double versesWidthShownFrac = 0.896;

  /// هامش شريط الآيات الجانبي عند الإظهار (0.052W).
  static const double versesMarginShownFrac = 0.052;

  /// بداية الآيات رأسيًا عند الإظهار (826/6058 ≈ 0.136H).
  static const double versesTopShownFrac = 0.136;

  /// أقصى أسفل للآيات عند الإظهار (5200/6058)؛ الصفحة
  /// الأطول تُصغَّر تناسبيًا بعامل واحد وتتمركز أفقيًا.
  static const double versesBottomShownFrac = 5200 / 6058;

  /// عرض شريط الآيات عند إخفاء الكلمات المفتاحية أو
  /// غيابها أصلًا (قالون وحفص والعارية عدا فاتحتها).
  static const double versesWidthHiddenFrac = 0.939;

  /// هامش شريط الآيات الجانبي عند الإخفاء (0.030W).
  static const double versesMarginHiddenFrac = 0.030;

  /// بداية الآيات رأسيًا عند الإخفاء (1018/6058 ≈ 0.168H).
  static const double versesTopHiddenFrac = 0.168;

  /// أقصى أسفل للآيات عند الإخفاء (5800/6058).
  static const double versesBottomHiddenFrac = 5800 / 6058;

  /// طرفا خطَّي الكلمات المفتاحية المتوازيين أفقيًا.
  static const double legendLineX0Frac = 0.030;
  static const double legendLineX1Frac = 0.970;

  /// الخط الأسفل للكلمات المفتاحية (5830/6058)؛ الخط
  /// الأعلى يتبع ارتفاع محتواها المقصوص بلا حدّ مصدره.
  static const double legendLineBottomFrac = 5830 / 6058;

  /// فراغ بين محتوى الكلمات المفتاحية وكلٍّ من خطَّيها.
  static const double legendLinePadFrac = 52 / 6058;

  /// سمك خطَّي الكلمات المفتاحية (4/3633 ≈ 0.0011W).
  static const double legendLineStrokeFrac = 0.0011;

  /// حدّ الترويسة الأيمن (3477/3633 ≈ 0.957W) وبدايتها
  /// رأسيًا (343/6058 ≈ 0.0566H)؛ حجمها بعامل الآيات نفسه.
  static const double headerRightFrac = 0.957;
  static const double headerTopFrac = 343 / 6058;

  // كسور قديمة باقية لتوافق الاختبارات والواجهات.
  static const double padShownFrac = 64 / 1440;
  static const double padHiddenFrac = 64 / 1440;
  static const double headerRowFrac = 0.034;
  static const double padFracShown = 64 / 1038;
  static const double padFracHidden = 40 / 1038;
  static const double padSideFrac = padFracShown;
  static const double padTopFrac = padFracShown;
  static const double padBottomFrac = padFracShown;
  static const double gapHeaderVersesFrac = 12 / 1038;
  static const double gapVersesLegendFrac = 26 / 1038;
  static const double gapLegendCreditFrac = 24 / 1038;

  /// تقوية ألوان علامات التجويد: تشبّع ×1.75 وتغميق ×0.90،
  /// للبكسلات التي فرق ألوانها (الكروما) أكبر من 24 فقط —
  /// فلا تُمسّ الأسود والأبيض والرمادي، ولا تُقصّ القنوات
  /// قصًّا يغيّر درجة اللون (انظر `boostTajwidColors`).
  static const double boostSaturation = 1.75;
  static const double boostDarken = 0.90;
  static const int boostMinChroma = 24;

  /// عرض تصيير الصفحات المكبَّرة: 2480 = 300 نقطة في
  /// البوصة على A4 (كان 2048)، فاللوحة 2008×3348 وشريط
  /// الآيات المعروض عند الإظهار قريب من حجمه في المصدر
  /// 1:1. قياس 2026-12-20 (8 صفحات، VM): متوسط زمن
  /// الصفحة 627ms عند 2048 و887 عند 2480 و1277 عند
  /// 3000 و1929 عند 3633، ومتوسط الناتج 0.66/0.85/
  /// 1.08/1.39MB. النص في PDF متجهي فالكسب حقيقي،
  /// لكن التصيير المسبق سبع صفحات متزامنة (14 في
  /// المقارنة) يجعل 3000+ خطر ذاكرة على الهاتف.
  static const double enlargedRenderWidth = 2480;

  /// جودة JPEG لتصيير الصفحات المكبَّرة (الأصل يُفكّ ثم
  /// يُعاد إخراجه PNG، فجودة المصدر هي ما يحدّ الحدة).
  static const int enlargedJpegQuality = 97;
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
    this.legendBoxX0,
    this.legendBoxX1,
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
    this.occasionalLegend = false,
    this.footerTop = 0.92,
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

  /// حدّا صندوق المصدر الأفقيان إن خالفا الشريط ±0.01
  /// (ورش: 0.068–0.926 فيبقى قصّ محتواه 0.076–0.918؛
  /// العارية: صندوق فاتحتها 0.101–0.899). محتوى الكلمات
  /// المفتاحية يُقصّ بداخلهما فلا يظهر حدّ المصدر ولا
  /// جوانبه الرأسية.
  final double? legendBoxX0;
  final double? legendBoxX1;

  // هامش داخلي 0.008 مع مسح حواف الشريط (انظر
  // `_processedStrip`): زوايا الصندوق المنحنية وجوانبه
  // الرأسية عند حدّيه تمامًا في شعبة وخلاد والسوسي،
  // فهامش أصغر ترك شظاياها ظاهرة بين الخطَّين.
  double get legendContentX0 => (legendBoxX0 ?? legendX0 + 0.01) + 0.008;
  double get legendContentX1 => (legendBoxX1 ?? legendX1 - 0.01) - 0.008;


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

  /// صندوق ألوان في بعض الصفحات فقط (العارية: الفاتحة
  /// وحدها، وحفص بلا صندوق أصلًا فهذا false عنده —
  /// تدقيق 604 صفحة لكل مصحف). يُكتشف كشريط منفصل أسفل
  /// الصفحة الأولى حصرًا عند تمرير رقمها؛ وبدونه لا
  /// صندوق في الصفحة فلا يُحجز له موضع. `hasLegend`
  /// يبقى false لهذه العائلة: لا صندوق في كل صفحة.
  final bool occasionalLegend;

  /// أعلى سطر التذييل (إسلام ويب) ككسر من الارتفاع:
  /// الآيات تُقصّ فوقه دائمًا فلا يظهر التذييل أبدًا
  /// (قالون بلا صندوق: تذييله عند 0.924).
  final double footerTop;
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

/// هندسة المصاحف الخمسة والعشرين (المذاهب الجديدة نسخ من
/// هندسة أصلها: خلف/خلاد وأبو الحارث). ورش هنا للمرجع فقط —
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
    footerTop: 0.918,
    holeX0: 0.0645, holeX1: 0.9347,
  ),
  'warsh': MushafProfile(
    bookId: 'warsh',
    frame: MushafFrameKind.green,
    headerX0: 0.620, headerX1: 0.930,
    headerY0: 0.084, headerY1: 0.114,
    verseX0: 0.138, verseX1: 0.859,
    legendX0: 0.068, legendX1: 0.926,
    legendBoxX0: 0.068, legendBoxX1: 0.926,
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
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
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
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
  ),
  'alsosi': MushafProfile(
    bookId: 'alsosi',
    frame: MushafFrameKind.none,
    verseX0: 0.138, verseX1: 0.859,
    hasLegend: false,
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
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
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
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
    occasionalLegend: false,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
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
  'khalaf-hasan': MushafProfile(
    bookId: 'khalaf-hasan',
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
  'khallad-hasan': MushafProfile(
    bookId: 'khallad-hasan',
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
  'kisai2': MushafProfile(
    bookId: 'kisai2',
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
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
  ),
  'dori-kisai2': MushafProfile(
    bookId: 'dori-kisai2',
    frame: MushafFrameKind.none,
    verseX0: 0.150, verseX1: 0.846,
    hasLegend: false,
    occasionalLegend: true,
    legendX0: 0.080, legendX1: 0.920,
    legendBoxX0: 0.101, legendBoxX1: 0.899,
    legendTop: 0.845, legendBottom: 0.895,
    creditBottom: 0.910,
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
    required this.versesStripHeight,
    required this.legendSrc,
    required this.legendDst,
    required this.legendBoxDst,
    required this.creditSrc,
    required this.creditDst,
    this.showLegend = true,
  });

  final int contentWidth;
  final int contentHeight;
  final ui.Rect headerSrc;
  final ui.Rect headerDst;
  final ui.Rect versesSrc;

  /// شريط الآيات كاملًا داخل اللوحة بعامل تناسبي واحد
  /// (بلا تقطيع أسطر وبلا توزيع فجوات).
  final ui.Rect versesDst;

  /// ارتفاع شريط الآيات المحجَّم تناسبيًا: يساوي
  /// [versesDst.height] دائمًا في القالب المعتمَد.
  final double versesStripHeight;
  final ui.Rect legendSrc;
  final ui.Rect legendDst;

  /// مستطيل خطَّي الكلمات المفتاحية المتوازيين: طرفاهما
  /// الأفقيان وموضعاهما الرأسيان، بلا جوانب رأسية.
  final ui.Rect legendBoxDst;
  final ui.Rect creditSrc;

  /// سطر إسلام ويب محذوف من العرض: مستطيل فارغ دائمًا
  /// (الحقل باقٍ لتوافق الواجهة).
  final ui.Rect creditDst;

  /// هل تُرسم الكلمات المفتاحية في هذا التخطيط.
  final bool showLegend;
}

/// أبعاد اللوحة الموحَّدة لعرض صفحة مصيَّرة معيّن: واحدة
/// لكل المصاحف والصفحات وحالتي الكلمات المفتاحية.
({int width, int height}) canonicalCanvasSize(int pageWidth) {
  return (
    width: (pageWidth * WarshPageGeometry.canonicalWidthFrac).round(),
    height: (pageWidth * WarshPageGeometry.canonicalHeightFrac).round(),
  );
}

/// نتيجة التخطيط الموحَّد الداخلية (مواضع الشرائط داخل
/// اللوحة الثابتة).
class _CanonicalPlacement {
  const _CanonicalPlacement({
    required this.contentWidth,
    required this.contentHeight,
    required this.scale,
    required this.headerDst,
    required this.versesDst,
    required this.versesStripHeight,
    required this.legendDst,
    required this.legendBoxDst,
  });

  final int contentWidth;
  final int contentHeight;

  /// عامل تحجيم شريط الآيات التناسبي الواحد (والترويسة
  /// به نفسه؛ محتوى الكلمات المفتاحية بعرض القالب).
  final double scale;
  final ui.Rect headerDst;
  final ui.Rect versesDst;
  final double versesStripHeight;
  final ui.Rect? legendDst;
  final ui.Rect? legendBoxDst;
}

/// يضع شرائط صفحة (ترويسة اختيارية، آيات، كلمات مفتاحية
/// اختيارية) على قالب العرض المعتمَد:
///
/// - الآيات شريط كامل بعامل تناسبي واحد: عرضها 0.896 من
///   اللوحة وبدايتها 0.136 من ارتفاعها مع الكلمات
///   المفتاحية، و0.939 و0.168 بدونها (إخفاءً أو غيابًا
///   أصلًا). إن تجاوز ارتفاعها أقصى أسفل القالب صُغّرت
///   بالعامل نفسه وتمركزت أفقيًا (العائلة الزرقاء أضيق
///   شريطًا في المصدر فتقيّدها النهاية الرأسية) — بلا
///   تقطيع أسطر وبلا توزيع فجوات وبلا تمديد.
/// - الترويسة يمينًا على 0.957 من العرض وبدايتها 0.0566
///   من الارتفاع، وبعامل الآيات نفسه فتبقى نسبتها إلى
///   النص كما في المصدر. العارية بلا ترويسة.
/// - الكلمات المفتاحية محتواها (بلا حدّ مصدرها) بعرض
///   الآيات عند الإظهار، بين خطّين مستقيمين متوازيين
///   0.030–0.970 من العرض، الأسفل منهما ثابت والأعلى
///   يتبع ارتفاع المحتوى بحسب عائلة المصحف.
_CanonicalPlacement _placeCanonical({
  required int pageWidth,
  required int pageHeight,
  required ui.Rect headerSrc,
  required ui.Rect versesSrc,
  required ui.Rect? legendSrc,
}) {
  final canvas = canonicalCanvasSize(pageWidth);
  final canvasW = canvas.width.toDouble();
  final canvasH = canvas.height.toDouble();
  final showLegend = legendSrc != null;

  final targetW = (showLegend
          ? WarshPageGeometry.versesWidthShownFrac
          : WarshPageGeometry.versesWidthHiddenFrac) *
      canvasW;
  final versesTop = (showLegend
          ? WarshPageGeometry.versesTopShownFrac
          : WarshPageGeometry.versesTopHiddenFrac) *
      canvasH;
  final versesMaxBottom = (showLegend
          ? WarshPageGeometry.versesBottomShownFrac
          : WarshPageGeometry.versesBottomHiddenFrac) *
      canvasH;
  // عامل واحد للعرض والارتفاع: الأصغر من عامل العرض
  // المستهدف وعامل الارتفاع المتاح حتى أقصى أسفل القالب.
  final scale = math.min(
    targetW / versesSrc.width,
    (versesMaxBottom - versesTop) / versesSrc.height,
  );
  final versesDstW = versesSrc.width * scale;
  final versesDstH = versesSrc.height * scale;
  // صفحة قصيرة جدًا (الفاتحة وأمثالها): الآيات تتمركز رأسيًا
  // في المساحة المتاحة بدل لصقها بالأعلى وفراغ ضخم تحتها.
  // حجم الخط نفسه ككل الصفحات (لا تكبير ولا تصغير)،
  // والصفحات العادية تبدأ من موضعها الموحّد كما هي.
  final availableH = versesMaxBottom - versesTop;
  final versesDstTop = versesDstH < availableH * 0.55
      ? versesTop + (availableH - versesDstH) / 2
      : versesTop;
  final versesDst = ui.Rect.fromLTWH(
    (canvasW - versesDstW) / 2,
    versesDstTop,
    versesDstW,
    versesDstH,
  );

  // الترويسة يمينًا، بعامل الآيات نفسه.
  final headerDst = headerSrc.width <= 0 || headerSrc.height <= 0
      ? const ui.Rect.fromLTWH(0, 0, 0, 0)
      : ui.Rect.fromLTWH(
          WarshPageGeometry.headerRightFrac * canvasW - headerSrc.width * scale,
          WarshPageGeometry.headerTopFrac * canvasH,
          headerSrc.width * scale,
          headerSrc.height * scale,
        );

  ui.Rect? legendDst;
  ui.Rect? legendBoxDst;
  if (legendSrc != null) {
    final legendDstW = WarshPageGeometry.versesWidthShownFrac * canvasW;
    final legendDstH = legendSrc.height * legendDstW / legendSrc.width;
    final lineBottom = WarshPageGeometry.legendLineBottomFrac * canvasH;
    final linePad = WarshPageGeometry.legendLinePadFrac * canvasH;
    final legendBottom = lineBottom - linePad;
    legendDst = ui.Rect.fromLTWH(
      WarshPageGeometry.versesMarginShownFrac * canvasW,
      legendBottom - legendDstH,
      legendDstW,
      legendDstH,
    );
    // مستطيل الخطَّين: طرفاهما الأفقيان وموضعاهما
    // الرأسيان (لا جوانب رأسية تُرسم أبدًا).
    legendBoxDst = ui.Rect.fromLTRB(
      WarshPageGeometry.legendLineX0Frac * canvasW,
      legendDst.top - linePad,
      WarshPageGeometry.legendLineX1Frac * canvasW,
      lineBottom,
    );
  }

  return _CanonicalPlacement(
    contentWidth: canvas.width,
    contentHeight: canvas.height,
    scale: scale,
    headerDst: headerDst,
    versesDst: versesDst,
    versesStripHeight: versesDstH,
    legendDst: legendDst,
    legendBoxDst: legendBoxDst,
  );
}

/// يحسب تخطيط صفحة ورش من أبعاد الصفحة وحدود الصندوق
/// وحدود حبر الآيات المقصوصة الفراغ. دالة صرفة لتُختبَر
/// وحدها، على قالب العرض المعتمَد: لا سطر إسلام ويب،
/// والكلمات المفتاحية بين خطّين متوازيين عند إظهارها؛
/// وعند إخفائها (`keywordsShown: false`) لا تُرسم أصلًا
/// وتأخذ الآيات هندسة الإخفاء الأوسع.
EnlargedLayout computeEnlargedLayout({
  required int pageWidth,
  required int pageHeight,
  required LegendBounds legend,
  bool keywordsShown = true,
  double? verseTop,
  double? verseBottom,
  bool legendPresent = true,
}) {
  final stripW = (WarshPageGeometry.stripX1 - WarshPageGeometry.stripX0) *
      pageWidth;
  final headerSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.headerX0 * pageWidth,
    WarshPageGeometry.headerY0 * pageHeight,
    (WarshPageGeometry.headerX1 - WarshPageGeometry.headerX0) * pageWidth,
    (WarshPageGeometry.headerY1 - WarshPageGeometry.headerY0) * pageHeight,
  );
  final vTop = verseTop ?? WarshPageGeometry.stripTop;
  final vBottom = verseBottom ?? legend.top - 0.002;
  final versesSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.stripX0 * pageWidth,
    vTop * pageHeight,
    stripW,
    (vBottom - vTop) * pageHeight,
  );
  // محتوى الكلمات المفتاحية بداخل حدّ صندوق المصدر
  // (0.070–0.924 أفقيًا وحدّاه المكتشفان رأسيًا) بهامش
  // داخلي صغير: حدّ المصدر وجوانبه لا يدخلان القصّ.
  final legendSrc = ui.Rect.fromLTWH(
    0.076 * pageWidth,
    (legend.top + 0.005) * pageHeight,
    (0.918 - 0.076) * pageWidth,
    (legend.bottom - 0.005 - (legend.top + 0.005)) * pageHeight,
  );
  final creditSrc = ui.Rect.fromLTWH(
    WarshPageGeometry.stripX0 * pageWidth,
    (legend.bottom + 0.002) * pageHeight,
    stripW,
    (legend.creditBottom + 0.004 - (legend.bottom + 0.002)) * pageHeight,
  );

  final showLegend = keywordsShown && legendPresent;
  final placed = _placeCanonical(
    pageWidth: pageWidth,
    pageHeight: pageHeight,
    headerSrc: headerSrc,
    versesSrc: versesSrc,
    legendSrc: showLegend ? legendSrc : null,
  );

  return EnlargedLayout(
    contentWidth: placed.contentWidth,
    contentHeight: placed.contentHeight,
    headerSrc: headerSrc,
    headerDst: placed.headerDst,
    versesSrc: versesSrc,
    versesDst: placed.versesDst,
    versesStripHeight: placed.versesStripHeight,
    legendSrc: legendSrc,
    legendDst: placed.legendDst ?? const ui.Rect.fromLTWH(0, 0, 0, 0),
    legendBoxDst:
        placed.legendBoxDst ?? const ui.Rect.fromLTWH(0, 0, 0, 0),
    creditSrc: creditSrc,
    // سطر إسلام ويب محذوف من العرض نهائيًا.
    creditDst: const ui.Rect.fromLTWH(0, 0, 0, 0),
    showLegend: showLegend,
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
    this.legendPresent = true,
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

  /// شريط الآيات (مقصوص الفراغ على حبرها الفعلي).
  final double verseX0;
  final double verseX1;
  final double verseTop;
  final double verseBottom;

  /// صندوق الألوان (null إن لم يوجد في هذه الصفحة أصلًا).
  /// عند فشل كشف حدّيه يُستخدم القالب المقيس هنا حتى تُقصّ
  /// الآيات فوقه دائمًا فلا يظهر عند إخفاء الكلمات
  /// المفتاحية ولو كان حدّه باهتًا.
  final double? legendTop;
  final double? legendBottom;

  /// هل في الصفحة صندوق فعلًا (حبر في شريطه)؟ صفحتان في
  /// المصاحف كلها بلا صندوق ولا تذييل (شعبة 315، خلف
  /// 161 — تدقيق 604×21): لا يُرسم لهما صندوق فارغ عند
  /// الإظهار، لكن الآيات تبقى مقصوصة فوق موضعه القالبي.
  final bool legendPresent;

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
    required this.versesStripHeight,
    this.legendSrc,
    this.legendDst,
    this.legendBoxDst,
    this.footerSrc,
    this.footerDst,
    this.showLegend = true,
  });

  final int contentWidth;
  final int contentHeight;
  final ui.Rect headerSrc;
  final ui.Rect headerDst;
  final ui.Rect? logoSrc;
  final ui.Rect? logoDst;
  final ui.Rect versesSrc;
  final ui.Rect versesDst;
  final double versesStripHeight;
  final ui.Rect? legendSrc;
  final ui.Rect? legendDst;

  /// مستطيل خطَّي الكلمات المفتاحية المتوازيين (طرفاهما
  /// وموضعاهما، بلا جوانب رأسية) عند إظهارها ووجودها.
  final ui.Rect? legendBoxDst;

  /// التذييل (سطر إسلام ويب / رقم الصفحة) محذوف من
  /// العرض: فارغ دائمًا (الحقلان باقيان لتوافق الواجهة).
  final ui.Rect? footerSrc;
  final ui.Rect? footerDst;

  /// هل تُرسم الكلمات المفتاحية في هذا التخطيط.
  final bool showLegend;
}

/// يحسب تخطيط المسار العام من أبعاد الصفحة والهندسة
/// المكتشفة. دالة صرفة لتُختبَر وحدها.
///
/// قالب العرض المعتمَد لكل المصاحف والصفحات، متكيّفًا مع
/// عائلة المصحف: الترويسة يمينًا حيث توجد (شعار إسلام
/// ويب محذوف، والعارية بلا ترويسة)، ولا تذييل. الكلمات
/// المفتاحية بين خطّين متوازيين عند إظهارها ووجودها
/// (العارية: فاتحتها وحدها، وقالون وحفص بلا كلمات
/// أصلًا)؛ وعند إخفائها أو غيابها لا تُرسم وتأخذ الآيات
/// هندسة الإخفاء الأوسع. الزرقاء شريط آياتها أضيق في
/// المصدر فتقيّدها نهاية القالب الرأسية وتتمركز أضيق.
GeneralLayout computeGeneralLayout({
  required int pageWidth,
  required int pageHeight,
  required MushafProfile profile,
  required DetectedPageGeometry geo,
  bool keywordsShown = true,
}) {
  final stripW = (geo.verseX1 - geo.verseX0) * pageWidth;

  double headerW;
  double headerH;
  if (profile.frame == MushafFrameKind.none) {
    headerW = 0;
    headerH = 0;
  } else {
    headerW = (geo.headerX1 - geo.headerX0) * pageWidth;
    headerH = (geo.headerY1 - geo.headerY0) * pageHeight;
  }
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

  ui.Rect? legendSrc;
  if (keywordsShown &&
      geo.legendPresent &&
      geo.legendTop != null &&
      geo.legendBottom != null) {
    // محتوى الكلمات المفتاحية بداخل حدّ صندوق المصدر
    // بهامش داخلي صغير: حدّ المصدر وجوانبه الرأسية لا
    // يدخلان القصّ، ونصّه الملاصق للحدّ لا يُقصّ.
    legendSrc = ui.Rect.fromLTWH(
      profile.legendContentX0 * pageWidth,
      (geo.legendTop! + 0.005) * pageHeight,
      (profile.legendContentX1 - profile.legendContentX0) * pageWidth,
      (geo.legendBottom! - 0.005 - (geo.legendTop! + 0.005)) * pageHeight,
    );
  }

  final placed = _placeCanonical(
    pageWidth: pageWidth,
    pageHeight: pageHeight,
    headerSrc: headerSrc,
    versesSrc: versesSrc,
    legendSrc: legendSrc,
  );

  return GeneralLayout(
    contentWidth: placed.contentWidth,
    contentHeight: placed.contentHeight,
    headerSrc: headerSrc,
    headerDst: placed.headerDst,
    // شعار إسلام ويب محذوف من العرض نهائيًا.
    logoSrc: null,
    logoDst: null,
    versesSrc: versesSrc,
    versesDst: placed.versesDst,
    versesStripHeight: placed.versesStripHeight,
    legendSrc: legendSrc,
    legendDst: placed.legendDst,
    legendBoxDst: placed.legendBoxDst,
    // التذييل محذوف من العرض نهائيًا.
    footerSrc: null,
    footerDst: null,
    showLegend: legendSrc != null,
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
/// رمادية كثيرة. يُبحث عن كل حدّ في نافذة ضيقة حول موضعه
/// المقيس وحده (±0.02) كما في المسار العام — لا مسح مفتوح:
/// سطر آيات كثيف قد تتجاوز بكسلاته الرمادية (حواف الحروف
/// المموّهة عند التصغير) العتبة فيُظنّ حدَّ صندوق، فتُقصّ
/// الآيات فوقه وتختفي أسطر كاملة (ورش 235 عند يوسف على
/// جهازه و546 في التدقيق، 2026-12-21).
/// سطر إسلام ويب تحته مباشرة (نص أزرق/أسود).
/// عند عدم العثور على حدّ يُستخدم موضعه القالبي المقيس
/// (0.833 / 0.919 / 0.949) فلا تفشل الصفحة أبدًا — وهو
/// موضع الصندوق الثابت في المصحف كله (تدقيق 604 صفحة:
/// الحدّ الأعلى المكتشف 0.833 في كل صفحة سليمة).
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

  final threshold = (width * 0.35).round();

  int grayRowCount(int y) {
    var grayCount = 0;
    var base = y * width * 4;
    for (var x = 0; x < width; x++) {
      final r = rgba[base];
      final g = rgba[base + 1];
      final b = rgba[base + 2];
      if (isGray(r, g, b)) grayCount++;
      base += 4;
    }
    return grayCount;
  }

  // كل حدّ في نافذته حول موضعه المقيس حصرًا: الأعلى أول
  // صف رمادي كثيف في نافذته، والأسفل آخر صف في نافذته.
  int? top;
  for (var y = (height * (0.833 - 0.02)).round();
      y <= (height * (0.833 + 0.02)).round();
      y++) {
    if (grayRowCount(y) > threshold) {
      top = y;
      break;
    }
  }
  int? bottom;
  for (var y = (height * (0.919 + 0.02)).round();
      y >= (height * (0.919 - 0.02)).round();
      y--) {
    if (grayRowCount(y) > threshold) {
      bottom = y;
      break;
    }
  }
  if (top == null && bottom == null) return fallback;
  top ??= (height * 0.833).round();
  bottom ??= (height * 0.919).round();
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
  if ((result.top - 0.833).abs() > 0.02 ||
      (result.bottom - 0.919).abs() > 0.02 ||
      result.bottom - result.top < 0.05 ||
      result.bottom - result.top > 0.12 ||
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

/// يبيّض خلفية شريط منقول (الصفحة بيضاء دائمًا) دون مسّ
/// النص: البكسلات شبه المحايدة شبه البيضاء فقط (فرق
/// قنواتها ≤48 وأدناها ≥240، أي ضجيج JPEG) تصبح بيضاء
/// صافية، وما عداها يبقى كما هو تمامًا — الأسود وحواف
/// الحروف المموّهة وعلامات التجويد لا تُمسّ هنا.
/// يعيد القائمة نفسها.
Uint8List applyPageBackground(
    Uint8List rgba, int width, int height, PageRenderOptions options) {
  final bgR = (options.backgroundArgb >> 16) & 0xFF;
  final bgG = (options.backgroundArgb >> 8) & 0xFF;
  final bgB = options.backgroundArgb & 0xFF;
  final n = width * height * 4;
  final len = rgba.length < n ? rgba.length : n;
  for (var i = 0; i + 3 < len; i += 4) {
    final r = rgba[i];
    final g = rgba[i + 1];
    final b = rgba[i + 2];
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    if (mx - mn > 48) continue;
    if (mn >= 240) {
      rgba[i] = bgR;
      rgba[i + 1] = bgG;
      rgba[i + 2] = bgB;
    } else {
      rgba[i] = (bgR * r / 255).round();
      rgba[i + 1] = (bgG * g / 255).round();
      rgba[i + 2] = (bgB * b / 255).round();
    }
  }
  return rgba;
}

/// يقوّي ألوان علامات التجويد في بكسلات RGBA خام (في
/// موضعها): كل بكسل ملوّن (فرق قنواته أكبر من الحدّ)
/// تزداد درجة تشبّعه ويُغمَّق قليلًا؛ الأسود والأبيض
/// والرمادي (فرق قنواتها صغير) لا تُمسّ. التشبع يُخفَّف
/// عند الحاجة حتى لا تتجاوز أي قناة 255 فتُقصّ وتتغيّر
/// درجة اللون. يعيد القائمة نفسها.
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
    var effSat = sat;
    if (mx > mean) {
      // أقصى تشبّع لا يدفع أعلى قناة فوق 255 بعد التغميق.
      final cap = (255 / dark - mean) / (mx - mean);
      if (cap < effSat) effSat = cap < 1 ? 1 : cap;
    }
    rgba[i] = ((mean + (r - mean) * effSat) * dark)
        .clamp(0, 255)
        .round();
    rgba[i + 1] = ((mean + (g - mean) * effSat) * dark)
        .clamp(0, 255)
        .round();
    rgba[i + 2] = ((mean + (b - mean) * effSat) * dark)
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

/// يقصّ [src] من [full] بحجم الوجهة، ويلوّن خلفيته
/// بلون خلفية الصفحة ويقوّي ألوان التجويد فيه (إلا إن
/// أُلغيت التقوية للترويسة). المصدر يُقصّ داخل حدود
/// الصورة حتى لا يفشل شريط تجاوز حدًّا ببكسلات قليلة.
/// عند أي فشل في المعالجة يعيد الشريط كما هو (لا null).
Future<ui.Image?> _processedStrip(
  ui.Image full,
  ui.Rect src,
  int dstW,
  int dstH,
  PageRenderOptions options, {
  bool boostColors = true,
  bool whitenLegendBackground = false,
}) async {
  if (dstW <= 0 || dstH <= 0) return null;
  final clamped = ui.Rect.fromLTRB(
    src.left.clamp(0, full.width.toDouble()),
    src.top.clamp(0, full.height.toDouble()),
    src.right.clamp(0, full.width.toDouble()),
    src.bottom.clamp(0, full.height.toDouble()),
  );
  if (clamped.width <= 0 || clamped.height <= 0) return null;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  // المصدر والوجهة على حدود بكسل صحيحة لنسخ 1:1 حاد.
  final rsrc = _pixelRect(clamped);
  // إذا كان حجم الوجهة المطلوب مساويًا لحجم المصدر (±1 بكسل
  // من التقريب) فانسخ 1:1 تمامًا بدل إعادة التحجيم — أي فرق
  // بكسل واحد يجعل Skia يعيد تحجيم الشريط فيضبّب الحروف.
  // (الصندوق يُصغَّر عمدًا لعرض النص: فرقه كبير فلا يمسّه
  // هذا الشرط، وترشيحه عالي الجودة فلا يتكسّر.)
  final w = (dstW - rsrc.width).abs() <= 1 ? rsrc.width.round() : dstW;
  final h = (dstH - rsrc.height).abs() <= 1 ? rsrc.height.round() : dstH;
  canvas.drawImageRect(
    full,
    rsrc,
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    // النسخ 1:1 بلا أي ترشيح: `FilterQuality.high` يعيد
    // أخذ العيّنات حتى عند الحجم نفسه فيضبّب الحروف
    // (قيس: متوسط تدرّج الآيات يهبط نحو 5% في المرور
    // الواحد عند 2480، ونحو 18% عند 1440 بعد المرورين).
    // الترشيح العالي للتحجيم الفعلي وحده (صندوق الألوان
    // يُصغَّر لعرض النص).
    ui.Paint()
      ..filterQuality = (w == rsrc.width.round() &&
              h == rsrc.height.round())
          ? ui.FilterQuality.none
          : ui.FilterQuality.high,
  );
  final picture = recorder.endRecording();
  ui.Image strip;
  try {
    // حجم الصورة هو حجم الرسم الفعلي تمامًا: لا قصّ لبكسل
    // أخير ولا شريط فارغ.
    strip = await picture.toImage(w, h);
  } finally {
    picture.dispose();
  }
  try {
    final data = await strip.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return strip;
    final bytes = data.buffer.asUint8List();
    applyPageBackground(bytes, w, h, options);
    if (whitenLegendBackground) {
      // شريط الكلمات وحده: (1) مسح البكسلات المحايدة في
      // حواف الشريط (2.5% أفقيًا و8% رأسيًا) فيزول ما
      // تبقّى من جوانب صندوق المصدر وزواياه المنحنية دون
      // مسّ النقاط الملوّنة عند الحافة (وردية خلف) ولا
      // النص؛ (2) تبييض المحايدة الفاتحة؛ (3) إزالة
      // النقط الرمادية المعزولة (خلفية صندوق الدوري
      // الكسائي منقّطة) دون مسّ حروف النص المتصلة.
      final bg = options.backgroundArgb;
      final src = Uint8List.fromList(bytes);
      bool neutralAt(int x, int y, int mnMin, int mnMax) {
        if (x < 0 || y < 0 || x >= w || y >= h) return true;
        final i = (y * w + x) * 4;
        final r = src[i], g = src[i + 1], b = src[i + 2];
        final mn = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final mx = r > g ? (r > b ? r : b) : (g > b ? g : b);
        return mx - mn <= 48 && mn >= mnMin && mn <= mnMax;
      }

      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final edge = x < w * 0.025 ||
              x >= w * 0.975 ||
              y < h * 0.08 ||
              y >= h * 0.92;
          var whiten = neutralAt(x, y, 190, 255) ||
              (edge && neutralAt(x, y, 0, 255));
          if (!whiten && neutralAt(x, y, 0, 199)) {
            var light = 0;
            for (var dy = -1; dy <= 1; dy++) {
              for (var dx = -1; dx <= 1; dx++) {
                if ((dx != 0 || dy != 0) &&
                    neutralAt(x + dx, y + dy, 200, 255)) {
                  light++;
                }
              }
            }
            whiten = light >= 6;
          }
          if (whiten) {
            bytes[i] = (bg >> 16) & 0xFF;
            bytes[i + 1] = (bg >> 8) & 0xFF;
            bytes[i + 2] = bg & 0xFF;
          }
        }
      }
    }
    if (boostColors) boostTajwidColors(bytes, w, h);
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(bytes, w, h, ui.PixelFormat.rgba8888,
        (img) => completer.complete(img));
    final processed = await completer.future;
    strip.dispose();
    return processed;
  } catch (_) {
    return strip;
  }
}

/// يرسم شريطًا معالَجًا في موضعه بحجمه الفعلي (1:1).
/// بلا ترشيح: الحجم هو حجم الشريط نفسه تمامًا، وأي
/// ترشيح عالٍ هنا يعيد أخذ العيّنات فيضبّب الحروف
/// (انظر `_processedStrip`).
void _drawStrip(ui.Canvas canvas, ui.Image strip, ui.Rect dst) {
  final d = _pixelRect(dst);
  canvas.drawImageRect(
    strip,
    ui.Rect.fromLTWH(
        0, 0, strip.width.toDouble(), strip.height.toDouble()),
    ui.Rect.fromLTWH(d.left, d.top, strip.width.toDouble(),
        strip.height.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.none,
  );
}


/// الإطار الأسود منحني الزوايا حول اللوحة كلها، على
/// قالب العرض المعتمَد: بداخل 0.005 من عرضها، نصف قطر
/// زواياه 0.0151 وسمك خطه 0.0014 من العرض.
void drawBlackCurvedBorder(
    ui.Canvas canvas, double contentWidth, double contentHeight) {
  final inset = WarshPageGeometry.borderInsetFrac * contentWidth;
  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(
          inset, inset, contentWidth - 2 * inset, contentHeight - 2 * inset),
      ui.Radius.circular(WarshPageGeometry.borderRadiusFrac * contentWidth),
    ),
    ui.Paint()
      ..color = const ui.Color(0xFF000000)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = WarshPageGeometry.borderStrokeFrac * contentWidth
      ..isAntiAlias = true,
  );
}

/// خطّا الكلمات المفتاحية: خطّان أسودان مستقيمان
/// متوازيان فوق محتواها وتحته (0.030–0.970 من عرض
/// اللوحة)، بلا صندوق وبلا جوانب رأسية. [box] مستطيل
/// الخطَّين: طرفاهما الأفقيان وموضعاهما الرأسيان.
void drawKeywordsParallelLines(ui.Canvas canvas, ui.Rect box) {
  if (box.width <= 0 || box.height <= 0) return;
  final canvasW = box.width /
      (WarshPageGeometry.legendLineX1Frac - WarshPageGeometry.legendLineX0Frac);
  final paint = ui.Paint()
    ..color = const ui.Color(0xFF000000)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = WarshPageGeometry.legendLineStrokeFrac * canvasW
    ..isAntiAlias = true;
  canvas.drawLine(
      ui.Offset(box.left, box.top), ui.Offset(box.right, box.top), paint);
  canvas.drawLine(
      ui.Offset(box.left, box.bottom), ui.Offset(box.right, box.bottom), paint);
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

/// يعيد صياغة صورة صفحة ورش (JPEG) بخط أكبر، أو null عند
/// فشل بنيوي (فيستخدم القارئ الصورة الأصلية).
///
/// العرض على قالب العرض المعتمَد: لوحة بيضاء بنسبة
/// 3633/6058، إطار أسود منحني بداخل 0.005 من عرضها،
/// ترويسة يمينًا، آيات شريطًا كاملًا بعامل تناسبي واحد،
/// وكلمات مفتاحية بين خطّين متوازيين عند إظهارها ولا
/// تُرسم أصلًا عند إخفائها، بلا إطار أخضر وبلا سطر
/// إسلام ويب. `ringImage` لم يعد يُستخدم
/// (الإطار الأخضر محذوف) وباقٍ في التوقيع لتوافق
/// المستدعين.
/// الخيارات تُقرأ من SharedPreferences إن لم تُمرَّر.
Future<Uint8List?> enlargeWarshPage(
  Uint8List jpegBytes,
  ui.Image? ringImage, {
  PageRenderOptions? options,
}) async {
  final opts = options ?? await PageRenderOptionsStore.load();
  ui.Image? full;
  ui.Image? small;
  ui.Image? out;
  ui.Picture? picture;
  ui.Image? headerImage;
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
    final rgbaBytes = rgba.buffer.asUint8List();
    final legend =
        detectLegendBounds(rgbaBytes, small.width, small.height);
    // قصّ فراغ الآيات فوق الصندوق حصرًا: لا يدخل الصندوق
    // ولا سطر إسلام ويب شريط الآيات أبدًا، فلا يظهران
    // عند إغلاق الكلمات المفتاحية.
    final trim = inkRowBounds(
        rgbaBytes,
        small.width,
        small.height,
        WarshPageGeometry.stripX0,
        WarshPageGeometry.stripX1,
        WarshPageGeometry.stripTop,
        legend.top - 0.004);
    final legendPresent = _bandHasInk(rgbaBytes, small.width, small.height,
        legend.top, legend.bottom, WarshPageGeometry.legendX0,
        WarshPageGeometry.legendX1);

    final layout = computeEnlargedLayout(
      pageWidth: pageW,
      pageHeight: pageH,
      legend: legend,
      keywordsShown: opts.keywordsShown,
      verseTop: trim?.$1,
      verseBottom: trim?.$2,
      legendPresent: legendPresent,
    );
    if (layout.contentWidth <= 0 || layout.contentHeight <= 0) return null;

    headerImage = await _processedStrip(
        full,
        layout.headerSrc,
        layout.headerDst.width.round(),
        layout.headerDst.height.round(),
        opts,
        boostColors: false);
    versesImage = await _processedStrip(full, layout.versesSrc,
        layout.versesDst.width.round(), layout.versesStripHeight.round(),
        opts);
    if (layout.showLegend) {
      legendImage = await _processedStrip(full, layout.legendSrc,
          layout.legendDst.width.round(), layout.legendDst.height.round(), opts,
          whitenLegendBackground: true);
    }
    if (versesImage == null) return null;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      ui.Paint()..color = ui.Color(opts.backgroundArgb),
    );
    if (headerImage != null) {
      _drawStrip(canvas, headerImage, layout.headerDst);
    }
    // شريط الآيات كاملًا كما هو: بلا تقطيع أسطر ولا توزيع فجوات.
    _drawStrip(canvas, versesImage, layout.versesDst);
    if (legendImage != null && layout.showLegend) {
      _drawStrip(canvas, legendImage, layout.legendDst);
      drawKeywordsParallelLines(canvas, layout.legendBoxDst);
    }
    drawBlackCurvedBorder(canvas, layout.contentWidth.toDouble(),
        layout.contentHeight.toDouble());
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
    headerImage?.dispose();
    versesImage?.dispose();
    legendImage?.dispose();
  }
}

/// هل في شريط (كسور من أبعاد الصفحة) حبر معتبر؟ يُستخدم
/// للتمييز بين صندوق كلمات مفتاحية باهت الحدّ وصفحة بلا
/// صندوق أصلًا: الأول شريطه مليء بنص الصندوق، والثاني خالٍ.
bool _bandHasInk(Uint8List rgba, int width, int height, double y0f,
    double y1f, double x0f, double x1f) {
  final x0 = (x0f * width).round().clamp(0, width - 1);
  final x1 = (x1f * width).round().clamp(0, width);
  final y0 = (y0f * height).round().clamp(0, height - 1);
  final y1 = (y1f * height).round().clamp(0, height);
  if (x1 <= x0 || y1 <= y0) return false;
  var ink = 0;
  var inkRows = 0;
  for (var y = y0; y < y1; y++) {
    var rowInk = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        rowInk++;
      }
      base += 4;
    }
    ink += rowInk;
    if (rowInk >= 3) inkRows++;
  }
  final area = (x1 - x0) * (y1 - y0);
  // نص صندوق حقيقي: حبر منتشر على صفوف كثيرة، لا بقع
  // عابرة من إطار أو زخرفة.
  return ink > area * 0.002 && inkRows > (y1 - y0) * 0.25;
}

/// أول وآخر صف حبر داخل منطقة (كسور من أبعاد الصفحة)،
/// بهامش صغير حولهما ومقصوصين على حدود المنطقة — لقصّ
/// فراغات الآيات العليا والسفلى في المصدر فتبدأ الآيات
/// في موضعها الموحَّد ولا تنزل الصفحات القصيرة (الفاتحة،
/// أول البقرة، أوائل السور) ولا يعلوها فراغ كبير.
/// يرجع null إن خلت المنطقة من حبر معتبر.
(double, double)? inkRowBounds(Uint8List rgba, int width, int height,
    double x0f, double x1f, double y0f, double y1f) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  final x0 = (x0f * width).round().clamp(0, width - 1);
  final x1 = (x1f * width).round().clamp(0, width);
  final y0 = (y0f * height).round().clamp(0, height - 1);
  final y1 = (y1f * height).round().clamp(0, height);
  if (x1 <= x0 || y1 <= y0) return null;
  int? first;
  int? last;
  for (var y = y0; y < y1; y++) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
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
  final top = math.max(y0f, first / height - 0.004);
  final bottom = math.min(y1f, last / height + 0.004);
  if (bottom - top < 0.02) return null;
  return (top, bottom);
}

/// يكشف صندوق ألوان عارضًا أسفل صفحة عارية (الفاتحة في
/// خمسة من المصاحف الستة العارية؛ حفص بلا صندوق).
///
/// الصندوق شريط عريض منفصل: حدّاه الأفقيان صفّا حبر
/// كثيفان، وبينه وبين آخر آيات فوقه فجوة كبيرة (قيسَت
/// 0.18–0.27 من الارتفاع في صفحات الفاتحة الخمس).
/// الآيات التي تنزل إلى أسفل الصفحة في صفحات أخرى
/// (حتى 0.86) فجوتها عن السطر قبلها فجوة أسطر عادية
/// (~0.02) فلا تُخلط بالصندوق ولا تُقصّ أبدًا — تدقيق
/// 604 صفحة لكل مصحف عارٍ.
({double top, double bottom})? detectOccasionalLegendBounds(
    Uint8List rgba, int width, int height, MushafProfile profile) {
  if (!profile.occasionalLegend ||
      width <= 0 ||
      height <= 0 ||
      rgba.length < width * height * 4) {
    return null;
  }
  final x0 = (0.07 * width).round();
  final x1 = (0.93 * width).round();
  final zoneTop = (0.83 * height).round();
  final zoneBottom = (0.93 * height).round();
  int? first;
  int? last;
  var maxRowInk = 0;
  var minCol = x1;
  var maxCol = x0;
  for (var y = zoneTop; y < zoneBottom; y++) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      // حدّ الصندوق الرمادي الباهت (دوري أبي عمرو وذكوان
      // في الفاتحة) لا يبلغ عتبة الحبر عند التصغير، وحدّه
      // السفلي أبهت من عتبة الحدّ نفسها (رمادي فاتح حتى
      // 242) فيُحسب به أيضًا وإلا قُصّت النقاط من أسفل.
      final r = rgba[base], g = rgba[base + 1], b = rgba[base + 2];
      final mn = r < g ? (r < b ? r : b) : (g < b ? g : b);
      final mx = r > g ? (r > b ? r : b) : (g > b ? g : b);
      if (_isInkPixel(r, g, b) ||
          _isBorderPixel(r, g, b) ||
          (mx - mn <= 18 && mn >= 105 && mn < 242)) {
        count++;
        if (x < minCol) minCol = x;
        if (x > maxCol) maxCol = x;
      }
      base += 4;
    }
    if (count >= 3) {
      first ??= y;
      last = y;
      if (count > maxRowInk) maxRowInk = count;
    }
  }
  if (first == null || last == null) return null;
  final topF = first / height;
  final bottomF = last / height;
  if (bottomF - topF < 0.02 || bottomF - topF > 0.08) return null;
  // حدّ أفقي كثيف وعرض صندوق حقيقي، لا سطر آيات قصير.
  if (maxRowInk < width * 0.30) return null;
  if (maxCol - minCol < width * 0.55) return null;
  // فجوة كبيرة عن آخر حبر فوقه (الآيات): صندوق منفصل،
  // لا سطر آيات أخير نازل.
  var prevInk = -1;
  for (var y = zoneTop - 1; y >= (0.02 * height).round(); y--) {
    var count = 0;
    var base = (y * width + x0) * 4;
    for (var x = x0; x < x1; x++) {
      if (_isInkPixel(rgba[base], rgba[base + 1], rgba[base + 2])) {
        count++;
        if (count >= 3) break;
      }
      base += 4;
    }
    if (count >= 3) {
      prevInk = y;
      break;
    }
  }
  if (prevInk >= 0 && first - prevInk < height * 0.07) return null;
  return (top: topF, bottom: bottomF);
}

/// يكشف هندسة صفحة واحدة من نسختها المصغّرة (بكسلات RGBA
/// خام): الترويسة والصندوق والتذييل وحدود حبر الآيات
/// المقصوصة الفراغ. دالة صرفة لتُختبَر وتُستخدم في
/// التحقق من المخرجات. يرجع null عند فشل بنيوي
/// (فيستخدم القارئ الأصل).
///
/// قاعدة الإخفاء الصارمة: الآيات تُقصّ دائمًا فوق موضع
/// الصندوق (المكتشف أو القالبي عند بهت حدّه) وفوق
/// التذييل، فلا يدخل الصندوق ولا التذييل شريط الآيات
/// أبدًا — وبذلك يختفيان عند إغلاق الكلمات المفتاحية
/// في كل المصاحف والصفحات، بما فيها «المكسورة» التي
/// لا يُكتشف حدّ صندوقها.
DetectedPageGeometry? detectPageGeometry(
    Uint8List rgba, int width, int height, MushafProfile profile,
    {int? page}) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return null;
  }
  if (profile.frame == MushafFrameKind.none) {
    // بلا إطار: صندوق الفاتحة العارض أولًا (إن وجد)،
    // فتُقصّ الآيات فوقه؛ وإلا الآيات حتى آخر حبرها
    // ولو نزل إلى 0.86.
    // صندوق العارية في الفاتحة وحدها: صفحة معلومة غير
    // الأولى لا يُبحث فيها عنه أصلًا.
    final legend = (page == null || page == 1)
        ? detectOccasionalLegendBounds(rgba, width, height, profile)
        : null;
    final zoneBottom = legend == null ? 0.96 : legend.top - 0.01;
    final trim = inkRowBounds(rgba, width, height, profile.verseX0,
        profile.verseX1, 0.02, zoneBottom);
    final vy0 = trim?.$1 ?? 0.12;
    final vy1 = trim?.$2 ?? 0.80;
    if (vy1 - vy0 < 0.04) return null;
    // توسيع أفقي عند الحاجة فقط (زخرفة عنوان تتجاوز
    // الشريط القالبي) — عرض الشريط ثابت فلا يتغير حجم
    // الخط بين الصفحات القصيرة والطويلة.
    final (vx0, vx1) =
        expandVerseX(rgba, width, height, profile, vy0, vy1);
    if (vx1 - vx0 < 0.25) return null;
    return DetectedPageGeometry(
      headerX0: 0, headerX1: 0, headerY0: 0, headerY1: 0,
      verseX0: vx0, verseX1: vx1,
      verseTop: vy0, verseBottom: vy1,
      legendTop: legend?.top,
      legendBottom: legend?.bottom,
      legendPresent: legend != null,
      footerBottom: legend?.bottom ?? 0,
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
  // الصندوق والتذييل. عند فشل كشف حدّي الصندوق يُستخدم
  // القالب المقيس دائمًا حدًّا لقصّ الآيات فوقه — حتى لو
  // خلا شريطه من الحبر (صفحتا شعبة 315 وخلف 161 بلا
  // صندوق أصلًا) — فلا يظهر صندوق باهت الحدّ عند إغلاق
  // الكلمات المفتاحية، ولا يُرسم صندوق فارغ عند فتحها.
  double? legTop;
  double? legBottom;
  var legendPresent = false;
  var legendDetected = false;
  var footerBottom = profile.creditBottom;
  if (profile.hasLegend) {
    final detected =
        detectLegendBoundsGeneralized(rgba, width, height, profile);
    if (detected != null) {
      legTop = detected.top;
      legBottom = detected.bottom;
      footerBottom = detected.footerBottom;
      legendPresent = true;
      legendDetected = true;
    } else {
      legTop = profile.legendTop;
      legBottom = profile.legendBottom;
      footerBottom = profile.creditBottom;
      legendPresent = _bandHasInk(rgba, width, height, profile.legendTop,
          profile.legendBottom, profile.legendX0, profile.legendX1);
    }
  }
  // منطقة الآيات: تحت الترويسة (والشعار في الزرقاء)
  // وفوق الصندوق أو التذييل حصرًا. هامش قصّ أوسع قليلًا
  // عند القالب الاحتياطي حتى لا يلتصق حدّ باهت بالآيات.
  var zoneTop = hy1;
  if (profile.hasLogo && zoneTop < profile.logoY1) {
    zoneTop = profile.logoY1 + 0.002;
  }
  final zoneBottom = profile.hasLegend
      ? legTop! - (legendDetected ? 0.002 : 0.006)
      : profile.footerTop;
  if (zoneBottom - zoneTop < 0.05) return null;
  // توسيع شريط الآيات أفقيًا عند الحاجة (زخرفة عنوان)،
  // ثم قصّ فراغيه الرأسيين على حبر الآيات الفعلي.
  final (vx0, vx1) =
      expandVerseX(rgba, width, height, profile, zoneTop, zoneBottom);
  final trim =
      inkRowBounds(rgba, width, height, vx0, vx1, zoneTop, zoneBottom);
  final verseTop = trim?.$1 ?? zoneTop;
  final verseBottom = trim?.$2 ?? zoneBottom;
  if (verseBottom - verseTop < 0.04) return null;
  return DetectedPageGeometry(
    headerX0: hx0, headerX1: hx1, headerY0: hy0, headerY1: hy1,
    logoX0: profile.hasLogo ? profile.logoX0 : null,
    logoX1: profile.hasLogo ? profile.logoX1 : null,
    logoY0: profile.hasLogo ? profile.logoY0 : null,
    logoY1: profile.hasLogo ? profile.logoY1 : null,
    verseX0: vx0, verseX1: vx1,
    verseTop: verseTop, verseBottom: verseBottom,
    legendTop: legTop, legendBottom: legBottom,
    legendPresent: legendPresent,
    footerBottom: footerBottom,
  );
}

/// يعيد صياغة صورة صفحة أي مصحف (JPEG) بخط أكبر، أو null
/// عند فشل بنيوي (فيستخدم القارئ الصورة الأصلية).
///
/// العرض على قالب العرض المعتمَد لكل المصاحف والصفحات،
/// متكيّفًا مع عائلتها: لوحة بيضاء بنسبة 3633/6058،
/// إطار أسود منحني، ترويسة يمينًا حيث توجد (العارية
/// بلا ترويسة)، آيات شريطًا كاملًا بعامل تناسبي واحد،
/// وكلمات مفتاحية بين خطّين متوازيين عند إظهارها
/// (`keywords_shown`) ووجودها (العارية فاتحتها وحدها،
/// وقالون وحفص بلا كلمات أصلًا)؛ وإن أُخفيت أو غابت لم
/// تُرسم وأخذت الآيات هندسة الإخفاء الأوسع. بلا إطار
/// أخضر/نجوم وبلا سطر/شعار إسلام ويب. ورش يمرّ بمساره الخاص
/// (`enlargeWarshPage`) وباقي المصاحف بالمسار العام.
/// `greenRing`/`starRing` لم يعودا يُستخدمان (الإطارات
/// المزخرفة محذوفة) وباقيان في التوقيع لتوافق المستدعين؛
/// غيابهما لم يعد يُفشل الصفحة. الخيارات تُقرأ من
/// SharedPreferences إن لم تُمرَّر.
Future<Uint8List?> enlargeMushafPage(
  String bookId,
  Uint8List jpegBytes, {
  required ui.Image? greenRing,
  required ui.Image? starRing,
  PageRenderOptions? options,
  int? page,
}) async {
  final profile = mushafProfileFor(bookId);
  if (profile == null) return null;
  final opts = options ?? await PageRenderOptionsStore.load();
  if (bookId == 'warsh') {
    return enlargeWarshPage(jpegBytes, greenRing, options: opts);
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

    final geo = detectPageGeometry(rgba, sw, sh, profile, page: page);
    if (geo == null) return null;
    // يُنتظَر التركيب هنا لا يُرجَع مستقبله مباشرةً: إرجاع
    // مستقبل دون await كان يشغّل finally (والتخلص من full)
    // قبل انتهاء التركيب.
    final result =
        await _composeGeneral(full, pageW, pageH, profile, geo, opts);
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
  PageRenderOptions options,
) async {
  ui.Image? out;
  ui.Picture? picture;
  ui.Image? headerImage;
  ui.Image? versesImage;
  ui.Image? legendImage;
  try {
    final layout = computeGeneralLayout(
      pageWidth: pageW,
      pageHeight: pageH,
      profile: profile,
      geo: geo,
      keywordsShown: options.keywordsShown,
    );
    if (layout.contentWidth <= 0 ||
        layout.contentHeight <= 0 ||
        layout.contentWidth > pageW ||
        layout.versesSrc.height <= 0 ||
        layout.versesDst.height <= 0) {
      return null;
    }

    if (profile.frame != MushafFrameKind.none) {
      headerImage = await _processedStrip(
          full,
          layout.headerSrc,
          layout.headerDst.width.round(),
          layout.headerDst.height.round(),
          options,
          boostColors: false);
    }
    versesImage = await _processedStrip(full, layout.versesSrc,
        layout.versesDst.width.round(), layout.versesStripHeight.round(),
        options);
    if (layout.legendSrc != null && layout.legendDst != null) {
      legendImage = await _processedStrip(full, layout.legendSrc!,
          layout.legendDst!.width.round(), layout.legendDst!.height.round(),
          options,
          whitenLegendBackground: true);
    }
    // فشل شريط الآيات وحده يُسقط الصفحة؛ فشل الترويسة أو
    // الصندوق لا يكسر الصفحة كلها.
    if (versesImage == null) return null;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, layout.contentWidth.toDouble(),
          layout.contentHeight.toDouble()),
      ui.Paint()..color = ui.Color(options.backgroundArgb),
    );
    if (headerImage != null) {
      _drawStrip(canvas, headerImage, layout.headerDst);
    }
    // شريط الآيات كاملًا كما هو: بلا تقطيع أسطر ولا توزيع فجوات.
    _drawStrip(canvas, versesImage, layout.versesDst);
    if (legendImage != null && layout.legendDst != null) {
      _drawStrip(canvas, legendImage, layout.legendDst!);
      if (layout.legendBoxDst != null) {
        drawKeywordsParallelLines(canvas, layout.legendBoxDst!);
      }
    }
    drawBlackCurvedBorder(canvas, layout.contentWidth.toDouble(),
        layout.contentHeight.toDouble());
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
    headerImage?.dispose();
    versesImage?.dispose();
    legendImage?.dispose();
  }
}
