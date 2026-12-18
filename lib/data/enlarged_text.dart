// تكبير نص صفحات المصاحف — النسخة النهائية.
//
// الفكرة: صفحات المصحف تُعرض كاملة على الشاشة فيصغر الخط؛
// فتُعاد صياغة الصفحة بتكبير كتلة النص (الآيات) حولها إطار
// أسود منحني الزوايا وهوامش متساوية، بلا الإطار الأخضر
// المزخرف وبلا سطر/شعار إسلام ويب. يعمل على المصاحف
// الواحد والعشرين كلها، وكل صفحاتها — لا على المتون.
//
// يُحفظ الخيار في SharedPreferences بالمفتاح `enlarged_text`
// (قيمة منطقية، والافتراضي مفعّل).

import 'package:shared_preferences/shared_preferences.dart';

class EnlargedTextStore {
  static const String key = 'enlarged_text';

  /// الافتراضي مفعّل.
  static Future<bool> get() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? true;
  }

  static Future<void> set(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }
}

/// المصاحف الواحد والعشرون التي يُكبَّر نصّها (كل الصفحات).
/// المتون (shatibiyyah/jazariyyah/tuhfa) ليست منها.
const Set<String> enlargedMushafIds = <String>{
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
};

/// هل تُكبَّر هذه الصفحة؟ أي مصحف من الواحد والعشرين، وأي
/// صفحة فيه. عند فشل إعادة الصياغة في أي صفحة يعرض القارئ
/// الصورة الأصلية كما هي.
bool isEnlargedPage(String bookId, int page) {
  return enlargedMushafIds.contains(bookId);
}

/// خيارات عرض الصفحة المكبَّرة: لون الخلفية وإظهار
/// الكلمات المفتاحية (صندوق الألوان أسفل الصفحة).
///
/// المفاتيح في SharedPreferences (تقرأها شاشة الإعدادات
/// وتكتبها، ويقرأها خط التصيير وذاكرة الصفحات مباشرة):
/// - `page_bg_yellow`: true = درجة الأصفر الفاتح
///   RGB(255, 254, 242)، وfalse = أبيض. الافتراضي false
///   (أبيض، كما في شاشة الإعدادات).
/// - `keywords_shown`: true = إظهار الكلمات المفتاحية
///   بإطار مزدوج الخطوط، وfalse = إخفاؤها وتكبير النص
///   أكثر (هوامش أضيق). الافتراضي true.
class PageRenderOptions {
  const PageRenderOptions({
    this.yellowBackground = false,
    this.keywordsShown = true,
  });

  final bool yellowBackground;
  final bool keywordsShown;

  /// لون خلفية الصفحة ARGB: الأصفر الفاتح المطلوب
  /// RGB(255, 254, 242) أو الأبيض الصافي.
  int get backgroundArgb => yellowBackground ? 0xFFFFFEF2 : 0xFFFFFFFF;
}

class PageRenderOptionsStore {
  static const String backgroundKey = 'page_bg_yellow';
  static const String keywordsKey = 'keywords_shown';

  static Future<PageRenderOptions> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PageRenderOptions(
      yellowBackground: prefs.getBool(backgroundKey) ?? false,
      keywordsShown: prefs.getBool(keywordsKey) ?? true,
    );
  }

  static Future<bool> getYellowBackground() async =>
      (await load()).yellowBackground;

  static Future<void> setYellowBackground(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(backgroundKey, value);
  }

  static Future<bool> getKeywordsShown() async => (await load()).keywordsShown;

  static Future<void> setKeywordsShown(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keywordsKey, value);
  }
}
