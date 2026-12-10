// تكبير نص صفحات المصاحف — النسخة النهائية.
//
// الفكرة: صفحات المصحف تُعرض كاملة على الشاشة فيصغر الخط؛
// فتُعاد صياغة الصفحة بتكبير كتلة النص (الآيات) وإعادة تركيب
// الإطار وصندوق الألوان وسطر إسلام ويب (أو رقم الصفحة) حولها،
// مع فراغ أبيض واضح بين النص والإطار. يعمل على المصاحف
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
