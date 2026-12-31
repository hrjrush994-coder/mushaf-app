// السير الذاتية الكاملة لأئمة القراءات العشر ورواتهم (v2.4).
//
// النصوص منقولة كاملة من تراجم «معرفة القراء الكبار على الطبقات
// والأعصار» للذهبي (27 ترجمة) و«غاية النهاية في طبقات القراء»
// لابن الجزري (3 ترجمات: ابن جماز وإسحاق الوراق وابن وردان)؛
// المصدر موثَّق في كل سيرة ويُعرض في التطبيق. لم يُحذف من النص الأصلي شيء؛
// صُححت فقط أخطاء رقمنة واضحة (حروف تالفة وفراغات ساقطة)،
// وأُصلح في ترجمة رويس خطأ مطبعي يقلب الشيخ والتلميذ
// («قرأ عليه يعقوب» والصواب «قرأ على يعقوب»).

import 'dart:convert';

import 'package:flutter/services.dart';

/// سيرة ذاتية كاملة لشخص واحد (إمام أو راوٍ).
class Biography {
  const Biography({
    required this.id,
    required this.name,
    required this.role,
    required this.text,
    required this.source,
    required this.sourceUrl,
  });

  factory Biography.fromJson(Map<String, dynamic> json) {
    return Biography(
      id: json['id'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      text: json['text'] as String,
      source: json['source'] as String,
      sourceUrl: json['source_url'] as String,
    );
  }

  /// المعرّف الثابت: اسم الإمام كما في [imamGroups]، أو اسم الراوي
  /// كما في عناوين المصاحف. خلف بن هشام له سجلان بنفس النص:
  /// «خلف العاشر» إمامًا و«خلف» راويًا عن حمزة.
  final String id;

  /// الاسم الظاهر في التطبيق (هو نفسه [id]).
  final String name;

  /// «إمام» أو «راوٍ».
  final String role;

  /// نص السيرة كاملًا (فقرات مفصولة بسطر فارغ).
  final String text;

  /// سطر المصدر كما يُعرض في التطبيق (الكتاب والمؤلف).
  final String source;

  /// رابط المصدر في المكتبة الشاملة.
  final String sourceUrl;

  bool get isImam => role == 'إمام';
}

/// معرّف سيرة الراوي لكل مصحف (بحسب معرّف الكتاب في books.dart).
/// الدوري شخص واحد روى عن أبي عمرو وعن الكسائي فسيرته واحدة.
/// «ورش عن نافع من طريق الأصبهاني» سيرته سيرة الأصبهاني
/// (صاحب الطريق)، لا سيرة ورش.
const Map<String, String> rawiBioIdForBook = <String, String>{
  'qaloon': 'قالون',
  'warsh': 'ورش',
  'albuzi': 'البزي',
  'qunbol': 'قنبل',
  'dori-abi-amr': 'الدوري',
  'alsosi': 'السوسي',
  'hesham': 'هشام',
  'thakwaan': 'ابن ذكوان',
  'shuaba': 'شعبة',
  'hafs': 'حفص',
  'khalaf': 'خلف',
  'khalaf-hasan': 'خلف',
  'khallad': 'خلاد',
  'khallad-hasan': 'خلاد',
  'alhareth': 'أبو الحارث',
  'kisai2': 'أبو الحارث',
  'dori-kisai': 'الدوري',
  'dori-kisai2': 'الدوري',
  'wardan': 'ابن وردان',
  'jammaz': 'ابن جماز',
  'ruwis': 'رويس',
  'rawh': 'روح',
  'edris': 'إدريس الحداد',
  'eshaq': 'إسحاق الوراق',
  'warsh-asbahani': 'الأصبهاني',
};

/// ذاكرة مؤقتة: يُحمَّل الملف مرة واحدة ويبقى في الذاكرة.
Map<String, Biography>? _biosCache;

/// يحمّل السير الثلاثين كلها (بتحميل كسول عند أول استخدام).
Future<Map<String, Biography>> loadBios() async {
  final cached = _biosCache;
  if (cached != null) return cached;
  final raw = await rootBundle.loadString('assets/bios.json');
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final list = decoded['bios'] as List<dynamic>;
  final map = <String, Biography>{
    for (final entry in list)
      (entry as Map<String, dynamic>)['id'] as String:
          Biography.fromJson(entry),
  };
  _biosCache = map;
  return map;
}

/// سيرة واحدة بمعرّفها، أو null إن لم توجد.
Future<Biography?> loadBio(String id) async {
  final bios = await loadBios();
  return bios[id];
}
