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

/// الجزء المعروض من صورة الصفحة (كسور من العرض/الطول):
/// يُقصّ عند العرض فقط الإطار الأخضر الخارجي والهوامش
/// البيضاء الفارغة حول المحتوى، فتكبر الآيات تناسبيًا
/// (الطول والعرض معًا، بلا مطّ وبلا قصّ حرف) وتقلّ
/// المساحة الفارغة أعلى الصفحة وأسفلها. قيس حبر المحتوى
/// (الترويسة والآيات ورقم الصفحة) في الصفحات الـ21 كلها:
/// أفقيًا 0.0653–0.9351 ورأسيًا 0.0308–0.9656، فهذا
/// القصّ يبقي هامشًا آمنًا حول كل حبر ولا يمسّ النص.
const Rect qaloonPageCrop = Rect.fromLTRB(0.052, 0.018, 0.948, 0.980);

/// نسبة عرض الجزء المعروض إلى طوله.
double get qaloonPageDisplayAspect =>
    (qaloonPageCrop.width * qaloonPageSourceSize.width) /
    (qaloonPageCrop.height * qaloonPageSourceSize.height);

/// أكبر حجم تناسبي للصفحة داخل مساحة متاحة (بين الشريط
/// العلوي وشريط التكبير السفلي): يملأ العرض أو الطول
/// أيهما يقيّد أولًا، بلا مطّ وبلا قصّ.
Size qaloonPageDisplaySize(Size area) {
  if (area.width <= 0 || area.height <= 0) return Size.zero;
  final byWidth = Size(area.width, area.width / qaloonPageDisplayAspect);
  return byWidth.height <= area.height
      ? byWidth
      : Size(area.height * qaloonPageDisplayAspect, area.height);
}

/// شريط «الكلمات المفتاحية» الأصلي لمصحف: صورة الشريط كما
/// هو في مصحفه (أصل + مستطيل قصّ بكسور من أبعاده)، يُعرض
/// بين خطّين متوازيين أسفل الصفحة كما في الأساسية. كل
/// مصحف له شريطه الخاص أو لا شريط له أصلًا.
class KeywordsStrip {
  const KeywordsStrip({
    required this.asset,
    required this.crop,
    required this.sourceSize,
  });

  final String asset;

  /// مستطيل الشريط داخل صورته الأصلية (كسور 0–1).
  final Rect crop;
  final Size sourceSize;

  /// نسبة عرض الشريط المعروض إلى طوله.
  double get aspect =>
      (crop.width * sourceSize.width) / (crop.height * sourceSize.height);
}

/// شريط قالون: لا يوجد — مصحف قالون الأصلي بلا صندوق
/// كلمات مفتاحية أصلًا (كما في الأساسية: «قالون وحفص بلا
/// كلمات أصلًا»، والشريط يُرسم فقط عند وجوده في المصحف)،
/// فلا يُخترع له شريط. خيار الإعدادات يعمل بآليته كاملة:
/// مفتوحًا يُظهر الشريط الأصلي حيث يوجد، ومغلقًا يخفيه
/// فتكبر الآيات في مكانه؛ وفي قالون لا شريط في الحالين
/// والآيات بحجمها المكبَّر أصلًا.
const KeywordsStrip? qaloonKeywordsStrip = null;

/// هل يُعرض الشريط الآن؟ فقط إن كان للمصحف شريط أصلي
/// والخيار مفتوح.
bool keywordsStripVisible(KeywordsStrip? strip, bool shown) =>
    strip != null && shown;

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
