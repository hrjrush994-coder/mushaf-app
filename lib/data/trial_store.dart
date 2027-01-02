// حفظ النسخة التجريبية: آخر صفحة، العلامات الأربع العامة،
// وخيار عند فتح التطبيق. كلها في SharedPreferences الخاصة
// بالنسخة التجريبية (Bundle ID مختلف) فلا تمسّ الأساسية.

import 'dart:ui' show Rect, Size;

import 'package:shared_preferences/shared_preferences.dart';

/// عدد صفحات الجزء الأول لقالون في النسخة التجريبية.
const int trialPageCount = 21;

/// مسار صورة صفحة (1..21).
String trialPageAsset(int page) =>
    'assets/pages/qaloon-juz1/p${page.toString().padLeft(2, '0')}.webp';

/// اسم السورة لصفحة من الجزء الأول (الفاتحة ص1، البقرة 2–21).
String trialSurahForPage(int page) => page <= 1 ? 'الفاتحة' : 'البقرة';

/// أبعاد صورة صفحة قالون الأصلية (2480×3340) ونسبتها.
const Size qaloonPageSourceSize = Size(2480, 3340);

/// الصفحة تُعرض كاملة كما هي: الإطار الأخضر بكامله
/// والهوامش كلها، بلا أي قصّ عند العرض (قرار يوسف في
/// 2.15.2 بعد رفض قصّ الإطار في 2.15.1). المستطيل
/// المعروض هو الصورة كلها (0–1 في الاتجاهين).
const Rect qaloonPageFullRect = Rect.fromLTRB(0, 0, 1, 1);

/// نسبة عرض الصفحة الكاملة إلى طولها (نسبة المصدر نفسها).
double get qaloonPageDisplayAspect =>
    qaloonPageSourceSize.width / qaloonPageSourceSize.height;

/// حجم الصفحة المعروضة: بعرض الشاشة (اختيار يوسف رقم 1)
/// وطولها تناسبيًا، فتبقى الفراغات أعلىها وأسفلها بلون
/// الخلفية المختار. الاستثناء الوحيد مساحة أقصر من طول
/// الصفحة بعرض الشاشة (وضع أفقي مثلًا): تُصغَّر تناسبيًا
/// حتى يظهر الإطار كاملًا، فلا يُقصّ شيء أبدًا ولا مطّ.
Size qaloonPageDisplaySize(Size area) {
  if (area.width <= 0 || area.height <= 0) return Size.zero;
  final byWidth = Size(area.width, area.width / qaloonPageDisplayAspect);
  return byWidth.height <= area.height
      ? byWidth
      : Size(area.height * qaloonPageDisplayAspect, area.height);
}

/// نسخ تكبير قالون في التجريبي (طلب يوسف 2027-01-02):
/// أربع نسخ مسماة يجربها ويختار، كلها تكبير تناسبي بلا
/// مطّ أبدًا، ونسخة واحدة حولها بلر. النص القرآني في
/// الصورة كما هو؛ يتغير مقاس العرض فقط.
enum QaloonSizeCopy {
  full('قالون ١ — كامل الإطار', 'بعرض الشاشة، الإطار الأخضر كامل بلا قصّ'),
  medium('قالون ٢ — مكبّر وسط', 'أكبر من عرض الشاشة قليلًا، فراغ أقل أعلى وأسفل'),
  fillHeight(
      'قالون ٣ — ملء الارتفاع', 'يملأ المساحة بين الشريطين طولًا بالكامل'),
  fillBlur('قالون ٤ — ملء الارتفاع مع بلر',
      'ملء الارتفاع، وحول الصفحة بلر ناعم كمرآة');

  const QaloonSizeCopy(this.label, this.description);

  final String label;
  final String description;

  /// هل حول هذه النسخة بلر؟ نسخة واحدة فقط.
  bool get hasBlur => this == QaloonSizeCopy.fillBlur;
}

/// مقاس عرض الصفحة لنسخة تكبير بعينها داخل مساحة القارئ
/// بين الشريطين. [QaloonSizeCopy.full] كامل الإطار بعرض
/// الشاشة؛ والوسط أكبر تناسبيًا؛ وملء الارتفاع (والبلر)
/// بطول المساحة كله فيقل الفراغ أعلى وأسفل إلى صفر
/// وتتجاوز الصفحة عرض الشاشة تناسبيًا (تجربة يختار منها).
Size qaloonPageDisplaySizeFor(Size area, QaloonSizeCopy copy) {
  if (area.width <= 0 || area.height <= 0) return Size.zero;
  switch (copy) {
    case QaloonSizeCopy.full:
      return qaloonPageDisplaySize(area);
    case QaloonSizeCopy.medium:
      final width = area.width * 1.14;
      return Size(width, width / qaloonPageDisplayAspect);
    case QaloonSizeCopy.fillHeight:
    case QaloonSizeCopy.fillBlur:
      return Size(area.height * qaloonPageDisplayAspect, area.height);
  }
}

