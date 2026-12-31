import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تخصيص الثيم يُحفظ لكل ثيم على حدة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const custom = ThemeCustom(
      bg: Color(0xFF0A1030),
      accent: Color(0xFF9EC5FF),
      ornaments: false,
      ornamentOpacity: 0.6,
      glow: 0.5,
      warmth: 0.4,
      lightness: -0.3,
    );
    await UiPrefsStore.setThemeCustom('emerald', custom);
    expect(themeCustomFor('emerald').bg, const Color(0xFF0A1030));
    expect(themeCustomFor('emerald').accent, const Color(0xFF9EC5FF));
    expect(themeCustomFor('emerald').ornaments, isFalse);
    expect(themeCustomFor('charcoal').bg, isNull);

    themeCustomNotifier.value = <String, ThemeCustom>{};
    await UiPrefsStore.load();
    expect(themeCustomFor('emerald').glow, 0.5);
    expect(themeCustomFor('emerald').warmth, 0.4);
    expect(themeCustomFor('emerald').lightness, -0.3);
    expect(themeCustomFor('charcoal').glow, 0.0);
  });

  test('الثيم الفعلي يطبق الخلفية ولون الأزرار والعناوين', () {
    final palette = darkPalettes.first;
    final effective = effectiveDarkPalette(
      palette,
      const ThemeCustom(
        bg: Color(0xFF0A1030),
        accent: Color(0xFF9EC5FF),
      ),
    );
    expect(effective.bg, const Color(0xFF0A1030));
    expect(effective.accent, const Color(0xFF9EC5FF));
    expect(effective.card, isNot(effective.bg));
  });

  test('المظهر الجديد يُحفظ ويُطفأ', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UiPrefsStore.setNewLook(true);
    expect(newLookNotifier.value, isTrue);
    newLookNotifier.value = false;
    await UiPrefsStore.load();
    expect(newLookNotifier.value, isTrue);
    await UiPrefsStore.setNewLook(false);
    expect(newLookNotifier.value, isFalse);
  });

  test('حجم الخط وبلر الخلفية يُحفظان ويُقصّان على حدودهما', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await UiPrefsStore.setFontScale(1.25);
    await UiPrefsStore.setBgBlur(18);
    expect(fontScaleNotifier.value, 1.25);
    expect(bgBlurNotifier.value, 18);
    fontScaleNotifier.value = 1.0;
    bgBlurNotifier.value = 0;
    await UiPrefsStore.load();
    expect(fontScaleNotifier.value, 1.25);
    expect(bgBlurNotifier.value, 18);
    await UiPrefsStore.setFontScale(9);
    expect(fontScaleNotifier.value, UiPrefsStore.fontScaleMax);
    await UiPrefsStore.setBgBlur(-5);
    expect(bgBlurNotifier.value, 0);
  });
}
