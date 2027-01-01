// اختبارات النسخة التجريبية: نافع/قالون/ورش، المفتاح المنزلق،
// أقسام الإعدادات، القارئ، العلامات، والشواهد.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/shawahid_trial.dart';
import 'package:mushaf/data/trial_store.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/screens/home_screen.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:mushaf/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    darkModeNotifier.value = false;
    newLookNotifier.value = false;
  });

  test('page assets and surah names cover juz 1', () {
    expect(trialPageCount, 21);
    expect(trialPageAsset(1), 'assets/pages/qaloon-juz1/p01.webp');
    expect(trialPageAsset(21), 'assets/pages/qaloon-juz1/p21.webp');
    expect(trialSurahForPage(1), 'الفاتحة');
    expect(trialSurahForPage(2), 'البقرة');
    expect(trialSurahForPage(21), 'البقرة');
  });

  test('marks and last page persist in trial store', () async {
    await TrialStore.setLastPage(7);
    expect(await TrialStore.lastPage(), 7);
    await TrialStore.setMark(2, 11);
    expect((await TrialStore.marks())[2], 11);
    await TrialStore.deleteMark(2);
    expect(await TrialStore.marks(), isEmpty);
    await TrialStore.setLaunchMode(LaunchMode.lastPosition);
    expect(await TrialStore.launchMode(), LaunchMode.lastPosition);
  });

  test('shawahid juz1 qaloon loads with bayts from al-Wafi', () async {
    final page1 = await trialShawahidForPage(1);
    expect(page1, isNotEmpty);
    expect(page1.first.word, contains('مَلِكِ'));
    expect(page1.first.bayts, isNotEmpty);
    expect(page1.first.bayts.first.n, 108);
    expect(page1.first.bayts.first.text, isNotEmpty);
  });

  testWidgets('home: Nafi expands to Qaloon + disabled Warsh', (tester) async {
    await tester.pumpWidget(_wrap(const HomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('نافع المدني'), findsOneWidget);
    expect(find.text('قالون عن نافع'), findsNothing);

    await tester.tap(find.text('نافع المدني'));
    await tester.pumpAndSettle();

    expect(find.text('قالون عن نافع'), findsOneWidget);
    expect(find.text('ورش عن نافع'), findsOneWidget);
    expect(find.text('غير متاح في النسخة التجريبية'), findsOneWidget);

    await tester.tap(find.text('ورش عن نافع'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ورش غير متاح في التجريبي'), findsOneWidget);
  });

  testWidgets('pill switch moves to mutun tab with 3 mutun', (tester) async {
    await tester.pumpWidget(_wrap(const HomeScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('المتون').last);
    await tester.pumpAndSettle();

    expect(find.text('متن الشاطبية'), findsOneWidget);
    expect(find.text('متن المقدمة الجزرية'), findsOneWidget);
    expect(find.text('تحفة الأطفال'), findsOneWidget);

    await tester.tap(find.text('المصاحف').last);
    await tester.pumpAndSettle();
    expect(find.text('نافع المدني'), findsOneWidget);
  });

  testWidgets('settings is sectioned, each section opens its page',
      (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();

    for (final title in [
      'المظهر',
      'المصحف والقراءة',
      'العلامات والحفظ',
      'المتون والشرح',
      'عام',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }

    await tester.tap(find.text('المظهر'));
    await tester.pumpAndSettle();
    expect(find.text('الوضع الليلي'), findsOneWidget);
    expect(find.text('الثيم الليلي'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عام'));
    await tester.pumpAndSettle();
    expect(find.text('عند فتح التطبيق'), findsOneWidget);
    expect(find.textContaining('2.15.0-trial'), findsWidgets);
  });

  testWidgets('reader shows page, chrome toggles on tap', (tester) async {
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    expect(find.text('صفحة 3 من 21'), findsOneWidget);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);

    // لمس الصفحة يخفي الشريطين ثم يعيدهما.
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    final bottomBar = tester.widget<AnimatedPositioned>(
      find.byType(AnimatedPositioned).last,
    );
    expect(bottomBar.bottom, lessThan(0));

    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.text('صفحة 3 من 21'), findsOneWidget);
  });

  testWidgets('dark mode toggle in appearance applies', (tester) async {
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();
    expect(darkModeNotifier.value, isFalse);

    await UiPrefsStore.setDarkMode(true);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(HomeScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}
