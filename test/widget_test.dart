import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/data/surahs.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:pdfx/pdfx.dart';

void main() {
  testWidgets('يعرض عنوان التطبيق وأسماء القراء فقط (الروايات منسدلة)',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    expect(find.text('مصاحف القراءات العشر'), findsWidgets);
    // الواجهة تظهر أسماء القراء العشرة فقط؛ الروايات مخفية حتى التوسيع.
    expect(find.text('نافع المدني'), findsOneWidget);
    expect(find.text('ابن كثير المكي'), findsOneWidget);
    expect(find.text('قالون عن نافع'), findsNothing);
    expect(find.text('ورش عن نافع'), findsNothing);

    // الضغطة على الإمام تُظهر روايتيه تحته في نفس الواجهة.
    await tester.tap(find.text('نافع المدني'));
    await tester.pumpAndSettle();
    expect(find.text('قالون عن نافع'), findsOneWidget);
    expect(find.text('ورش عن نافع'), findsOneWidget);

    // الضغطة الثانية تطويهما.
    await tester.tap(find.text('نافع المدني'));
    await tester.pumpAndSettle();
    expect(find.text('قالون عن نافع'), findsNothing);
  });

  testWidgets('البحث يجد كل الروايات الـ 21', (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ورش');
    await tester.pumpAndSettle();
    expect(find.text('ورش عن نافع'), findsOneWidget);
    expect(find.text('ورش عن نافع من طريق الأصبهاني'), findsOneWidget);
    expect(find.text('قالون عن نافع'), findsNothing);
  });

  testWidgets('بدء المقارنة يبقي الصفحة نفسها', (WidgetTester tester) async {
    // pdfx يطلق PlatformNotSupportedException من مستقبل بلا await
    // عند فتح أي ملف على منصة الاختبار (لينكس بلا مشغّل أصلي)،
    // فيصل كخطأ غير ملتقط في المنطقة. نصرفه هنا فقط، وأي خطأ
    // آخر يمرّ لمنطقة الاختبار فيفشل الاختبار كالمعتاد.
    await runZonedGuarded(() async {
      // سطح اختبار عمودي: السطح الافتراضي 800×600 أفقي فيخفي
      // شريط الصفحة أثناء المقارنة (بالتصميم: ملء الشاشة عند التدوير).
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      final book = findBook('warsh')!;
      await tester.pumpWidget(
        MaterialApp(home: ReaderScreen(book: book, initialPage: 17)),
      );
      // تحميل الـ PDF يفشل في بيئة الاختبار (بلا مشغّل أصلي)؛
      // نكتفي بضخّات محدودة بدل pumpAndSettle (المؤشر يدور بلا نهاية).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('صفحة 17 من 604'), findsOneWidget);

      // زر المقارنة في الشريط العلوي يفتح قائمة منسدلة صغيرة.
      await tester.tap(find.byIcon(Icons.compare_arrows));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('البزي عن ابن كثير'), findsWidgets);

      // اختيار رواية للمقارنة: تبقى الصفحة 17 للطرفين.
      await tester.tap(find.text('البزي عن ابن كثير').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('صفحة 17 من 604'), findsOneWidget);
    }, (Object error, StackTrace stack) {
      if (error is PlatformNotSupportedException) return;
      Error.throwWithStackTrace(error, stack);
    });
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

  test('اسم السورة حسب الصفحة', () {
    expect(surahNameForPage(1), 'الفاتحة');
    expect(surahNameForPage(2), 'البقرة');
    expect(surahNameForPage(49), 'البقرة');
    expect(surahNameForPage(50), 'آل عمران');
    expect(surahNameForPage(604), 'الناس');
  });

  test('المصاحف الستة المستبدلة: النسخ المفضلة (604 صفحات)', () {
    // النسخ التي أرسلها يوسف لاستبدالها داخل التطبيق (كلها ~3 ميجا).
    const replaced = <String, int>{
      'assets/mushaf-03-albuzi.pdf': 3006221,
      'assets/mushaf-05-dori-abi-amr.pdf': 2991620,
      'assets/mushaf-06-alsosi.pdf': 3012530,
      'assets/mushaf-08-thakwaan.pdf': 2653766,
      'assets/mushaf-10-hafs.pdf': 2921022,
      'assets/mushaf-14-dori-kisai.pdf': 2998786,
    };
    for (final entry in replaced.entries) {
      final file = File(entry.key);
      expect(file.existsSync(), isTrue, reason: entry.key);
      expect(file.lengthSync(), entry.value, reason: entry.key);
      final raf = file.openSync();
      final header = raf.readSync(4);
      raf.closeSync();
      expect(String.fromCharCodes(header), '%PDF', reason: entry.key);
    }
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

  test('تجميع المصاحف على الأئمة العشرة + الأصبهاني منفردًا', () {
    expect(imamGroups.length, 10);
    // المجموعات تغطي 20 مصحفًا، والأصبهاني وحده في الآخر = 21.
    final groupedIds = imamGroups
        .expand((g) => g.bookIds)
        .toList(growable: false);
    expect(groupedIds.length, 20);
    expect(groupedIds.toSet().length, 20);
    expect(groupedIds.contains(asbahaniId), isFalse);
    expect(
      <String>{...groupedIds, asbahaniId},
      mushafs.map((b) => b.id).toSet(),
    );
    // كل مجموعة إمام لها راويان، ما عدا نافع (قالون وورش فقط).
    for (final group in imamGroups) {
      expect(group.bookIds.length, 2);
      expect(group.books.length, 2);
    }
    expect(imamGroups.first.name, 'نافع المدني');
    expect(imamGroups.first.bookIds, <String>['qaloon', 'warsh']);
    expect(findBook(asbahaniId)?.title, contains('الأصبهاني'));
    // التثبيت: تبديل الحالة ذهابًا وإيابًا عبر التخزين.
    // (يُختبر هنا منطق القائمة فقط؛ التخزين نفسه في BookmarkStore.)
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
