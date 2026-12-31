// اختبارات v2.8 (واجهة): صفحة بيضاء بلا خيار أصفر، نقطة
// مفاتيح الإعدادات ظاهرة مفتوحًا ومغلقًا، تقليب أسهم
// المقارنة يحفظ موضع التمرير في النصفين، إنهاء المقارنة
// يبقى على الصفحة نفسها، ومنتقي أيقونة التطبيق.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:mushaf/screens/settings_screen.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('تقليب أسهم المقارنة يحفظ موضع التمرير', () {
    test('سحب المقارنة: لليمين التالية ولليسار السابقة كالقارئ العادي', () {
      expect(compareSwipeDelta(800), 1);
      expect(compareSwipeDelta(-800), -1);
      expect(compareSwipeDelta(100), 0);
      expect(compareSwipeDelta(-100), 0);
    });

    test('الصفحة التالية بنفس إزاحتي النصفين بالضبط', () {
      final plan = planCompareArrowFlip(
        currentPage: 37,
        delta: 1,
        firstPage: 1,
        lastPage: 604,
        primaryOffset: 412.5,
        secondaryOffset: 412.5,
      );
      expect(plan.targetPage, 38);
      expect(plan.primaryOffset, 412.5);
      expect(plan.secondaryOffset, 412.5);
    });

    test('الصفحة السابقة بنفس الإزاحتين ولو اختلفتا', () {
      final plan = planCompareArrowFlip(
        currentPage: 37,
        delta: -1,
        firstPage: 1,
        lastPage: 604,
        primaryOffset: 300,
        secondaryOffset: 288.25,
      );
      expect(plan.targetPage, 36);
      expect(plan.primaryOffset, 300);
      expect(plan.secondaryOffset, 288.25);
    });

    test('لا تجاوز لحدّي الكتاب والإزاحة محفوظة عند الحد', () {
      final first = planCompareArrowFlip(
        currentPage: 1,
        delta: -1,
        firstPage: 1,
        lastPage: 604,
        primaryOffset: 120,
        secondaryOffset: 120,
      );
      expect(first.targetPage, 1);
      expect(first.primaryOffset, 120);
      final last = planCompareArrowFlip(
        currentPage: 604,
        delta: 1,
        firstPage: 1,
        lastPage: 604,
        primaryOffset: 500,
        secondaryOffset: 500,
      );
      expect(last.targetPage, 604);
      expect(last.secondaryOffset, 500);
    });

    test('الإزاحة المحفوظة تُقصّ لنطاق النصف الجديد لا تُصفَّر', () {
      expect(
        preservedCompareOffset(offset: 412.5, minExtent: 0, maxExtent: 600),
        412.5,
      );
      // صفحة جديدة أقصر: أقرب موضع ممكن، لا أعلى الصفحة.
      expect(
        preservedCompareOffset(offset: 700, minExtent: 0, maxExtent: 600),
        600,
      );
      expect(
        preservedCompareOffset(offset: -5, minExtent: 0, maxExtent: 600),
        0,
      );
    });
  });

  group('إنهاء المقارنة يبقى على الصفحة نفسها', () {
    test('صفحة الاستعادة هي الحالية لا صفحة بدء الجلسة/السورة', () {
      // بدأت الجلسة/المقارنة من صفحة 2 (بداية البقرة) وقرأ
      // حتى 37: الإنهاء يبقى على 37.
      expect(
        compareExitRestorePage(currentPage: 37, firstPage: 1, lastPage: 604),
        37,
      );
      expect(
        compareExitRestorePage(currentPage: 604, firstPage: 1, lastPage: 604),
        604,
      );
    });

    test('حدث الصفحة القديمة أثناء التثبيت يُتجاهل', () {
      // PageView المعاد بناؤه يستعيد صفحة إنشاء الجلسة (2)
      // بينما المطلوب تثبيت 37: الحدث القديم مرفوض، وحدث
      // الصفحة المطلوبة مقبول، وبلا تثبيت لا رفض أصلًا.
      expect(
        shouldIgnoreStalePageChange(incomingPage: 2, restoringPage: 37),
        isTrue,
      );
      expect(
        shouldIgnoreStalePageChange(incomingPage: 37, restoringPage: 37),
        isFalse,
      );
      expect(
        shouldIgnoreStalePageChange(incomingPage: 2, restoringPage: null),
        isFalse,
      );
    });
  });

  group('نقطة مفاتيح التبديل ظاهرة في الحالتين', () {
    for (final dark in <bool>[false, true]) {
      test('ثيم ${dark ? 'ليلي' : 'نهاري'}: النقطة ≠ المسار مفتوحًا ومغلقًا',
          () {
        final theme = mushafSwitchTheme(dark: dark);
        final onThumb = theme.thumbColor!.resolve(<WidgetState>{
          WidgetState.selected,
        });
        final onTrack = theme.trackColor!.resolve(<WidgetState>{
          WidgetState.selected,
        });
        final offThumb = theme.thumbColor!.resolve(<WidgetState>{});
        final offTrack = theme.trackColor!.resolve(<WidgetState>{});
        expect(onThumb, isNot(onTrack));
        expect(offThumb, isNot(offTrack));
      });
    }
  });

  group('أيقونات التطبيق البديلة', () {
    test('خمسة خيارات: فانوس أساسية + أربع بدائل بأسماء معلنة وملفات موجودة',
        () {
      expect(appIconOptions.length, 5);
      expect(appIconOptions.first.nativeName, isNull);
      final names = appIconOptions.skip(1).map((o) => o.nativeName).toList();
      expect(
        names,
        <String>[
          'AppIconKaaba',
          'AppIconTasbih',
          'AppIconPages',
          'AppIconDome',
        ],
      );
      for (final option in appIconOptions) {
        expect(File(option.asset).existsSync(), isTrue, reason: option.asset);
      }
      // كل بديلة معلنة في Info.plist ولها مجموعة أيقونات كاملة.
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      for (final name in names) {
        expect(plist, contains('<key>$name</key>'), reason: name);
        expect(pbxproj, contains(name!), reason: name);
        final setDir = Directory('ios/Runner/Assets.xcassets/$name.appiconset');
        expect(setDir.existsSync(), isTrue, reason: name);
        expect(
          File('${setDir.path}/$name-1024x1024@1x.png').existsSync(),
          isTrue,
          reason: name,
        );
        expect(
          File('${setDir.path}/$name-60x60@3x.png').existsSync(),
          isTrue,
          reason: name,
        );
      }
      expect(
        pbxproj,
        contains('ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES'),
      );
    });
  });

  Widget settingsApp() => const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: SettingsScreen(),
      );

  testWidgets('الإعدادات: لا لون صفحة/أصفر، والمفاتيح نقطتها ظاهرة',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'page_bg_yellow': true,
    });
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    await tester.pumpWidget(settingsApp());
    await tester.pumpAndSettle();

    // لا خيار لون صفحة ولا أصفر/أبيض للاختيار بينهما.
    expect(find.text('لون الصفحة'), findsNothing);
    expect(find.text('أصفر'), findsNothing);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
    // اختيار الأصفر القديم حُذف عند التحميل (الصفحة بيضاء).
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('page_bg_yellow'), isFalse);

    // كل مفاتيح الإعدادات: نقطة مفتوحًا ≠ مسارها، ونقطة
    // مغلقًا ≠ مسارها، في الحالتين معًا.
    final tiles =
        tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).toList();
    expect(tiles.length, 5); // + المظهر الجديد
    for (final tile in tiles) {
      expect(tile.activeThumbColor, isNotNull);
      expect(tile.activeTrackColor, isNotNull);
      expect(tile.activeThumbColor, isNot(tile.activeTrackColor));
      expect(tile.inactiveThumbColor, isNotNull);
      expect(tile.inactiveTrackColor, isNotNull);
      expect(tile.inactiveThumbColor, isNot(tile.inactiveTrackColor));
    }

    // منتقي الثيم الليلي بثيماته الستة (الزمردي افتراضيًا).
    expect(darkPalettes.length, 6);
    expect(darkPaletteNotifier.value.id, 'emerald');
    for (final label in <String>[
      'زمردي وذهبي',
      'فحمي وذهبي',
      'عنابي وذهبي',
      'بترولي وكريمي',
      'بني برونزي وذهبي',
      'أخضر أسود ونعناعي',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // منتقي الأيقونة بخياراته الخمسة.
    expect(find.text('أيقونة التطبيق'), findsOneWidget);
    for (final label in <String>[
      'الفانوس',
      'الكعبة',
      'السبحة',
      'الصفحات',
      'القبة',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('منتقي الأيقونة: نجاح يحفظ الاختيار وفشل يبقيه كما هو',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    String? systemIcon;
    var failNext = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AppIconStore.channel, (call) async {
      switch (call.method) {
        case 'getAlternateIconName':
          return systemIcon;
        case 'setAlternateIconName':
          if (failNext) {
            throw PlatformException(code: 'set_failed', message: 'boom');
          }
          systemIcon =
              (call.arguments as Map<dynamic, dynamic>)['name'] as String?;
          return null;
        default:
          return null;
      }
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(AppIconStore.channel, null),
    );

    await tester.pumpWidget(settingsApp());
    await tester.pumpAndSettle();

    // اختيار الذهبية: تتبدل فعليًا ويُحفظ الاختيار.
    await tester.tap(find.text('الكعبة'));
    await tester.pumpAndSettle();
    expect(systemIcon, 'AppIconKaaba');
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppIconStore.prefsKey), 'AppIconKaaba');
    expect(find.textContaining('تم تغيير أيقونة التطبيق'), findsOneWidget);
    // إفساح المجال لرسالة الخطأ التالية (الرسائل تتتابع).
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // فشل تبديل الليلية: رسالة خطأ والاختيار المحفوظ كما هو.
    failNext = true;
    await tester.tap(find.text('السبحة'));
    await tester.pumpAndSettle();
    expect(systemIcon, 'AppIconKaaba');
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppIconStore.prefsKey), 'AppIconKaaba');
    expect(
      find.text('تعذّر تغيير أيقونة التطبيق، حاول مرة أخرى.'),
      findsOneWidget,
    );
  });

  testWidgets('تقليب أسهم المقارنة ثم إنهاؤها يبقى على الصفحة الجديدة',
      (WidgetTester tester) async {
    // pdfx يرمي PlatformNotSupportedException على منصة
    // الاختبار؛ نصرفه فقط كما في اختبارات القارئ السابقة.
    await runZonedGuarded(() async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      SharedPreferences.setMockInitialValues(<String, Object>{});
      // صفحة 49 آخر البقرة؛ التالية 50 أول آل عمران، فيظهر
      // أي رجوع لصفحة بدء الجلسة (49) في العنوان فورًا.
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ReaderScreen(book: findBook('warsh')!, initialPage: 49),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('سورة البقرة'), findsOneWidget);

      // بدء المقارنة على نفس الصفحة.
      await tester.tap(find.byIcon(Icons.compare_arrows));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('البزي عن ابن كثير').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('سورة البقرة'), findsOneWidget);

      // سهم الصفحة التالية أسفل الشاشة أثناء المقارنة.
      await tester.tap(find.byTooltip('الصفحة التالية'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('سورة آل عمران'), findsOneWidget);

      // إنهاء المقارنة: يبقى على آل عمران (صفحة 50)، لا يرجع
      // للبقرة/صفحة بدء الجلسة.
      await tester.tap(find.byTooltip('إنهاء المقارنة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text('سورة آل عمران'), findsOneWidget);
      expect(find.text('سورة البقرة'), findsNothing);
    }, (Object error, StackTrace stack) {
      if (error is PlatformNotSupportedException) return;
      Error.throwWithStackTrace(error, stack);
    });
  });
}
