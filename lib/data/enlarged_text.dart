// تكبير نص صفحات المصاحف — النسخة النهائية.
//
// الفكرة: صفحات المصحف تُعرض كاملة على الشاشة فيصغر الخط؛
// فتُعاد صياغة الصفحة على قالب العرض المعتمَد (لوحة بيضاء
// بنسبة 3633/6058، إطار أسود منحني، ترويسة يمينًا، آيات
// شريطًا كاملًا بعامل تناسبي واحد، وكلمات مفتاحية بين
// خطّين متوازيين)، بلا الإطار الأخضر المزخرف وبلا
// سطر/شعار إسلام ويب. يعمل على المصاحف
// الخمسة والعشرين كلها، وكل صفحاتها — لا على المتون.
//
// يُحفظ الخيار في SharedPreferences بالمفتاح `enlarged_text`
// (قيمة منطقية، والافتراضي مفعّل).
//
// خلفية الصفحة بيضاء دائمًا منذ v2.8: لا خيار لون، ومفتاح
// `page_bg_yellow` القديم يُحذف عند أول تحميل للخيارات حتى
// لا يبقى أثر لاختيار سابق.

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

/// المصاحف الخمسة والعشرون التي يُكبَّر نصّها (كل الصفحات).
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
  'khalaf-hasan',
  'khallad',
  'khallad-hasan',
  'alhareth',
  'dori-kisai',
  'kisai2',
  'dori-kisai2',
  'wardan',
  'jammaz',
  'ruwis',
  'rawh',
  'edris',
  'eshaq',
  'warsh-asbahani',
};

/// هل تُكبَّر هذه الصفحة؟ أي مصحف من الخمسة والعشرين، وأي
/// صفحة فيه. عند فشل إعادة الصياغة في أي صفحة يعرض القارئ
/// الصورة الأصلية كما هي.
bool isEnlargedPage(String bookId, int page) {
  return enlargedMushafIds.contains(bookId);
}

/// خيارات عرض الصفحة المكبَّرة: إظهار الكلمات المفتاحية
/// (صندوق الألوان أسفل الصفحة) فقط. الخلفية بيضاء دائمًا.
///
/// المفتاح في SharedPreferences (تقرأه شاشة الإعدادات
/// وتكتبه، ويقرأه خط التصيير وذاكرة الصفحات مباشرة):
/// - `keywords_shown`: true = إظهار الكلمات المفتاحية بين
///   خطّين مستقيمين متوازيين حيث توجد أصلًا (العارية
///   فاتحتها وحدها، وقالون وحفص بلا كلمات)، وfalse =
///   إخفاؤها (في كل المصاحف، بما فيها صفحات صندوقها
///   باهت الحدّ) وأخذ الآيات هندسة الإخفاء الأوسع على
///   القالب المعتمَد. الافتراضي true.
class PageRenderOptions {
  const PageRenderOptions({
    this.keywordsShown = true,
  });

  final bool keywordsShown;

  /// لون خلفية الصفحة ARGB: أبيض صافي دائمًا.
  int get backgroundArgb => 0xFFFFFFFF;
}

class PageRenderOptionsStore {
  static const String keywordsKey = 'keywords_shown';

  /// مفتاح لون الصفحة في الإصدارات السابقة؛ يُحذف عند
  /// التحميل (ترحيل صامت إلى الأبيض الدائم).
  static const String _legacyBackgroundKey = 'page_bg_yellow';

  static Future<PageRenderOptions> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacyBackgroundKey)) {
      await prefs.remove(_legacyBackgroundKey);
    }
    return PageRenderOptions(
      keywordsShown: prefs.getBool(keywordsKey) ?? true,
    );
  }

  static Future<bool> getKeywordsShown() async => (await load()).keywordsShown;

  static Future<void> setKeywordsShown(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keywordsKey, value);
  }
}