/// عنصر واحد في شريط «الكلمات المفتاحية» الأصلي لمصحف:
/// اسم الحكم ولون نقطته كما في مصدر المصحف نفسه. كل مصحف
/// له شريطه الخاص بعناصره وألوانه، ولا يُنقل شريط مصحف
/// إلى آخر أبدًا.
class KeywordItem {
  const KeywordItem(this.label, this.colorValue);

  final String label;

  /// لون النقطة (ARGB) كما هو في حبر صفحات المصحف.
  final int colorValue;
}

/// شريط قالون الأصلي بعناصره الثلاثة كما عرّفها مصدره
/// من الأول: «تعريف المصحف / مصطلحات الرسم والضبط» في
/// ملف التعريف المرافق لمصحف قالون عند الشبكة الإسلامية
/// (info.pdf في مجلد qaloon نفسه الذي جاء منه
/// mushaf-01-qaloon.pdf): الكلمة المخالفة لرواية حفص
/// باللون الوردي، والإدغام بالأزرق، والإمالة بالأحمر
/// (وليس لقالون إمالة كبرى غير حرف «هار»). الألوان هنا
/// هي ألوان الحبر الفعلية في صفحات قالون: وردي
/// #FE00FE وأزرق #0000FE وأحمر #FE0000. ليس هذا شريط
/// ورش (لا مد بدل ولا راءات مرققة ولا لامات مغلظة ولا
/// تقليل ولا صلة ميم جمع ولا مد لين) — تلك لورش وحده.
const List<KeywordItem> qaloonKeywords = <KeywordItem>[
  KeywordItem('الحرف المخالف لحفص', 0xFFFE00FE),
  KeywordItem('الإدغام', 0xFF0000FE),
  KeywordItem('الإمالة', 0xFFFE0000),
];

/// هل يُعرض الشريط الآن؟ لقالون شريط أصلي، فيُعرض متى
/// كان خيار «الكلمات المفتاحية» في الإعدادات مفتوحًا،
/// ويختفي بإغلاقه.
bool keywordsStripVisible(bool shown) => shown;

enum LaunchMode { home, lastPosition }

class TrialStore {
  static const String _lastPageKey = 'trial_last_page';
  static const String _launchModeKey = 'launch_mode';

  /// أسماء العلامات الأربع العامة كما في الأساسية.
  static const List<String> markNames = <String>[
    'علامة 1',
    'علامة 2',
    'الورد',
    'الإجازة',
  ];

  static String _markKey(int index) => 'trial_mark_$index';

  static Future<int?> lastPage() async {
    final prefs = await SharedPreferences.getInstance();
    final page = prefs.getInt(_lastPageKey);
    if (page == null || page < 1 || page > trialPageCount) return null;
    return page;
  }

  static Future<void> setLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page.clamp(1, trialPageCount));
  }

  static Future<void> clearLastPage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastPageKey);
  }

  /// العلامات المحفوظة: فهرس العلامة -> رقم الصفحة.
  static Future<Map<int, int>> marks() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <int, int>{};
    for (var i = 0; i < markNames.length; i++) {
      final page = prefs.getInt(_markKey(i));
      if (page != null && page >= 1 && page <= trialPageCount) {
        result[i] = page;
      }
    }
    return result;
  }

  static Future<void> setMark(int index, int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_markKey(index), page.clamp(1, trialPageCount));
  }

  static Future<void> deleteMark(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_markKey(index));
  }

  static Future<void> deleteAllMarks() async {
    final prefs = await SharedPreferences.getInstance();
    for (var i = 0; i < markNames.length; i++) {
      await prefs.remove(_markKey(i));
    }
  }

  static Future<LaunchMode> launchMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_launchModeKey) == 'last'
        ? LaunchMode.lastPosition
        : LaunchMode.home;
  }

  static Future<void> setLaunchMode(LaunchMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _launchModeKey, mode == LaunchMode.lastPosition ? 'last' : 'home');
  }
}
