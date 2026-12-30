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
    expect(shawahidRiwayat.length, 14);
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
}
