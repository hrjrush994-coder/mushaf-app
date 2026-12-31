// اختبارات 2.14.1: انتقال بلا تداخل شاشتين، بلر آمن
// افتراضيًا ومصفَّر مرة واحدة، حقل ٪ كامل بلا فقاعة سلايدر،
// وتمركز آيات الصفحة القصيرة (الفاتحة) رأسيًا.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/enlarged_page.dart';
import 'package:mushaf/main.dart';
import 'package:mushaf/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الانتقال: لا تظهر شاشتان معًا في أي لحظة (دخولًا ورجوعًا)', () {
    for (var i = 0; i <= 100; i++) {
      final v = i / 100;
      final incoming = mushafIncomingOpacity(v);
      final outgoing = mushafOutgoingOpacity(v);
      expect(incoming == 0 || outgoing == 0, isTrue,
          reason: 'عند $v: داخلة $incoming وخارجة $outgoing معًا');
    }
    expect(mushafOutgoingOpacity(0), 1);
    expect(mushafIncomingOpacity(0), 0);
    expect(mushafOutgoingOpacity(1), 0);
    expect(mushafIncomingOpacity(1), 1);
  });

  testWidgets('تنقّل فعلي: القديمة تختفي قبل ظهور الجديدة', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(pageTransitionsTheme: mushafPageTransitionsTheme),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const Scaffold(body: Center(child: Text('جديدة'))),
                  ),
                ),
                child: const Text('قديمة'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('قديمة'));
    // منتصف الانتقال: واحدة منهما فقط ظاهرة (أو لا شيء لحظة).
    await tester.pump(const Duration(milliseconds: 150));
    final opacities = tester
        .widgetList<Opacity>(find.byType(Opacity))
        .map((o) => o.opacity)
        .where((o) => o > 0)
        .toList();
    expect(opacities.length, lessThanOrEqualTo(1),
        reason: 'شفافيات ظاهرة معًا: $opacities');
    await tester.pumpAndSettle();
    expect(find.text('جديدة'), findsOneWidget);
    // الرجوع أيضًا بلا تداخل.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pump(const Duration(milliseconds: 150));
    final backOpacities = tester
        .widgetList<Opacity>(find.byType(Opacity))
        .map((o) => o.opacity)
        .where((o) => o > 0)
        .toList();
    expect(backOpacities.length, lessThanOrEqualTo(1),
        reason: 'شفافيات ظاهرة معًا عند الرجوع: $backOpacities');
    await tester.pumpAndSettle();
    expect(find.text('قديمة'), findsOneWidget);
  });

  test('البلر افتراضيه صفر وقيمة 2.14.0 تُصفَّر مرة واحدة', () async {
    expect(UiPrefsStore.bgBlurDefault, 0);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'bg_blur': 14.0,
    });
    await UiPrefsStore.load();
    expect(bgBlurNotifier.value, 0, reason: 'بلر قديم مغسول يُصفَّر');
    // اختيار صريح بعدها يبقى محفوظًا.
    await UiPrefsStore.setBgBlur(20);
    bgBlurNotifier.value = 0;
    await UiPrefsStore.load();
    expect(bgBlurNotifier.value, 20);
    await UiPrefsStore.setBgBlur(0);
  });

  testWidgets('حقل ٪ كامل العرض والسلايدر بلا فقاعة label', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'font_scale': 1.21,
      'bg_blur_reset_2141': true,
    });
    fontScaleNotifier.value = 1.21;
    bgBlurNotifier.value = 0;
    await tester.pumpWidget(
      const MaterialApp(home: SettingsScreen()),
    );
    await tester.pumpAndSettle();
    final sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    expect(sliders, isNotEmpty);
    for (final slider in sliders) {
      expect(slider.label, isNull, reason: 'فقاعة فوق النص');
    }
    // خانة الرقم الأولى (حجم الخط 121) واسعة بما يكفي لـ 121٪.
    final fields = find.byType(TextField);
    expect(fields, findsWidgets);
    final size = tester.getSize(fields.first);
    expect(size.width, greaterThanOrEqualTo(100));
    final firstField = tester.widget<TextField>(fields.first);
    expect(firstField.controller?.text, '121');
    fontScaleNotifier.value = 1.0;
  });

  test('الفاتحة القصيرة تتمركز رأسيًا والصفحة العادية تبدأ من فوق', () {
    const legend = LegendBounds(top: 0.833, bottom: 0.919, creditBottom: 0.949);
    final short = computeEnlargedLayout(
      pageWidth: 2480,
      pageHeight: 3508,
      legend: legend,
      verseTop: 0.15,
      verseBottom: 0.42,
    );
    final canvasH = short.contentHeight.toDouble();
    final topGap = short.versesDst.top;
    final bottomGap = canvasH * WarshPageGeometry.versesBottomShownFrac -
        short.versesDst.bottom;
    expect(topGap, greaterThan(canvasH * 0.2),
        reason: 'لا لصق بالأعلى: فراغ علوي $topGap');
    expect(
        (topGap - canvasH * WarshPageGeometry.versesTopShownFrac - bottomGap)
            .abs(),
        lessThan(canvasH * 0.02),
        reason: 'متمركزة بين بداية الآيات وأقصى أسفلها');

    final normal = computeEnlargedLayout(
      pageWidth: 2480,
      pageHeight: 3508,
      legend: legend,
      verseTop: 0.135,
      verseBottom: 0.820,
    );
    expect(
      normal.versesDst.top,
      closeTo(canvasH * WarshPageGeometry.versesTopShownFrac, 1),
      reason: 'الصفحة العادية من موضعها الموحّد',
    );
    // حجم خط القصيرة = حجم خط العادية (عرض الشريط نفسه).
    expect(short.versesDst.width, closeTo(normal.versesDst.width, 1));
  });
}
