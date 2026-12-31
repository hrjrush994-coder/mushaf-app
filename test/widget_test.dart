import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/data/surahs.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  /// نفس إعدادات التطبيق الحقيقي (عربي RTL)؛ بدونهما يعود
  /// MaterialApp إلى الإنجليزية LTR فتتقلب مواضع الأزرار.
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

  testWidgets('البحث يجد كل الروايات الـ 25', (WidgetTester tester) async {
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
      await tester.pumpWidget(readerApp(book, 17));
      // تحميل الـ PDF يفشل في بيئة الاختبار (بلا مشغّل أصلي)؛
      // نكتفي بضخّات محدودة بدل pumpAndSettle (المؤشر يدور بلا نهاية).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // العنوان العلوي حيّ: سورة الصفحة الحالية (17 في البقرة).
      expect(find.text('سورة البقرة'), findsOneWidget);

      // زر المقارنة في الشريط العلوي يفتح قائمة منسدلة صغيرة.
      await tester.tap(find.byIcon(Icons.compare_arrows));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('البزي عن ابن كثير'), findsWidgets);

      // اختيار رواية للمقارنة: يظهر شريط المقارنة (الصفحة 17
      // في سورة البقرة) للطرفين.
      await tester.tap(find.text('البزي عن ابن كثير').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('سورة البقرة'), findsOneWidget);

      // ترتيب شريط المقارنة من فوق لتحت: اسم السورة، ثم
      // الروايتان (الأساسية يمينًا والثانية شمالًا)، ثم الأزرار.
      // الصفحة 17 في سورة البقرة.
      final surahY = tester.getTopLeft(find.text('سورة البقرة')).dy;
      // 'ورش عن نافع' يظهر مرتين: اسم الرواية الأساسية في شريط
      // المقارنة + عنوان الشريط العلوي؛ الأول في ترتيب الشجرة
      // هو شريط المقارنة (جسم Scaffold قبل AppBar).
      final mainName = find.text('ورش عن نافع').first;
      final secondName = find.text('البزي عن ابن كثير');
      final namesY = tester.getTopLeft(mainName).dy;
      final controlsY = tester.getTopLeft(find.byIcon(Icons.swap_horiz)).dy;
      expect(surahY, lessThan(namesY));
      expect(namesY, lessThan(controlsY));
      expect(
        tester.getCenter(mainName).dx,
        greaterThan(tester.getCenter(secondName).dx),
        reason: 'الرواية الأساسية يمينًا والثانية شمالًا',
      );
      expect(find.byIcon(Icons.close), findsWidgets);

      // تغيير الرواية الثانية من القائمة المنسدلة في نفس الشاشة:
      // يبقى شريط المقارنة على سورة البقرة (إصلاح قفز المقارنة
      // لبداية السورة).
      await tester.tap(secondName);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('قنبل عن ابن كثير'), findsOneWidget);
      await tester.tap(find.text('قنبل عن ابن كثير'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('سورة البقرة'), findsOneWidget);
      expect(find.text('قنبل عن ابن كثير'), findsOneWidget);
    }, (Object error, StackTrace stack) {
      if (error is PlatformNotSupportedException) return;
      Error.throwWithStackTrace(error, stack);
    });
  });

  testWidgets('شريط الزوم أسفل الشاشة وزرار ملء الشاشة يمينًا والتنقّل الجانبي',
      (WidgetTester tester) async {
    await runZonedGuarded(() async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      final book = findBook('warsh')!;
      await tester.pumpWidget(readerApp(book, 17));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      const screenH = 800.0;
      const screenW = 400.0;

      // شريط الزوم موجود في الربع السفلي من الشاشة (تحت المصحف).
      final slider = find.byType(Slider);
      expect(slider, findsOneWidget);
      expect(tester.getCenter(slider).dy, greaterThan(screenH * 0.8));

      // أزرار التقليب في الربع الأيمن أسفل الشاشة (طلب يوسف
      // 2026-12-12)، وشريط الزوم في الثلاثة أرباع الباقية.
      expect(tester.getCenter(find.byIcon(Icons.chevron_right)).dx,
          greaterThan(screenW * 0.75));
      expect(tester.getCenter(find.byIcon(Icons.chevron_left)).dx,
          greaterThan(screenW * 0.75));
      final fullScreen = find.byIcon(Icons.fullscreen);
      expect(fullScreen, findsOneWidget);
      expect(tester.getTopRight(fullScreen).dx, lessThan(screenW * 0.75));
      expect(tester.getCenter(fullScreen).dy, greaterThan(screenH * 0.8));

      // سهم التنقّل الأوسط في الشريط السفلي (لا دايرة عائمة).
      final circle = find.byIcon(Icons.keyboard_arrow_up);
      expect(circle, findsOneWidget);
      expect(tester.getCenter(circle).dx, closeTo(screenW / 2, 2));
      expect(tester.getCenter(circle).dy, greaterThan(screenH * 0.8));
      await tester.tap(circle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('القائمة الرئيسية'), findsOneWidget);
      expect(find.text('رواية أخرى'), findsOneWidget);
      expect(find.text('سورة أخرى'), findsOneWidget);
      expect(find.text('الانتقال إلى صفحة'), findsOneWidget);
      expect(find.text('متن آخر'), findsNothing);
      expect(find.text('تصفح الأبواب'), findsNothing);
      // الشريط الأخضر أُزيل: لا مؤشر "صفحة X من Y" ولا زرار "اذهب".
      expect(find.textContaining('من 604'), findsNothing);
      expect(find.text('اذهب'), findsNothing);
    }, (Object error, StackTrace stack) {
      if (error is PlatformNotSupportedException) return;
      Error.throwWithStackTrace(error, stack);
    });
  });

  testWidgets('ملء الشاشة لا يخرج بضغطة الصفحة، بزراره فقط',
      (WidgetTester tester) async {
    await runZonedGuarded(() async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      await tester.pumpWidget(readerApp(findBook('warsh')!, 17));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pump();
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
      expect(find.byType(Slider), findsNothing);

      // ضغطة على الصفحة: لا خروج ولا إظهار أشرطة.
      await tester.tapAt(const Offset(200, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
      expect(find.byType(Slider), findsNothing);

      // الخروج بالزرار أسفل اليمين وحده.
      await tester.tap(find.byIcon(Icons.fullscreen_exit));
      await tester.pump();
      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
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
      'assets/mushaf-03-albuzi.pdf': 3010647,
      'assets/mushaf-05-dori-abi-amr.pdf': 2996297,
      'assets/mushaf-06-alsosi.pdf': 3012530,
      'assets/mushaf-08-thakwaan.pdf': 2653766,
      'assets/mushaf-10-hafs.pdf': 2921022,
      'assets/mushaf-14-dori-kisai.pdf': 3008665,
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
      expect(
          surahs[i].startPage, greaterThanOrEqualTo(surahs[i - 1].startPage));
      expect(surahs[i].startPage, lessThanOrEqualTo(604));
    }
  });

  test('تجميع المصاحف على الأئمة العشرة + الأصبهاني منفردًا', () {
    expect(imamGroups.length, 10);
    // المجموعات تغطي 24 مصحفًا، والأصبهاني وحده في الآخر = 25.
    final groupedIds =
        imamGroups.expand((g) => g.bookIds).toList(growable: false);
    expect(groupedIds.length, 24);
    expect(groupedIds.toSet().length, 24);
    expect(groupedIds.contains(asbahaniId), isFalse);
    expect(
      <String>{...groupedIds, asbahaniId},
      mushafs.map((b) => b.id).toSet(),
    );
    // كل مجموعة إمام لها راويان، ما عدا حمزة (روايتان
    // بمذهبين = 4) والكسائي (أبو الحارث والمذهبان والدوري = 4).
    for (final group in imamGroups) {
      final expected =
          (group.name == 'حمزة الكوفي' || group.name == 'الكسائي الكوفي')
              ? 4
              : 2;
      expect(group.bookIds.length, expected, reason: group.name);
      expect(group.books.length, expected, reason: group.name);
    }
    expect(imamGroups.first.name, 'نافع المدني');
    expect(imamGroups.first.bookIds, <String>['qaloon', 'warsh']);
    expect(findBook(asbahaniId)?.title, contains('الأصبهاني'));
    // التثبيت: تبديل الحالة ذهابًا وإيابًا عبر التخزين.
    // (يُختبر هنا منطق القائمة فقط؛ التخزين نفسه في BookmarkStore.)
  });

  test('حمزة بمذهبين والكسائي بالمذهبين مع بقاء الأصلين', () {
    final hamza = imamGroups.firstWhere((g) => g.name == 'حمزة الكوفي');
    expect(hamza.sections.map((s) => s.title), <String>[
      'مذهب أبي الفتح فارس',
      'مذهب أبي الحسن طاهر بن غلبون',
    ]);
    expect(hamza.sections[0].bookIds, <String>['khalaf', 'khallad']);
    expect(
        hamza.sections[1].bookIds, <String>['khalaf-hasan', 'khallad-hasan']);
    expect(hamza.bookIds,
        <String>['khalaf', 'khallad', 'khalaf-hasan', 'khallad-hasan']);
    // المعرّفات القديمة لمذهب أبي الفتح: العلامات والاستئناف
    // المحفوظة تفتح الكتاب نفسه، واسماه الصريحان يُحَلّان إليه.
    expect(findBook('khalaf')!.asset, 'assets/mushaf-11a-khalaf-fath.pdf');
    expect(findBook('khallad')!.asset, 'assets/mushaf-12a-khallad-fath.pdf');
    expect(findBook('khalaf-fath')!.id, 'khalaf');
    expect(findBook('khallad-fath')!.id, 'khallad');
    expect(findBook('khalaf-hasan')!.asset,
        'assets/mushaf-11b-khalaf-hasan.pdf');
    expect(findBook('khallad-hasan')!.asset,
        'assets/mushaf-12b-khallad-hasan.pdf');
    expect(findBook('khalaf')!.subtitle, contains('مذهب أبي الفتح فارس'));
    expect(findBook('khallad-hasan')!.subtitle,
        contains('مذهب أبي الحسن طاهر بن غلبون'));

    final kisai = imamGroups.firstWhere((g) => g.name == 'الكسائي الكوفي');
    // أبو الحارث والدوري باقيان، والمذهبان بينهما.
    expect(kisai.bookIds,
        <String>['alhareth', 'dori-kisai', 'kisai2', 'dori-kisai2']);
    expect(kisai.sections.map((e) => e.title),
        <String>['المذهب الأول', 'المذهب الثاني']);
    expect(kisai.sections.first.bookIds,
        <String>['alhareth', 'dori-kisai']);
    expect(kisai.sections.last.bookIds,
        <String>['kisai2', 'dori-kisai2']);
    expect(findBook('alhareth')!.asset, 'assets/mushaf-13a-kisai1.pdf');
    expect(findBook('dori-kisai')!.asset,
        'assets/mushaf-14a-dori-kisai1.pdf');
    expect(findBook('kisai2')!.asset, 'assets/mushaf-13b-kisai2.pdf');
    expect(findBook('dori-kisai2')!.asset,
        'assets/mushaf-14b-dori-kisai2.pdf');
    expect(findBook('alhareth')!.subtitle, contains('المذهب الأول'));
    expect(findBook('dori-kisai')!.subtitle, contains('المذهب الأول'));
    expect(findBook('kisai2')!.subtitle, contains('المذهب الثاني'));
    expect(findBook('dori-kisai2')!.subtitle, contains('المذهب الثاني'));
    expect(findBook('kisai1')!.id, 'alhareth');
  });

  testWidgets('توسيع حمزة يُظهر عنواني المذهبين وخلف وخلاد تحتهما',
      (WidgetTester tester) async {
    // سطح طويل حتى تظهر حمزة ومذهباه بلا تمرير.
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('حمزة الكوفي'));
    await tester.pumpAndSettle();
    expect(find.text('مذهب أبي الفتح فارس'), findsOneWidget);
    expect(find.text('مذهب أبي الحسن طاهر بن غلبون'), findsOneWidget);
    // خلف وخلاد تحت كل مذهب.
    expect(find.text('خلف عن حمزة'), findsNWidgets(2));
    expect(find.text('خلاد عن حمزة'), findsNWidgets(2));
    // والكسائي: أبو الحارث والمذهبان والدوري.
    await tester.tap(find.text('الكسائي الكوفي'));
    await tester.pumpAndSettle();
    expect(find.text('أبي الحارث عن الكسائي'), findsOneWidget);
    expect(find.text('أبي الحارث عن الكسائي — المذهب الأول'), findsOneWidget);
    expect(find.text('أبي الحارث عن الكسائي — المذهب الثاني'), findsOneWidget);
    expect(find.text('الدوري عن الكسائي'), findsOneWidget);
  });

  test('بيانات المصاحف والمتون مكتملة', () {
    expect(mushafs.length, 25);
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
    // صفحات أبواب صُحّحت بعد مراجعة كل باب على صفحات الـ PDF
    // (2026-12-12): كل باب يفتح على صفحة عنوانه بالضبط.
    int chapterPage(String title) =>
        shatibiyyah.chapters.firstWhere((c) => c.title == title).page;
    expect(chapterPage('مطلب أسماء القراء ورواتهم'), 11);
    expect(chapterPage('اصطلاح النظم'), 13);
    expect(chapterPage('هاء الكناية'), 21);
    expect(chapterPage('وقف حمزة وهشام على الهمز'), 27);
    expect(chapterPage('الجاثية والأحقاف'), 91);
    expect(chapterPage('ومن سورة المجادلة إلى سورة ق'), 93);
    // عنوان الباب الحيّ لصفحة ما (لشريط القارئ العلوي).
    expect(chapterNameForPage(shatibiyyah, 20),
        'إدغام الحرفين المتقاربين في كلمة وفي كلمتين');
    expect(chapterNameForPage(shatibiyyah, 21), 'هاء الكناية');
    expect(chapterNameForPage(shatibiyyah, 22), 'المد والقصر');
  });

  testWidgets('علامات الحفظ في درج من اليمين لا في الرئيسية',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'bookmark_mark1_book': 'hafs',
      'bookmark_mark1_page': 10,
      'bookmark_mark2_book': 'warsh',
      'bookmark_mark2_page': 20,
      'bookmark_wird_book': 'hafs',
      'bookmark_wird_page': 30,
      'bookmark_ijazah_book': 'warsh',
      'bookmark_ijazah_page': 40,
    });
    addTearDown(
      () => SharedPreferences.setMockInitialValues(<String, Object>{}),
    );
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();

    // لا كروت علامات في الرئيسية؛ أيقونة القائمة تفتح الدرج.
    expect(find.text('علامة 1'), findsNothing);
    await tester.tap(find.byTooltip('علامات الحفظ'));
    await tester.pumpAndSettle();
    expect(find.text('علامات الحفظ'), findsOneWidget);
    expect(find.text('علامة 1'), findsOneWidget);
    expect(find.text('علامة 2'), findsOneWidget);
    expect(find.text('الورد'), findsOneWidget);
    expect(find.text('الإجازة'), findsOneWidget);
    // الدرج من اليمين: عنوانه في النصف الأيمن من الشاشة.
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(
        tester.getCenter(find.text('علامات الحفظ')).dx, greaterThan(width / 2));
  });
}
