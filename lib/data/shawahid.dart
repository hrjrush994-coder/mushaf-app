// شواهد الشاطبية للكلمات الملونة — تجربة الجزء الأول من مصحف ورش
// (صفحات 1–21، طلب يوسف 2026-12-29). البيانات في
// assets/shawahid/juz1-warsh.json: كل موضع ملون بدليله من
// الشاطبية متحققًا منه من شرح الوافي، والشرح في حقل مستقل
// لزرار «إظهار الشرح». المواضع غير المؤكدة بلا شاهد مُدّعى.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// روايات القراءات السبع في الشاطبية (حتى الكسائي) — لها شواهد
/// من الشاطبية. ما عداها (أبو جعفر، يعقوب، خلف العاشر، ورش
/// الأصبهاني) لا شواهد له من الشاطبية، فيختفي الزرار تمامًا
/// (طلب يوسف 2026-12-29، تُضاف مستقبلًا من مصادرها).
const Set<String> shawahidRiwayat = {
  'qaloon', 'warsh', // نافع
  'albuzi', 'qunbol', // ابن كثير
  'dori-abi-amr', 'alsosi', // أبو عمرو
  'hesham', 'thakwaan', // ابن عامر
  'shuaba', 'hafs', // عاصم
  'khalaf', 'khallad', // حمزة
  'alhareth', 'dori-kisai', // الكسائي
};

/// مصادر بيانات الشواهد الجاهزة والمدققة من شرح الوافي:
/// bookId -> (asset, أول صفحة, آخر صفحة). تُضاف الأجزاء/الروايات
/// هنا كلما اكتمل تدقيقها؛ الزرار لا يظهر إلا حيث توجد بيانات.
const Map<String, List<(String, int, int)>> shawahidSources = {
  'warsh': [('assets/shawahid/juz1-warsh.json', 1, 21)],
};

/// هل تظهر «الشواهد» لهذا الكتاب وهذه الصفحة؟
bool shawahidAvailable(String bookId, int page) =>
    shawahidRiwayat.contains(bookId) &&
    (shawahidSources[bookId] ?? const [])
        .any((src) => page >= src.$2 && page <= src.$3);

class ShawahidBayt {
  const ShawahidBayt({required this.n, required this.text});

  final int n;
  final String text;

  factory ShawahidBayt.fromJson(Map<String, dynamic> json) => ShawahidBayt(
        n: json['n'] as int,
        text: json['text'] as String,
      );
}

class ShawahidEntry {
  const ShawahidEntry({
    required this.page,
    required this.verse,
    required this.word,
    required this.colorMeaning,
    required this.bab,
    required this.bayts,
    required this.sharh,
    required this.verified,
  });

  final int page;
  final String verse;
  final String word;
  final String colorMeaning;
  final String? bab;
  final List<ShawahidBayt> bayts;
  final String sharh;
  final bool verified;

  bool get uncertain => !verified || bayts.isEmpty;

  /// لون الكلمة كما في المصحف حسب دليل الألوان أسفل الصفحة.
  Color get color => switch (colorMeaning) {
        'الحرف المخالف لحفص' => const Color(0xFFC2188B),
        'الإدغام' => const Color(0xFF1A3FA0),
        'التقليل' => const Color(0xFFC62828),
        'مد البدل' => const Color(0xFF0097B7),
        'الراءات المرققة' => const Color(0xFF2E7D32),
        'اللامات المغلظة' => const Color(0xFF1976D2),
        'صلة ميم الجمع' => const Color(0xFFEF7D00),
        'مد اللين' => const Color(0xFF808000),
        _ => const Color(0xFF0B6B4F),
      };

  factory ShawahidEntry.fromJson(Map<String, dynamic> json) => ShawahidEntry(
        page: json['page'] as int,
        verse: json['verse'] as String? ?? '',
        word: json['word'] as String,
        colorMeaning: json['color_meaning'] as String? ?? '',
        bab: json['bab'] as String?,
        bayts: [
          for (final b in (json['bayt'] as List? ?? const []))
            ShawahidBayt.fromJson(b as Map<String, dynamic>),
        ],
        sharh: json['sharh'] as String? ?? '',
        verified: json['sharh_verified'] as bool? ?? false,
      );
}

final Map<String, List<ShawahidEntry>> _cache = {};

/// كل مواضع رواية من مصادرها المدققة (تُحمَّل مرة وتُخزَّن).
Future<List<ShawahidEntry>> loadShawahid(String bookId) async {
  final cached = _cache[bookId];
  if (cached != null) return cached;
  final entries = <ShawahidEntry>[];
  for (final src in shawahidSources[bookId] ?? const <(String, int, int)>[]) {
    final raw = await rootBundle.loadString(src.$1);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    entries.addAll([
      for (final e in decoded['entries'] as List)
        ShawahidEntry.fromJson(e as Map<String, dynamic>),
    ]);
  }
  return _cache[bookId] = entries;
}

/// مواضع صفحة واحدة بترتيب ورودها في الصفحة.
Future<List<ShawahidEntry>> shawahidForPage(String bookId, int page) async =>
    [for (final e in await loadShawahid(bookId)) if (e.page == page) e];
