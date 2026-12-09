// تكبير نص صفحات مصحف ورش — الجزء 18 (تجريبي).
//
// الفكرة: صفحات المصحف تُعرض كاملة على الشاشة فيصغر الخط؛
// فتُعاد صياغة الصفحة بتكبير كتلة النص (الآيات) وإعادة تركيب
// الإطار الأخضر وصندوق الألوان وسطر إسلام ويب حولها، مع فراغ
// أبيض واضح بين النص والإطار. التطبيق تجريبي على جزء واحد
// فقط من مصحف ورش (الجزء 18: صفحات 342–361) لاختباره على
// الهاتف قبل تعميمه.
//
// يُحفظ الخيار في SharedPreferences بالمفتاح `enlarged_text`
// (قيمة منطقية، والافتراضي مفعّل في التجربة).

import 'package:shared_preferences/shared_preferences.dart';

class EnlargedTextStore {
  static const String key = 'enlarged_text';

  /// الافتراضي مفعّل (التجربة على الجزء 18).
  static Future<bool> get() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? true;
  }

  static Future<void> set(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }
}

/// هل تُكبَّر هذه الصفحة؟ مصحف ورش فقط، والجزء 18 فقط
/// (صفحات 342–361). باقي المصاحف والصفحات تعرض كالمعتاد.
bool isEnlargedPage(String bookId, int page) {
  return bookId == 'warsh' && page >= 342 && page <= 361;
}
