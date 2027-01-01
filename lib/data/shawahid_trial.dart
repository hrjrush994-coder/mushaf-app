// شواهد الشاطبية لقالون — الجزء الأول فقط (صفحات 1–21).
// البيانات في assets/shawahid/juz1-qaloon.json كما هي من
// الأساسية، ونص الأبيات وشرحها يُحلّ من الوافي المضمّن
// (assets/sharh/shatibiyyah.json) بلا أي تعديل على النصوص.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'sharh.dart';

class ShawahidBayt {
  const ShawahidBayt({required this.n, required this.text});

  final int n;
  final String text;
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
  });

  final int page;
  final String verse;
  final String word;
  final String colorMeaning;
  final String? bab;
  final List<ShawahidBayt> bayts;
  final String sharh;

  /// لون الكلمة كما في المصحف حسب دليل الألوان (كما في الأساسية).
  Color get color => switch (colorMeaning) {
        'الحرف المخالف لحفص' ||
        'الكلمة المخالفة لحفص' =>
          const Color(0xFFC2188B),
        'هاء الضمير المخالفة لحفص' => const Color(0xFF1A3FA0),
        'الإمالة' => const Color(0xFFC62828),
        'السكت' => const Color(0xFF0097B7),
        'إشمام الصاد صوت الزاي' => const Color(0xFFEF7D00),
        'الإدغام' => const Color(0xFF1A3FA0),
        'التقليل' => const Color(0xFFC62828),
        'مد البدل' => const Color(0xFF0097B7),
        'الراءات المرققة' => const Color(0xFF2E7D32),
        'اللامات المغلظة' => const Color(0xFF1976D2),
        'صلة ميم الجمع' => const Color(0xFFEF7D00),
        'مد اللين' => const Color(0xFF808000),
        'تشديد التاءات' => const Color(0xFF0097B7),
        'الإظهار' => const Color(0xFF212121),
        'إمالة هاء التأنيث وقفًا' => const Color(0xFF2E7D32),
        _ => const Color(0xFF0B6B4F),
      };

  /// صف مدمج [صفحة، آية، كلمة، معنى اللون، [أرقام الأبيات]].
  factory ShawahidEntry.fromRow(List<dynamic> row, SharhBook wafi) {
    final baytNs = (row[4] as List).cast<int>();
    final bayts = <ShawahidBayt>[];
    final seenBlocks = <String>{};
    final sharhParts = <String>[];
    String? bab;
    for (final n in baytNs) {
      final b = wafi.baytByNumber(n);
      if (b == null) continue;
      bab ??= b.c;
      bayts.add(ShawahidBayt(n: b.n, text: b.t));
      for (final ref in b.refs) {
        if (seenBlocks.add(ref)) {
          final block = wafi.blocks[ref];
          if (block != null) sharhParts.add(block.text);
        }
      }
    }
    return ShawahidEntry(
      page: row[0] as int,
      verse: row[1] as String? ?? '',
      word: row[2] as String,
      colorMeaning: row[3] as String? ?? '',
      bab: bab,
      bayts: bayts,
      sharh: sharhParts.join('\n\n'),
    );
  }
}

List<ShawahidEntry>? _cache;

/// كل مواضع الجزء الأول لقالون (تُحمّل مرة واحدة).
Future<List<ShawahidEntry>> loadTrialShawahid() async {
  final cached = _cache;
  if (cached != null) return cached;
  final wafi = await loadSharh('shatibiyyah');
  final raw = await rootBundle.loadString('assets/shawahid/juz1-qaloon.json');
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final entries = [
    for (final row in decoded['entries'] as List)
      ShawahidEntry.fromRow(row as List<dynamic>, wafi),
  ];
  return _cache = entries;
}

/// مواضع صفحة واحدة بترتيب ورودها.
Future<List<ShawahidEntry>> trialShawahidForPage(int page) async {
  final all = await loadTrialShawahid();
  return [
    for (final e in all)
      if (e.page == page) e
  ];
}
