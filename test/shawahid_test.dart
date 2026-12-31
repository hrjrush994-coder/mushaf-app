import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/shawahid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الشواهد للقراءات السبع فقط حيث توجد بيانات مدققة', () {
    expect(shawahidAvailable('warsh', 1), isTrue);
    expect(shawahidAvailable('warsh-asbahani', 1), isFalse);
    expect(shawahidAvailable('wardan', 1), isFalse);
    expect(shawahidAvailable('ruwis', 1), isFalse);
    // مصحف حفص غير ملون أصلًا فلا زرار له.
    expect(shawahidAvailable('hafs', 1), isFalse);
    expect(shawahidRiwayat.length, 17);
    // المذاهب الجديدة شواهدها من بيانات أصلها.
    expect(shawahidDataId('khalaf'), 'khalaf');
    expect(shawahidDataId('khalaf-hasan'), 'khalaf');
    expect(shawahidDataId('khallad-hasan'), 'khallad');
    expect(shawahidDataId('dori-kisai2'), 'dori-kisai');
    expect(shawahidDataId('kisai2'), 'alhareth');
    expect(shawahidDataId('dori-kisai'), 'dori-kisai');
    for (final id in <String>[
      'khalaf-hasan',
      'khallad-hasan',
      'kisai2',
      'dori-kisai2',
    ]) {
      expect(shawahidAvailable(id, 1), isTrue, reason: id);
      expect(shawahidAvailable(id, 604), isTrue, reason: id);
    }
  });

  test('ألوان تشديد التاءات والإظهار كما في المصحف', () {
    ShawahidEntry entry(String meaning) => ShawahidEntry(
          page: 1,
          verse: '',
          word: 'كلمة',
          colorMeaning: meaning,
          bab: null,
          bayts: const [],
          sharh: '',
          verified: false,
        );
    // سماوي البزي، وأسود النص للإظهار غير الملون أصلًا.
    expect(entry('تشديد التاءات').color, const Color(0xFF0097B7));
    expect(entry('الإظهار').color, const Color(0xFF212121));
    expect(entry('الإظهار').color, isNot(entry('الإدغام').color));
  });

  test('مواضع الصفحة الأولى لورش بدليلها وشرحها من الوافي', () async {
    final page1 = await shawahidForPage('warsh', 1);
    expect(page1.any((e) => e.word == 'مَلِكِ'), isTrue);
    for (final e in page1.where((e) => e.verified)) {
      expect(e.bayts, isNotEmpty, reason: e.word);
      expect(e.sharh, isNotEmpty, reason: e.word);
    }
    // الكافرين ص4: البيت الأساسي 323 حاضر.
    final page4 = await shawahidForPage('warsh', 4);
    final kafirin = page4.firstWhere((e) => e.word.contains('كَافِرِين'));
    expect(kafirin.bayts.map((b) => b.n), contains(323));
  });

  test('شواهد المذاهب الجديدة هي شواهد أصلها نفسها', () async {
    Future<List<String>> words(String id) async =>
        (await shawahidForPage(id, 1)).map((e) => e.word).toList();
    expect(await words('khalaf-hasan'), await words('khalaf'));
    expect(await words('khallad-hasan'), await words('khallad'));
    expect(await words('dori-kisai2'), await words('dori-kisai'));
    expect(await words('kisai2'), await words('alhareth'));
  });

  test('سكت ميم الجمع لخلف أبي الفتح وحده لا لأبي الحسن', () async {
    // البقرة 6 ص3: عَلَيْهِمْ أَأَنذَرْتَهُمْ — ميم جمع قبل همزة.
    final fath3 = await shawahidForPage('khalaf', 3);
    expect(
        fath3.any((e) =>
            e.fathOnly &&
            e.word == 'عَلَيْهِمْ' &&
            e.colorMeaning == 'السكت' &&
            e.bayts.map((b) => b.n).contains(227)),
        isTrue);
    // الحجر 57 ص265: خَطْبُكُمْ أَيُّهَا.
    final fath265 = await shawahidForPage('khalaf', 265);
    expect(fath265.any((e) => e.fathOnly && e.word == 'خَطْبُكُمْ'), isTrue);
    // أبو الحسن وخلاد بمذهبيه: لا موضع ميم جمع أبدًا.
    for (final id in ['khalaf-hasan', 'khallad', 'khallad-hasan']) {
      final all = await loadShawahid(id);
      expect(all.any((e) => e.fathOnly), isFalse, reason: id);
    }
    final fathAll = await loadShawahid('khalaf');
    expect(fathAll.where((e) => e.fathOnly).length, 877);
  });
}
