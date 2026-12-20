import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  /// نفس إعدادات التطبيق الحقيقي (عربي RTL).
  Widget readerApp(Book book, int page) => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: ReaderScreen(book: book, initialPage: page),
      );

  /// يفتح القائمة الجانبية (⋮) من الدايرة العائمة للقارئ.
  /// ضخّتان: الأولى تعالج الضغطة وتفتح القائمة، والثانية
  /// تُكمل حركة دخولها؛ إحداثيات العناصر قبل اكتمال الحركة
  /// قد تكون قديمة (الحركة تكبّر حول المركز) فتخطئ الضغطة.
  Future<void> openSideMenu(WidgetTester tester) async {
    final button = find.byIcon(Icons.keyboard_arrow_up);
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// يضغط عنصرًا في القائمة الجانبية ثم ينتظر خروج القائمة
  /// ودخول الحوار التالي (ضخّة للمعالجة + ضخّة لإكمال الحركتين).
  Future<void> tapMenuItem(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// يغلّف اختبار قارئ بـ runZonedGuarded يصرف خطأ pdfx
  /// (بلا مشغّل أصلي على منصة الاختبار) كما في widget_test.dart.
  Future<void> readerTest(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    await runZonedGuarded(() async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      await body();
    }, (Object error, StackTrace stack) {
      if (error is PlatformNotSupportedException) return;
      Error.throwWithStackTrace(error, stack);
    });
  }

  group('حدود صفحات المتون (v2.4)', () {
    test('الجزرية 1–11 والتحفة 13–16 وصفحة 12 خارج النطاقين', () {
      final jazariyyah = findBook('jazariyyah')!;
      expect(jazariyyah.firstPage, 1);
      expect(jazariyyah.lastPage, 11);
      expect(jazariyyah.pageCount, 11);
      expect(jazariyyah.totalPages, 16,
          reason: 'totalPages يبقى 16: ملف الـ PDF نفسه لم يتغير');

      final tuhfa = findBook('tuhfa')!;
      expect(tuhfa.firstPage, 13);
      expect(tuhfa.lastPage, 16);
      expect(tuhfa.pageCount, 4);
      expect(tuhfa.startPage, 13);

      // صفحة الملحق 12 لا تقع في نطاق أيٍّ من الكتابين
      // المشتركين في الملف (الشاطبية في ملف مستقل ونطاقها
      // 1–111 فيشمل 12 بصفحتها الخاصة).
      for (final book in <Book>[jazariyyah, tuhfa]) {
        expect(
          12 >= book.firstPage && 12 <= book.lastPage,
          isFalse,
          reason: 'صفحة 12 في نطاق ${book.id}',
        );
      }

      // المصاحف والشاطبية: النطاق الكامل بلا قصّ.
      final shatibiyyah = findBook('shatibiyyah')!;
      expect((shatibiyyah.firstPage, shatibiyyah.lastPage), (1, 111));
      expect(shatibiyyah.pageCount, 111);
      for (final book in mushafs) {
        expect((book.firstPage, book.lastPage), (1, 604));
        expect(book.pageCount, 604);
      }

      // كل أبواب المتون داخل نطاق متنها (أرقام مطلقة كما في
      // فهارس الشرح والبحث — لم تتغير).
      for (final book in mutun) {
        for (final chapter in book.chapters) {
          expect(chapter.page, greaterThanOrEqualTo(book.firstPage));
          expect(chapter.page, lessThanOrEqualTo(book.lastPage));
        }
      }
    });

    test('clampPage يقصّ إلى النطاق من الجهتين', () {
      final jazariyyah = findBook('jazariyyah')!;
      expect(jazariyyah.clampPage(5), 5);
      expect(jazariyyah.clampPage(12), 11,
          reason: 'صفحة الملحق تُقصّ إلى آخر صفحة متن');
      expect(jazariyyah.clampPage(0), 1);
      expect(jazariyyah.clampPage(99), 11);

      final tuhfa = findBook('tuhfa')!;
      expect(tuhfa.clampPage(13), 13);
      expect(tuhfa.clampPage(12), 13,
          reason: 'صفحة الملحق تُقصّ إلى أول صفحة تحفة');
      expect(tuhfa.clampPage(1), 13);
      expect(tuhfa.clampPage(99), 16);

      final hafs = findBook('hafs')!;
      expect(hafs.clampPage(604), 604);
      expect(hafs.clampPage(605), 604);
      expect(hafs.clampPage(0), 1);
    });
  });

  group('التحقق من رقم الصفحة (validateGoToPage)', () {
    test('يقبل الأرقام داخل النطاق ويرفض ما خارجه', () {
      expect(validateGoToPage('5', 1, 11), isNull);
      expect(validateGoToPage('1', 1, 11), isNull);
      expect(validateGoToPage('11', 1, 11), isNull);
      expect(validateGoToPage('13', 13, 16), isNull);
      expect(validateGoToPage('16', 13, 16), isNull);

      expect(validateGoToPage('12', 1, 11),
          'رقم الصفحة لازم يكون بين 1 و 11');
      expect(validateGoToPage('0', 1, 11),
          'رقم الصفحة لازم يكون بين 1 و 11');
      expect(validateGoToPage('12', 13, 16),
          'رقم الصفحة لازم يكون بين 13 و 16');
      expect(validateGoToPage('99', 13, 16),
          'رقم الصفحة لازم يكون بين 13 و 16');
      expect(validateGoToPage('605', 1, 604),
          'رقم الصفحة لازم يكون بين 1 و 604');
    });

    test('يرفض غير الأرقام', () {
      expect(validateGoToPage('', 1, 11), 'اكتب رقم صفحة صحيح');
      expect(validateGoToPage('abc', 1, 11), 'اكتب رقم صفحة صحيح');
      expect(validateGoToPage('  ', 13, 16), 'اكتب رقم صفحة صحيح');
      // فراغات حول رقم صحيح مقبولة.
      expect(validateGoToPage(' 5 ', 1, 11), isNull);
    });
  });

  testWidgets('قائمة (⋮) في المتن: 4 عناصر (متن آخر + تصفح الأبواب)',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('jazariyyah')!, 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      expect(find.text('القائمة الرئيسية'), findsOneWidget);
      expect(find.text('متن آخر'), findsOneWidget);
      expect(find.text('تصفح الأبواب'), findsOneWidget);
      expect(find.text('الانتقال إلى صفحة'), findsOneWidget);
      expect(find.text('رواية أخرى'), findsNothing);
      expect(find.text('سورة أخرى'), findsNothing);
    });
  });

  testWidgets('قائمة (⋮) في المصحف: 4 عناصر (رواية أخرى + سورة أخرى)',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('hafs')!, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      expect(find.text('القائمة الرئيسية'), findsOneWidget);
      expect(find.text('رواية أخرى'), findsOneWidget);
      expect(find.text('سورة أخرى'), findsOneWidget);
      expect(find.text('الانتقال إلى صفحة'), findsOneWidget);
      expect(find.text('متن آخر'), findsNothing);
      expect(find.text('تصفح الأبواب'), findsNothing);
    });
  });

  testWidgets('حوار الانتقال إلى صفحة: يرفض 12 في الجزرية ويقبل 5',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('jazariyyah')!, 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      await tapMenuItem(tester, 'الانتقال إلى صفحة');

      // عنوان الحوار داخل AlertDialog (عنصر القائمة نفسه
      // يحمل نفس النص أثناء خروجه من الشجرة).
      final dialogTitle = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('الانتقال إلى صفحة'),
      );
      expect(dialogTitle, findsOneWidget);
      expect(find.text('من صفحة 1 إلى صفحة 11'), findsOneWidget);

      // رقم خارج النطاق: رسالة خطأ داخل الحوار، والحوار يبقى مفتوحًا.
      await tester.enterText(find.byType(TextField), '12');
      await tester.tap(find.text('اذهب'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('رقم الصفحة لازم يكون بين 1 و 11'),
          findsOneWidget);
      expect(dialogTitle, findsOneWidget);

      // رقم صحيح: الحوار يُغلق بلا خطأ.
      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('اذهب'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('رقم الصفحة لازم يكون بين 1 و 11'),
          findsNothing);
      expect(find.text('الانتقال إلى صفحة'), findsNothing);
    });
  });

  testWidgets('فتح التحفة على 12 يُقصّ إلى 13 (نطاق 13–16)',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('tuhfa')!, 12));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      await tapMenuItem(tester, 'الانتقال إلى صفحة');

      // حقل الحوار يبدأ من الصفحة الحالية المقصوصة (13 لا 12).
      expect(find.text('من صفحة 13 إلى صفحة 16'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, '13');
    });
  });

  testWidgets('حوار "متن آخر" يبدّل المتن مع قصّ الصفحة إلى نطاقه',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('jazariyyah')!, 5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      await tapMenuItem(tester, 'متن آخر');
      expect(find.text('اختر متنًا'), findsOneWidget);
      expect(find.text('متن الشاطبية'), findsOneWidget);
      expect(find.text('تحفة الأطفال'), findsOneWidget);

      // التبديل إلى التحفة: الصفحة 5 تُقصّ إلى 13، والعنوان
      // العلوي يصبح آخر باب بدأ في الصفحة الحالية.
      await tester.tap(find.text('تحفة الأطفال'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('حكم النون والميم المشددتين'), findsOneWidget);
      expect(find.text('متن المقدمة الجزرية'), findsNothing);
    });
  });

  testWidgets('حوار "سورة أخرى" يقفز إلى بداية السورة',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('hafs')!, 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await openSideMenu(tester);
      await tapMenuItem(tester, 'سورة أخرى');
      expect(find.text('اختر سورة'), findsOneWidget);
      expect(find.text('البقرة'), findsWidgets);

      await tester.tap(find.text('البقرة').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('اختر سورة'), findsNothing);
    });
  });

  testWidgets('شريط الزوم مستمر بلا تقسيمات وفي أسفل الشاشة',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('hafs')!, 17));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.divisions, isNull,
          reason: 'بلا divisions: السحب المستمر بدل القفز بين 30 نقطة');
      expect(slider.min, 1.0);
      expect(slider.max, 4.0);
      // شريط الزوم في أسفل الشاشة حيث كان الشريط الأخضر.
      expect(tester.getCenter(find.byType(Slider)).dy,
          greaterThan(800 * 0.85));
      // زرارا التكبير والتصغير وملء الشاشة ما زالا موجودين.
      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
      expect(find.byIcon(Icons.zoom_in), findsOneWidget);
      expect(find.byIcon(Icons.zoom_out), findsOneWidget);
    });
  });

  testWidgets('العنوان أعلى الشاشة والتبويبان في شريط سفلي وزرار الإعدادات في الشريط العلوي',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    // العنوان في الشريط العلوي.
    expect(find.text('مصاحف القراءات العشر'), findsOneWidget);
    // التبويبان في شريط سفلي أسفل الصفحة تمامًا (تحت العنوان
    // والمحتوى، وملاصق لأسفل الشاشة).
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    final titleTop =
        tester.getTopLeft(find.text('مصاحف القراءات العشر')).dy;
    final navTop =
        tester.getTopLeft(find.byType(BottomNavigationBar)).dy;
    expect(navTop, greaterThan(titleTop + 100));
    expect(
      tester.getBottomLeft(find.byType(BottomNavigationBar)).dy,
      greaterThan(550),
    );
    expect(find.text('المصاحف'), findsOneWidget);
    expect(find.text('المتون'), findsOneWidget);

    // زرار الإعدادات في الشريط العلوي ويفتح الإعدادات.
    expect(find.byIcon(Icons.settings), findsOneWidget);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsOneWidget);
  });

  testWidgets('قائمة العلامات: 4 أنواع للحفظ وصيغة "متابعة" للقفز',
      (WidgetTester tester) async {
    // بلا هذا يرمي SharedPreferences خطأ MissingPlugin في الاختبار.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('hafs')!, 17));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byIcon(Icons.bookmark));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('حفظ علامة 1 هنا'), findsOneWidget);
      expect(find.text('حفظ علامة 2 هنا'), findsOneWidget);
      expect(find.text('حفظ الورد هنا'), findsOneWidget);
      expect(find.text('حفظ الإجازة هنا'), findsOneWidget);
      // بلا إشارات محفوظة بعد: لا عناصر "متابعة".
      expect(find.textContaining('متابعة'), findsNothing);

      // حفظ الورد ثم إعادة فتح القائمة: يظهر "متابعة الورد".
      await tester.tap(find.text('حفظ الورد هنا'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      // رسالة التأكيد تثبت اكتمال الحفظ وإعادة التحميل.
      expect(find.textContaining('تم حفظ الورد:'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.bookmark));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('المتابعة:'), findsOneWidget);
      expect(find.textContaining('متابعة الورد:'), findsOneWidget);
      expect(find.textContaining('متابعة علامة 1:'), findsNothing);
    });
  });

  testWidgets('أزرار التقليب جنب شريط الزوم: سهمان بلا رقم صفحة',
      (WidgetTester tester) async {
    await readerTest(tester, () async {
      await tester.pumpWidget(readerApp(findBook('hafs')!, 17));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(tester.getCenter(find.byIcon(Icons.chevron_left)).dy,
          greaterThan(800 * 0.8));
      expect(tester.getCenter(find.byIcon(Icons.chevron_right)).dy,
          greaterThan(800 * 0.8));
      // بلا رقم صفحة بجانب الأسهم.
      expect(find.textContaining('صفحة'), findsNothing);

      // الضغطة على سهم التالي تقلّب الصفحة بلا خطأ.
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    });
  });
}
