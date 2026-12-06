import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/data/surahs.dart';

void main() {
  testWidgets('يعرض عنوان التطبيق وقائمة المصاحف', (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    expect(find.text('مصاحف القراءات العشر'), findsWidgets);
    expect(find.text('قالون عن نافع'), findsOneWidget);
    expect(find.text('ورش عن نافع'), findsOneWidget);
    // القائمة كسولة (ListView) فلا تُبنى العناصر البعيدة قبل التمرير؛
    // اكتمال الـ 21 مصحفًا مُغطّى باختبار البيانات أدناه.
  });

  testWidgets('يعرض قسم المتون', (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('المتون'));
    await tester.pumpAndSettle();

    expect(find.text('متن الشاطبية'), findsOneWidget);
    expect(find.text('متن المقدمة الجزرية'), findsOneWidget);
    expect(find.text('تحفة الأطفال'), findsOneWidget);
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

  test('بيانات المصاحف والمتون مكتملة', () {
    expect(mushafs.length, 21);
    for (final book in mushafs) {
      expect(book.totalPages, 604);
      expect(book.isMushaf, isTrue);
      expect(book.asset, endsWith('.pdf'));
    }
    // معرّفات فريدة
    expect(allBooks.map((b) => b.id).toSet().length, allBooks.length);

    expect(mutun.length, 3);
    final shatibiyyah = findBook('shatibiyyah')!;
    expect(shatibiyyah.totalPages, 111);
    expect(shatibiyyah.chapters.length, 83);
    final jazariyyah = findBook('jazariyyah')!;
    expect(jazariyyah.chapters.length, 16);
    expect(jazariyyah.startPage, 1);
    final tuhfa = findBook('tuhfa')!;
    expect(tuhfa.chapters.length, 10);
    expect(tuhfa.startPage, 13);
    // كل صفحات الأبواب داخل نطاق الكتاب ومتزايدة
    for (final book in mutun) {
      var prev = 0;
      for (final chapter in book.chapters) {
        expect(chapter.page, greaterThanOrEqualTo(prev));
        expect(chapter.page, lessThanOrEqualTo(book.totalPages));
        prev = chapter.page;
      }
    }
    // الجزرية والتحفة في ملف واحد
    expect(jazariyyah.asset, tuhfa.asset);
  });
}
