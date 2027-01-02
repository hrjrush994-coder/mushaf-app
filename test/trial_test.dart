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
import 'package:mushaf/ui/premium.dart';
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
    keywordsShownNotifier.value = true;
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
    expect(find.textContaining('2.15.1-trial'), findsWidgets);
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

  test('exit transition has no dead zone (settings exit stutter fix)', () {
    // الحركة تبدأ من أول إطار (لا وقفة في البداية) وتستقر
    // بنعومة، وبهتان الخارجة وظهور الراجعة متكاملان.
    expect(premiumExitProgress(1), 0);
    expect(premiumExitProgress(0.75), closeTo(0.599, 0.01));
    expect(premiumExitProgress(0), 1);
    expect(premiumExitProgress(0.9), greaterThan(0.2));
    expect(mushafReturningOpacity(1), 0);
    expect(mushafReturningOpacity(0.75), closeTo(0.599, 0.01));
    expect(mushafReturningOpacity(0), 1);
    expect(mushafExitingOpacity(1), 1);
    expect(mushafExitingOpacity(0.75), closeTo(0.401, 0.01));
    expect(mushafExitingOpacity(0), 0);
    expect(mushafReturningOpacity(0.6) + mushafExitingOpacity(0.6),
        closeTo(1, 1e-9));
  });

  testWidgets('settings exit crossfades: home visible mid-exit',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          platform: TargetPlatform.iOS,
          pageTransitionsTheme: mushafPageTransitionsTheme,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  PremiumRoute<void>(
                    builder: (_) => Scaffold(
                      body: Center(
                        child: Builder(
                          builder: (context) => ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('صفحة الإعدادات'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('الرئيسية'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    expect(find.text('صفحة الإعدادات'), findsOneWidget);

    await tester.tap(find.text('صفحة الإعدادات'));
    await tester.pump();
    // ربع الخروج (440ms): الشاشتان ظاهرتان جزئيًا معًا،
    // لا خلفية فارغة ولا قفزة في النهاية.
    await tester.pump(const Duration(milliseconds: 110));
    double opacityOf(String text) {
      final opacities = tester
          .widgetList<Opacity>(
            find.ancestor(of: find.text(text), matching: find.byType(Opacity)),
          )
          .map((o) => o.opacity)
          .toList();
      return opacities.isEmpty ? 1 : opacities.reduce((a, b) => a * b);
    }

    expect(find.text('صفحة الإعدادات'), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(opacityOf('صفحة الإعدادات'), inInclusiveRange(0.2, 0.8));
    // الرئيسية حاضرة بكاملها تحتها تُكشف ببهتان الإعدادات
    // (بخلفيتها) تدريجيًا — لا خلفية فارغة تحجبها لآخر لحظة.
    expect(opacityOf('الرئيسية'), 1);
    await tester.pumpAndSettle();
    expect(find.text('صفحة الإعدادات'), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
  });

  test('qaloon page geometry: proportional, crop keeps all ink', () {
    // القصّ يحتوي حبر المحتوى المقيس في الصفحات الـ21
    // (0.0653–0.9351 × 0.0308–0.9656) بهامش آمن.
    expect(qaloonPageCrop.left, lessThan(0.0653));
    expect(qaloonPageCrop.right, greaterThan(0.9351));
    expect(qaloonPageCrop.top, lessThan(0.0308));
    expect(qaloonPageCrop.bottom, greaterThan(0.9656));
    // بين شريطي آيفون 14 برو ماكس تقريبًا: تملأ العرض
    // وطولها أكبر من العرض القديم ملء الشاشة (579) بلا مطّ.
    final size = qaloonPageDisplaySize(const Size(430, 683));
    expect(size.width, 430);
    expect(size.height, greaterThan(610));
    expect(size.width / size.height, closeTo(qaloonPageDisplayAspect, 1e-9));
    // مساحة قصيرة: يقيّدها الطول وتبقى النسبة نفسها.
    final short = qaloonPageDisplaySize(const Size(430, 500));
    expect(short.height, 500);
    expect(short.width / short.height, closeTo(qaloonPageDisplayAspect, 1e-9));
  });

  testWidgets('reader page fills width between bars, enlarged', (tester) async {
    tester.view.physicalSize = const Size(430 * 3, 932 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    final pageRect =
        tester.getRect(find.byKey(const ValueKey<String>('qaloon-page-3')));
    expect(pageRect.width, closeTo(430, 1));
    expect(pageRect.height, greaterThan(610));
    // داخل المساحة بين الشريطين: أسفل عنوان الشريط العلوي
    // وأعلى شريط الصفحة/التكبير السفلي.
    expect(pageRect.top,
        greaterThanOrEqualTo(tester.getRect(find.text('سورة البقرة')).bottom));
    expect(pageRect.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('صفحة 3 من 21')).top));
    // قالون بلا شريط كلمات أصلًا: لا شريط مفتوحًا أو مغلقًا.
    expect(find.byKey(const ValueKey<String>('keywords-strip')), findsNothing);
    keywordsShownNotifier.value = false;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('keywords-strip')), findsNothing);
    expect(
        tester
            .getRect(find.byKey(const ValueKey<String>('qaloon-page-3')))
            .height,
        closeTo(pageRect.height, 1));
  });

  testWidgets('keywords strip mechanism: on shows, off enlarges verses',
      (tester) async {
    // شريط افتراضي للاختبار فقط (قالون الحقيقي بلا شريط):
    // يثبت أن الآلية تعمل لمصحف له شريط أصلي.
    const strip = KeywordsStrip(
      asset: 'assets/pages/qaloon-juz1/p03.webp',
      crop: Rect.fromLTRB(0.1, 0.85, 0.9, 0.95),
      sourceSize: qaloonPageSourceSize,
    );
    expect(qaloonKeywordsStrip, isNull);
    expect(keywordsStripVisible(qaloonKeywordsStrip, true), isFalse);
    expect(keywordsStripVisible(strip, true), isTrue);
    expect(keywordsStripVisible(strip, false), isFalse);

    keywordsShownNotifier.value = true;
    await tester.pumpWidget(
        _wrap(const ReaderScreen(initialPage: 3, keywordsStrip: strip)));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('keywords-strip')), findsOneWidget);
    final withStrip = tester
        .getRect(find.byKey(const ValueKey<String>('qaloon-page-3')))
        .height;

    keywordsShownNotifier.value = false;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('keywords-strip')), findsNothing);
    final withoutStrip = tester
        .getRect(find.byKey(const ValueKey<String>('qaloon-page-3')))
        .height;
    expect(withoutStrip, greaterThan(withStrip));
  });

  testWidgets('reading settings explains qaloon has no keywords box',
      (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المصحف والقراءة'));
    await tester.pumpAndSettle();
    expect(find.text('الكلمات المفتاحية'), findsOneWidget);
    expect(find.textContaining('قالون الأصلي بلا صندوق'), findsOneWidget);
  });
}
