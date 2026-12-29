import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/shawahid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الشواهد لورش صفحات 1-21 فقط', () {
    expect(shawahidAvailable('warsh', 1), isTrue);
    expect(shawahidAvailable('warsh', 21), isTrue);
    expect(shawahidAvailable('warsh', 22), isFalse);
    expect(shawahidAvailable('warsh-asbahani', 1), isFalse);
    expect(shawahidAvailable('hafs', 1), isFalse); // لا بيانات مدققة بعد
    expect(shawahidRiwayat.contains('hafs'), isTrue);
    expect(shawahidRiwayat.contains('wardan'), isFalse);
    expect(shawahidAvailable('wardan', 1), isFalse);
  });

  test('بيانات الجزء الأول كاملة', () async {
    final all = await loadShawahid('warsh');
    expect(all.length, 362);
    expect(all.where((e) => e.verified).length, 360);
    expect(all.where((e) => e.uncertain).length, 2);
    final page1 = await shawahidForPage('warsh', 1);
    expect(page1.any((e) => e.word == 'مَلِكِ'), isTrue);
    for (final e in all.where((e) => e.verified)) {
      expect(e.bayts, isNotEmpty, reason: e.word);
      expect(e.sharh, isNotEmpty, reason: e.word);
    }
  });
}
