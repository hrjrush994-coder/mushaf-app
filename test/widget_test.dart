import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/data/surahs.dart';

void main() {
  testWidgets('يعرض عنوان المصحف وفهرس السور', (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    expect(find.text('المصحف الشريف'), findsWidgets);
    expect(find.text('برواية ورش عن نافع'), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('البقرة'), findsOneWidget);
  });

  test('بيانات السور مكتملة', () {
    expect(surahs.length, 114);
    expect(surahs.first.name, 'الفاتحة');
    expect(surahs.first.startPage, 1);
    expect(surahs.last.name, 'الناس');
    expect(surahs.last.startPage, 604);
    expect(ajza.length, 30);
    expect(ajza.first.startPage, 1);
    expect(ajza.last.startPage, 582);
    // صفحات البداية متزايدة ولا تتجاوز 604
    for (var i = 1; i < surahs.length; i++) {
      expect(surahs[i].startPage, greaterThanOrEqualTo(surahs[i - 1].startPage));
      expect(surahs[i].startPage, lessThanOrEqualTo(604));
    }
  });
}
