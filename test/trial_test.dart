// اختبارات النسخة التجريبية: نافع/قالون/ورش، المفتاح المنزلق،
// أقسام الإعدادات، القارئ، العلامات، والشواهد.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/shawahid_trial.dart';
import 'package:mushaf/data/trial_store.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/screens/home_screen.dart';
import 'package:mushaf/screens/reader_screen.dart';
import 'package:mushaf/screens/settings_screen.dart';
import 'package:mushaf/ui/liquid_glass.dart';
import 'package:mushaf/ui/premium.dart';
import 'package:mushaf/ui/splash.dart';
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
    ornamentStyleNotifier.value = OrnamentStyle.stars;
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
    expect(find.textContaining('نسخ التكبير'), findsNothing);

    await tester.tap(find.text('نافع المدني'));
    await tester.pumpAndSettle();

    expect(find.textContaining('نسخ التكبير'), findsOneWidget);
    for (final copy in QaloonSizeCopy.values) {
      expect(find.text(copy.label), findsOneWidget, reason: copy.label);
    }
    expect(find.text('ورش عن نافع'), findsOneWidget);
    expect(find.text('غير متاح في النسخة التجريبية'), findsOneWidget);

    await tester.ensureVisible(find.text('ورش عن نافع'));
    await tester.pumpAndSettle();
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
    expect(find.textContaining('2.15.6-trial'), findsWidgets);
  });

  testWidgets('reader: shawahid word + original bottom zoom bar',
      (tester) async {
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    expect(find.text('سورة البقرة'), findsOneWidget);
    // «الشواهد» مكتوبة أعلى الشاشة كما في الأساسية.
    expect(find.text('الشواهد'), findsOneWidget);
    // الشريط السفلي الأصلي: سهمي تقليب، ملء شاشة، تكبير،
    // مؤشر زوم، تصغير، وقبة سهم القائمة الأوسط. لا كبسولة
    // رقم صفحة ولا مؤشر تنقل بين الصفحات.
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);
    expect(find.byIcon(Icons.zoom_in), findsOneWidget);
    expect(find.byIcon(Icons.zoom_out), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);
    expect(find.text('صفحة 3 من 21'), findsNothing);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 1.0);
    expect(slider.max, 4.0);
    expect(slider.divisions, isNull);
    expect(slider.value, 1.0);

    // لمس الصفحة يخفي الشريطين ثم يعيدهما.
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    final bottomBar = tester.widget<AnimatedPositioned>(
      find
          .ancestor(
              of: find.byType(Slider),
              matching: find.byType(AnimatedPositioned))
          .first,
    );
    expect(bottomBar.bottom, lessThan(0));

    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.text('الشواهد'), findsOneWidget);
  });

  testWidgets('reader flip arrows keep zoom, dome opens quick menu',
      (tester) async {
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    // التكبير بالزرار: 1 -> 1.5 كما في الأساسية (+0.5).
    await tester.tap(find.byIcon(Icons.zoom_in));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.5);

    // سهم التالية يقلب ويحفظ نفس الزوم على الصفحة الجديدة.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('qaloon-page-4')), findsWidgets);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.5);

    // سهم السابقة يرجع.
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('qaloon-page-3')), findsWidgets);

    // التصغير يعيد الزوم لواحد كما في الأساسية.
    await tester.tap(find.byIcon(Icons.zoom_out));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.0);

    // قبة السهم الأوسط تفتح قائمة التنقل السريع.
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up));
    await tester.pumpAndSettle();
    expect(find.text('القائمة الرئيسية'), findsOneWidget);
    expect(find.text('سورة أخرى'), findsOneWidget);
    expect(find.text('الانتقال إلى صفحة'), findsOneWidget);
  });

  testWidgets('fullscreen exits only via its button', (tester) async {
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    // زرار الخروج الدائري أسفل اليمين (وشريط الزوم مخفي
    // بشارته نفسها في الشجرة).
    expect(find.byIcon(Icons.fullscreen_exit), findsWidgets);

    // ضغطة الصفحة لا تخرج من ملء الشاشة.
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fullscreen_exit), findsWidgets);

    await tester.tap(find.byIcon(Icons.fullscreen_exit).last);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fullscreen), findsOneWidget);
    expect(find.text('الشواهد'), findsOneWidget);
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

  test('qaloon page geometry: full frame, no crop, width-sized', () {
    // الصورة كلها معروضة: الإطار الأخضر بكامله بلا قصّ.
    expect(qaloonPageFullRect, const Rect.fromLTRB(0, 0, 1, 1));
    expect(qaloonPageDisplayAspect, 2480 / 3340);
    // بين شريطي آيفون 14 برو ماكس تقريبًا: بعرض الشاشة
    // وطول تناسبي كامل الإطار، ويبقى فراغ أعلى/أسفل.
    final size = qaloonPageDisplaySize(const Size(430, 743));
    expect(size.width, 430);
    expect(size.height, closeTo(430 * 3340 / 2480, 0.01));
    expect(size.height, lessThan(743));
    expect(size.width / size.height, closeTo(qaloonPageDisplayAspect, 1e-9));
    // مساحة أقصر من طول الصفحة: تُصغَّر تناسبيًا حتى
    // يظهر الإطار كاملًا، فلا قصّ أبدًا.
    final short = qaloonPageDisplaySize(const Size(430, 500));
    expect(short.height, 500);
    expect(short.width, lessThan(430));
    expect(short.width / short.height, closeTo(qaloonPageDisplayAspect, 1e-9));
  });

  test('qaloon keywords are his own original three items', () {
    // من تعريف مصحف قالون في مصدره: وردي للمخالف لحفص،
    // أزرق للإدغام، أحمر للإمالة — لا عناصر ورش.
    expect(qaloonKeywords.map((k) => k.label).toList(),
        ['الحرف المخالف لحفص', 'الإدغام', 'الإمالة']);
    expect(qaloonKeywords.map((k) => k.colorValue).toList(),
        [0xFFFE00FE, 0xFF0000FE, 0xFFFE0000]);
    expect(keywordsStripVisible(true), isTrue);
    expect(keywordsStripVisible(false), isFalse);
  });

  testWidgets(
      'page full width, decoration only in empty space, '
      'qaloon strip toggles', (tester) async {
    tester.view.physicalSize = const Size(430 * 3, 932 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    keywordsShownNotifier.value = true;
    await tester.pumpWidget(_wrap(const ReaderScreen(initialPage: 3)));
    await tester.pumpAndSettle();

    final pageRect =
        tester.getRect(find.byKey(const ValueKey<String>('qaloon-page-3')));
    // كاملة الإطار بعرض الشاشة وطولها التناسبي الكامل.
    expect(pageRect.width, closeTo(430, 1));
    expect(pageRect.height, closeTo(430 * 3340 / 2480, 1));
    expect(pageRect.left, closeTo(0, 1));

    // الزخرفة في شريطي الفراغ أعلى الصفحة وأسفلها فقط:
    // مستطيلاهما لا يتقاطعان مع مستطيل الصفحة.
    final topBand =
        tester.getRect(find.byKey(const ValueKey<String>('reader-empty-top')));
    final bottomBand = tester
        .getRect(find.byKey(const ValueKey<String>('reader-empty-bottom')));
    expect(topBand.height, greaterThan(20));
    expect(bottomBand.height, greaterThan(20));
    expect(topBand.bottom, lessThanOrEqualTo(pageRect.top + 0.5));
    expect(bottomBand.top, greaterThanOrEqualTo(pageRect.bottom - 0.5));
    expect(topBand.overlaps(pageRect), isFalse);
    expect(bottomBand.overlaps(pageRect), isFalse);

    // شريط قالون الأصلي ظاهر بخياره المفتوح، بعناصره
    // الثلاثة داخل فراغ الصفحة أسفل الآيات، بلا عناصر ورش.
    expect(
        find.byKey(const ValueKey<String>('keywords-strip')), findsOneWidget);
    expect(find.text('الحرف المخالف لحفص'), findsOneWidget);
    expect(find.text('الإدغام'), findsOneWidget);
    expect(find.text('الإمالة'), findsOneWidget);
    expect(find.text('مد البدل'), findsNothing);
    expect(find.text('صلة ميم الجمع'), findsNothing);
    final stripRect =
        tester.getRect(find.byKey(const ValueKey<String>('keywords-strip')));
    expect(stripRect.top, greaterThan(pageRect.top + pageRect.height * 0.7));
    expect(stripRect.bottom, lessThan(pageRect.bottom));

    // إغلاق الخيار يخفي الشريط، والصفحة كاملة كما هي.
    keywordsShownNotifier.value = false;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('keywords-strip')), findsNothing);
    final pageAfter =
        tester.getRect(find.byKey(const ValueKey<String>('qaloon-page-3')));
    expect(pageAfter.width, closeTo(pageRect.width, 1));
    expect(pageAfter.height, closeTo(pageRect.height, 1));

    // فتحه يعيده.
    keywordsShownNotifier.value = true;
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('keywords-strip')), findsOneWidget);
  });

  testWidgets('reading settings explains qaloon keywords strip',
      (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المصحف والقراءة'));
    await tester.pumpAndSettle();
    expect(find.text('الكلمات المفتاحية'), findsOneWidget);
    expect(find.textContaining('شريط قالون الأصلي'), findsOneWidget);
  });

  test('night themes: five calm palettes only', () {
    expect(darkPalettes.length, 5);
    expect(darkPalettes.map((p) => p.label).toList(),
        ['بني دافئ', 'أزرق وذهبي', 'أخضر غامق', 'رمادي هادئ', 'عنابي هادئ']);
    // ترحيل الثيمات القديمة لأقرب ثيم هادئ.
    expect(darkPaletteById('aurora').id, 'sapphire');
    expect(darkPaletteById('amethyst').id, 'burgundy');
    expect(darkPaletteById('petrol').id, 'emerald');
    // تدرج كل ثيم من عائلة لونه: درجات الخلفية والسطح
    // والبطاقة متقاربة الصبغة، والنص واضح التباين.
    for (final palette in darkPalettes) {
      final hues = [palette.bg, palette.surface, palette.card]
          .map((c) => HSLColor.fromColor(c).hue)
          .toList();
      for (final hue in hues) {
        var diff = (hue - hues.first).abs();
        if (diff > 180) diff = 360 - diff;
        expect(diff, lessThan(28), reason: palette.label);
      }
      expect(palette.onSurface.computeLuminance(), greaterThan(0.75),
          reason: palette.label);
      expect(palette.bg.computeLuminance(), lessThan(0.03),
          reason: palette.label);
    }
  });

  test('qaloon size copies: four named, one blur, fill height', () {
    expect(QaloonSizeCopy.values.length, 4);
    expect(QaloonSizeCopy.values.where((c) => c.hasBlur).length, 1);
    const area = Size(430, 743);
    final full = qaloonPageDisplaySizeFor(area, QaloonSizeCopy.full);
    expect(full.width, 430);
    final medium = qaloonPageDisplaySizeFor(area, QaloonSizeCopy.medium);
    expect(medium.width, greaterThan(full.width));
    expect(medium.height, greaterThan(full.height));
    final fill = qaloonPageDisplaySizeFor(area, QaloonSizeCopy.fillHeight);
    expect(fill.height, 743);
    expect(fill.width, greaterThan(430));
    for (final copy in QaloonSizeCopy.values) {
      final size = qaloonPageDisplaySizeFor(area, copy);
      expect(size.width / size.height, closeTo(qaloonPageDisplayAspect, 1e-9),
          reason: copy.label);
    }
  });

  testWidgets('splash: logo and verse word by word, then done',
      (tester) async {
    var done = false;
    await tester.pumpWidget(_wrap(RattelSplash(onDone: () => done = true)));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('splash-logo')), findsOneWidget);
    for (final word in splashVerseWords) {
      expect(find.text(word), findsOneWidget);
    }
    expect(done, isFalse);
    await tester.pump(splashDuration + const Duration(milliseconds: 100));
    expect(done, isTrue);
  });

  test('liquid glass filter saturates and blurs', () {
    final m = saturationMatrix(1.45);
    expect(m.length, 20);
    expect(m[0], greaterThan(1));
    expect(saturationMatrix(1)[0], closeTo(1, 0.001));
  });

  test('pill spring settles without overshooting its cell', () {
    // سبب نتوء 2.15.3: easeOutBack يتجاوز الهدف ~10٪
    // فيصطدم بحافة المسار ويُقصّ. النابض الجديد تخميده
    // شبه كامل: لا تجاوز يُذكر، ويستقر بسرعة.
    final sim = SpringSimulation(pillSpring, 0, 1, 0);
    var maxX = 0.0;
    for (var t = 0.0; t <= 1.2; t += 0.004) {
      maxX = maxX > sim.x(t) ? maxX : sim.x(t);
    }
    expect(maxX, lessThan(1.005));
    expect(sim.x(0.7), closeTo(1, 0.01));
    expect(sim.isDone(1.2), isTrue);
  });

  testWidgets('pill indicator never leaves the track while sliding',
      (tester) async {
    var index = 0;
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (context, setState) => Scaffold(
        body: Center(
          child: AnimatedPillSwitch(
            index: index,
            onChanged: (i) => setState(() => index = i),
            options: const [
              PillOption(icon: Icons.menu_book, label: 'المصاحف'),
              PillOption(icon: Icons.library_books, label: 'المتون'),
            ],
          ),
        ),
      ),
    )));
    await tester.pumpAndSettle();
    final track = tester.getRect(find.byType(AnimatedPillSwitch));
    await tester.tap(find.text('المتون'));
    // عيّن كل إطار أثناء الانزلاق: الحبة داخل المسار
    // دائمًا بهامش، فلا قصّ ولا تسطيح ولا نتوء.
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final pill =
          tester.getRect(find.byKey(const ValueKey<String>('pill-indicator')));
      expect(pill.left, greaterThan(track.left + 4),
          reason: 'frame $frame left');
      expect(pill.right, lessThan(track.right - 4),
          reason: 'frame $frame right');
      expect(pill.top, greaterThan(track.top));
      expect(pill.bottom, lessThan(track.bottom));
    }
    await tester.pumpAndSettle();
    expect(index, 1);
  });

  testWidgets('night home: real glass app bar, cards and pill track',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'dark_mode': true,
      'dark_palette': 'sapphire',
    });
    darkModeNotifier.value = true;
    darkPaletteNotifier.value = darkPaletteById('sapphire');
    addTearDown(() {
      darkModeNotifier.value = false;
      darkPaletteNotifier.value = darkPalettes.first;
    });
    await tester.pumpWidget(const MushafApp());
    await tester.pumpAndSettle();
    // أداء 2.15.5: تمويه الخلفية الحقيقي على الشريط
    // العلوي ومسار الحبة فقط؛ البطاقات المنزلقة وحبة
    // المفتاح زجاج رخيص بلا تمويه (كان تمويه كل بطاقة
    // كل إطار سبب التقطيع على 120Hz).
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(find.byType(GlassAppBar), findsOneWidget);
    expect(find.byType(GlassCard), findsWidgets);
    expect(
      find.descendant(
          of: find.byType(GlassCard).first,
          matching: find.byType(BackdropFilter)),
      findsNothing,
    );
    expect(find.byType(AuroraBackground), findsWidgets);
    // الشريط العلوي ملتصق بأعلى الشاشة وجوانبها: حافته
    // المضيئة على جانبه الداخلي (الأسفل) وحده فلا خطوط
    // بيضاء مربعة عند أطراف الشاشة.
    final appBarGlass = tester.widget<LiquidGlass>(find.descendant(
        of: find.byType(GlassAppBar), matching: find.byType(LiquidGlass)));
    expect(appBarGlass.rim, GlassRim.bottomOnly);
  });

  testWidgets('liquid glass renders backdrop filter with specular edge',
      (tester) async {
    await tester.pumpWidget(_wrap(const LiquidGlass(
      tint: Color(0xFF073227),
      accent: Color(0xFFD9A441),
      radius: 24,
      child: SizedBox(width: 200, height: 80, child: Text('زجاج')),
    )));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('زجاج'), findsOneWidget);
  });

  testWidgets('cheap glass has no backdrop filter (scrolling cards)',
      (tester) async {
    await tester.pumpWidget(_wrap(const LiquidGlass(
      tint: Color(0xFF073227),
      accent: Color(0xFFD9A441),
      radius: 24,
      opacity: 0.62,
      backdrop: false,
      child: SizedBox(width: 200, height: 80, child: Text('زجاج')),
    )));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('زجاج'), findsOneWidget);
  });

  test('ProMotion enabled in Info.plist for 120Hz', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('CADisableMinimumFrameDurationOnPhone'));
    expect(
      RegExp(r'CADisableMinimumFrameDurationOnPhone</key>\s*<true/>')
          .hasMatch(plist),
      isTrue,
    );
  });

  testWidgets('continue FAB: label only, calm deep emerald', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'trial_last_page': 5,
    });
    await tester.pumpWidget(_wrap(const HomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text('أكمل القراءة'), findsOneWidget);
    expect(find.textContaining('أكمل القراءة —'), findsNothing);
    final fab =
        tester.widget<FloatingActionButton>(find.byType(FloatingActionButton));
    expect(fab.backgroundColor, const Color(0xFF0B5C43));
    expect(fab.foregroundColor, Colors.white);
  });

  test('ornaments removed: stars fixed, old styles migrate', () {
    expect(OrnamentStyle.values, [OrnamentStyle.stars, OrnamentStyle.none]);
    expect(OrnamentStyle.fromId('khatam'), OrnamentStyle.stars);
    expect(OrnamentStyle.fromId('arabesque'), OrnamentStyle.stars);
    expect(OrnamentStyle.fromId('none'), OrnamentStyle.none);
    expect(OrnamentStyle.fromId(null), OrnamentStyle.stars);
  });

  testWidgets('ornament overlay none paints nothing', (tester) async {
    await tester.pumpWidget(_wrap(const OrnamentOverlay(
      color: Color(0xFFF0C75E),
      opacity: 0.9,
      style: OrnamentStyle.none,
    )));
    expect(
      find.descendant(
          of: find.byType(OrnamentOverlay), matching: find.byType(CustomPaint)),
      findsNothing,
    );
  });
}
