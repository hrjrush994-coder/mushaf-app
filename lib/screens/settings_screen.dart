// إعدادات النسخة التجريبية: بنية المظهر كما في الأساسية
// (الثيمات الستة وتخصيصها والأيقونات)، لكن الشاشة نفسها
// مقسمة أقسامًا كل قسم في صفحته (انظر SettingsScreen أسفل).
// خيار "عند فتح التطبيق"، والمظهر والصفحة
// (الوضع الليلي، الكلمات المفتاحية — الصفحة بيضاء دائمًا)،
// وأيقونة التطبيق على الشاشة الرئيسية، ولمحة عن التطبيق،
// ومصادر المصاحف والمتون وشروح المتون.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/trial_store.dart';
import '../ui/liquid_glass.dart';
import '../ui/premium.dart';

/// تفضيلات المظهر والصفحة، محفوظة في SharedPreferences بالمفاتيح:
/// `dark_mode` (الافتراضي مغلق)، `keywords_shown` (الافتراضي
/// مفتوح). صفحة المصحف بيضاء دائمًا (لا خيار لون منذ v2.8).
///
/// الوضع الليلي يلوّن واجهة التطبيق فقط (رمادي غامق) ولا يمسّ
/// صفحات المصاحف ولا المتون؛ الكلمات المفتاحية تخصّ صفحة
/// المصحف المعروضة في القارئ وحده.
class UiPrefsStore {
  static const String darkModeKey = 'dark_mode';
  static const String darkPaletteKey = 'dark_palette';
  static const String keywordsShownKey = 'keywords_shown';
  static const String riwayaSubtitleKey = 'riwaya_subtitle_shown';
  static const String newLookKey = 'new_look';
  static const String fontScaleKey = 'font_scale';
  static const String bgBlurKey = 'bg_blur';

  /// شكل زخارف الخلفية المختار (انظر [OrnamentStyle]):
  /// اختيار عام واحد يبقى كما اختاره يوسف في الثيمات
  /// كلها والوضعين، بينما تخصيص كل ثيم يتحكم في إظهار
  /// الزخارف وشفافيتها وحدهما.
  static const String ornamentStyleKey = 'ornament_style';

  /// علامة تصفير بلر 2.14.0 مرة واحدة عند الترقية: البلر
  /// كان افتراضيًا 10 وغسل الشاشات والهيدر، فتُصفَّر القيمة
  /// المحفوظة القديمة مرة واحدة (2.14.1) ويبدأ آمنًا من صفر؛
  /// أي اختيار جديد بعدها يُحفظ ويبقى كما هو.
  static const String bgBlurResetKey = 'bg_blur_reset_2141';

  /// حدود حجم خط الواجهة (نسبة من الحجم الأصلي).
  static const double fontScaleMin = 0.8;
  static const double fontScaleMax = 1.6;

  /// حدود بلر الخلفية (النجوم خلف النص/البطاقات).
  static const double bgBlurMin = 0;
  static const double bgBlurMax = 60;
  static const double bgBlurDefault = 0;

  /// مفتاح لون الصفحة الأصفر في الإصدارات السابقة؛ يُحذف عند
  /// التحميل حتى تعود الصفحة بيضاء عند من كان مفعّله.
  static const String _legacyPageBgYellowKey = 'page_bg_yellow';

  /// خلفية صفحة المصحف: بيضاء دائمًا.
  static const Color pageWhite = Colors.white;

  static Future<bool> _get(String key, bool fallback) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? fallback;
  }

  static Future<void> _set(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  static Future<bool> darkMode() => _get(darkModeKey, false);

  static Future<DarkPalette> darkPalette() async {
    final prefs = await SharedPreferences.getInstance();
    return darkPaletteById(prefs.getString(darkPaletteKey));
  }

  /// اختيار ثيم ليلي يفعّل الوضع الليلي معه فورًا.
  static Future<void> setDarkPalette(DarkPalette palette) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(darkPaletteKey, palette.id);
    await prefs.setBool(darkModeKey, true);
    darkPaletteNotifier.value = palette;
    darkModeNotifier.value = true;
  }

  static String themeCustomKey(String paletteId) => 'theme_custom_$paletteId';

  static Future<void> setThemeCustom(
      String paletteId, ThemeCustom custom) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        themeCustomKey(paletteId), jsonEncode(custom.toJson()));
    themeCustomNotifier.value = <String, ThemeCustom>{
      ...themeCustomNotifier.value,
      paletteId: custom,
    };
  }

  static Future<bool> keywordsShown() => _get(keywordsShownKey, true);
  static Future<bool> riwayaSubtitleShown() => _get(riwayaSubtitleKey, true);

  static Future<void> setDarkMode(bool value) async {
    // الحفظ أولًا ثم الإشعار: القارئ يعيد التصيير عند الإشعار
    // ويقرأ القيمة المحفوظة، فلا يسبق الإشعارُ الحفظَ.
    await _set(darkModeKey, value);
    darkModeNotifier.value = value;
  }

  static Future<void> setKeywordsShown(bool value) async {
    await _set(keywordsShownKey, value);
    keywordsShownNotifier.value = value;
  }

  static Future<bool> newLook() => _get(newLookKey, false);

  static Future<void> setNewLook(bool value) async {
    await _set(newLookKey, value);
    newLookNotifier.value = value;
  }

  static Future<double> fontScale() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(fontScaleKey) ?? 1.0)
        .clamp(fontScaleMin, fontScaleMax);
  }

  static Future<void> setFontScale(double value) async {
    final v = value.clamp(fontScaleMin, fontScaleMax);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(fontScaleKey, v);
    fontScaleNotifier.value = v;
  }

  static Future<double> bgBlur() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(bgBlurKey) ?? bgBlurDefault)
        .clamp(bgBlurMin, bgBlurMax);
  }

  static Future<void> setBgBlur(double value) async {
    final v = value.clamp(bgBlurMin, bgBlurMax);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(bgBlurKey, v);
    // اختيار صريح بعد التصفير: لا يُمسّ في التحميلات التالية.
    await prefs.setBool(bgBlurResetKey, true);
    bgBlurNotifier.value = v;
  }

  static Future<void> setRiwayaSubtitleShown(bool value) async {
    await _set(riwayaSubtitleKey, value);
    riwayaSubtitleNotifier.value = value;
  }

  static Future<OrnamentStyle> ornamentStyle() async {
    final prefs = await SharedPreferences.getInstance();
    return OrnamentStyle.fromId(prefs.getString(ornamentStyleKey));
  }

  static Future<void> setOrnamentStyle(OrnamentStyle style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ornamentStyleKey, style.id);
    ornamentStyleNotifier.value = style;
  }

  /// يحمّل القيم المحفوظة في المُشعِرات الحية (عند إقلاع
  /// التطبيق وفتح الإعدادات والقارئ) حتى تنعكس فورًا بلا إعادة
  /// تشغيل. يفشل بصمت إن غابت المنصة (اختبارات بلا mock).
  static Future<void> load() async {
    try {
      darkModeNotifier.value = await darkMode();
      darkPaletteNotifier.value = await darkPalette();
      final prefs0 = await SharedPreferences.getInstance();
      final customs = <String, ThemeCustom>{};
      for (final palette in darkPalettes) {
        final raw = prefs0.getString(themeCustomKey(palette.id));
        if (raw != null) {
          try {
            customs[palette.id] =
                ThemeCustom.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          } catch (_) {}
        }
      }
      themeCustomNotifier.value = customs;
      keywordsShownNotifier.value = await keywordsShown();
      riwayaSubtitleNotifier.value = await riwayaSubtitleShown();
      ornamentStyleNotifier.value = await ornamentStyle();
      newLookNotifier.value = await newLook();
      fontScaleNotifier.value = await fontScale();
      // تصفير بلر 2.14.0 مرة واحدة (انظر bgBlurResetKey).
      final prefsBlur = await SharedPreferences.getInstance();
      if (!(prefsBlur.getBool(bgBlurResetKey) ?? false)) {
        await prefsBlur.remove(bgBlurKey);
        await prefsBlur.setBool(bgBlurResetKey, true);
      }
      bgBlurNotifier.value = await bgBlur();
      // ترحيل صامت: حذف اختيار الأصفر القديم (الصفحة بيضاء الآن).
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyPageBgYellowKey);
    } catch (_) {
      // تبقى القيم الافتراضية.
    }
  }
}

/// الحالة الحية لتفضيلات المظهر: يسمعها التطبيق (الثيم) والقارئ
/// (الكلمات المفتاحية) فتتحدث الواجهة لحظيًا عند تبديل أي خيار
/// من الإعدادات.
final ValueNotifier<bool> darkModeNotifier = ValueNotifier<bool>(false);

/// المظهر الجديد (زجاجي متدرج) — اختياري، يُطفأ من الإعدادات.
final ValueNotifier<bool> newLookNotifier = ValueNotifier<bool>(false);

/// حجم خط الواجهة (1 = الأصلي)، يُضبط بمؤشر وبالرقم من
/// الإعدادات ويُحفظ. لا يمسّ صفحة المصحف نفسها.
final ValueNotifier<double> fontScaleNotifier = ValueNotifier<double>(1.0);

/// بلر خلفية النجوم خلف النص/البطاقات (0 = بلا بلر).
final ValueNotifier<double> bgBlurNotifier =
    ValueNotifier<double>(UiPrefsStore.bgBlurDefault);
final ValueNotifier<DarkPalette> darkPaletteNotifier =
    ValueNotifier<DarkPalette>(darkPalettes.first);

/// ثيم ليلي واحد: الستة التي اختارها يوسف 2026-12-27،
/// وثلاثة جديدة 2027-01-02 (ياقوتي، جمشتي، شفق). أُعيد
/// ضبطها في 2.15.4 ألوانَ جواهر عميقة: خلفية شبه سوداء
/// ملوّنة بلون الثيم، وتمييز مضيء مشبع ولون ثانٍ حيّ،
/// حتى ينكسر توهّجها في الزجاج بوضوح. لكل ثيم تخصيصه
/// المحفوظ وحده (المعرّفات ثابتة فلا يضيع تخصيص).
/// يلوّن واجهة التطبيق والقوائم فقط؛ صفحات المصاحف والمتون
/// بيضاء كما هي لا يمسّها أي ثيم.
class DarkPalette {
  const DarkPalette({
    required this.id,
    required this.label,
    required this.bg,
    required this.surface,
    required this.card,
    required this.outline,
    required this.accent,
    required this.secondary,
    required this.onSurface,
    required this.muted,
  });

  final String id;
  final String label;
  final Color bg;
  final Color surface;
  final Color card;
  final Color outline;
  final Color accent;
  final Color secondary;
  final Color onSurface;
  final Color muted;
}

const List<DarkPalette> darkPalettes = <DarkPalette>[
  DarkPalette(
    id: 'emerald',
    label: 'زمردي وذهبي',
    bg: Color(0xFF02120D),
    surface: Color(0xFF06231A),
    card: Color(0xFF0A3527),
    outline: Color(0xFF1E6B4F),
    accent: Color(0xFFF0C75E),
    secondary: Color(0xFF3FE0B0),
    onSurface: Color(0xFFF7F1DE),
    muted: Color(0xFFA9D6C2),
  ),
  DarkPalette(
    id: 'charcoal',
    label: 'فحمي وذهبي',
    bg: Color(0xFF08080A),
    surface: Color(0xFF121216),
    card: Color(0xFF1B1B21),
    outline: Color(0xFF3D3D48),
    accent: Color(0xFFF0C75E),
    secondary: Color(0xFFD8DEE9),
    onSurface: Color(0xFFF7F3E8),
    muted: Color(0xFFB9BDC9),
  ),
  DarkPalette(
    id: 'burgundy',
    label: 'عنابي وذهبي',
    bg: Color(0xFF16040B),
    surface: Color(0xFF270713),
    card: Color(0xFF380B1C),
    outline: Color(0xFF7A2742),
    accent: Color(0xFFF2C66D),
    secondary: Color(0xFFFF8FAB),
    onSurface: Color(0xFFF9ECEC),
    muted: Color(0xFFD8A9B6),
  ),
  DarkPalette(
    id: 'petrol',
    label: 'بترولي وكريمي',
    bg: Color(0xFF02161B),
    surface: Color(0xFF04262E),
    card: Color(0xFF073642),
    outline: Color(0xFF176173),
    accent: Color(0xFFF6E7C8),
    secondary: Color(0xFF39D5C0),
    onSurface: Color(0xFFF4EFE0),
    muted: Color(0xFFA9D2CB),
  ),
  DarkPalette(
    id: 'bronze',
    label: 'بني برونزي وذهبي',
    bg: Color(0xFF140B04),
    surface: Color(0xFF211307),
    card: Color(0xFF2F1C0B),
    outline: Color(0xFF6B4423),
    accent: Color(0xFFF2C66D),
    secondary: Color(0xFFFFAB6B),
    onSurface: Color(0xFFF7ECDC),
    muted: Color(0xFFD2B99C),
  ),
  DarkPalette(
    id: 'mint',
    label: 'أخضر أسود ونعناعي',
    bg: Color(0xFF010B07),
    surface: Color(0xFF03170F),
    card: Color(0xFF06241A),
    outline: Color(0xFF1B5E43),
    accent: Color(0xFF7CF2B6),
    secondary: Color(0xFFF0C75E),
    onSurface: Color(0xFFEAF7EF),
    muted: Color(0xFF9CC9B2),
  ),
  DarkPalette(
    id: 'sapphire',
    label: 'ياقوتي وفضي',
    bg: Color(0xFF020617),
    surface: Color(0xFF061233),
    card: Color(0xFF0A1E4D),
    outline: Color(0xFF2B4C9B),
    accent: Color(0xFF8EC5FF),
    secondary: Color(0xFFC084FC),
    onSurface: Color(0xFFEDF3FF),
    muted: Color(0xFFA9BEE3),
  ),
  DarkPalette(
    id: 'amethyst',
    label: 'جمشتي ووردي',
    bg: Color(0xFF0E041D),
    surface: Color(0xFF1A0833),
    card: Color(0xFF270D4A),
    outline: Color(0xFF5B2A86),
    accent: Color(0xFFE9A8FF),
    secondary: Color(0xFFFF8FBE),
    onSurface: Color(0xFFF6EDFF),
    muted: Color(0xFFC9AEE0),
  ),
  DarkPalette(
    id: 'aurora',
    label: 'شفق قطبي',
    bg: Color(0xFF010D14),
    surface: Color(0xFF03202B),
    card: Color(0xFF05303F),
    outline: Color(0xFF14707F),
    accent: Color(0xFF4FF2C4),
    secondary: Color(0xFF6FB7FF),
    onSurface: Color(0xFFEAFBF5),
    muted: Color(0xFF9CCFC4),
  ),
];

DarkPalette darkPaletteById(String? id) => darkPalettes.firstWhere(
      (palette) => palette.id == id,
      orElse: () => darkPalettes.first,
    );

/// تخصيص ثيم ليلي واحد، محفوظ لكل ثيم على حدة: لون خلفية
/// ولون أزرار/عناوين اختياريان، زخارف ونجوم خفيفة مع
/// شفافيتها، توهج، دفء اللون، وغمق/فتح الألوان.
class ThemeCustom {
  const ThemeCustom({
    this.bg,
    this.accent,
    this.ornaments = true,
    this.ornamentOpacity = 0.35,
    this.glow = 0.0,
    this.warmth = 0.0,
    this.lightness = 0.0,
  });

  final Color? bg;
  final Color? accent;
  final bool ornaments;
  final double ornamentOpacity;
  final double glow;
  final double warmth;
  final double lightness;

  ThemeCustom copyWith({
    Color? bg,
    bool clearBg = false,
    Color? accent,
    bool clearAccent = false,
    bool? ornaments,
    double? ornamentOpacity,
    double? glow,
    double? warmth,
    double? lightness,
  }) =>
      ThemeCustom(
        bg: clearBg ? null : (bg ?? this.bg),
        accent: clearAccent ? null : (accent ?? this.accent),
        ornaments: ornaments ?? this.ornaments,
        ornamentOpacity: ornamentOpacity ?? this.ornamentOpacity,
        glow: glow ?? this.glow,
        warmth: warmth ?? this.warmth,
        lightness: lightness ?? this.lightness,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'bg': bg?.toARGB32(),
        'accent': accent?.toARGB32(),
        'ornaments': ornaments,
        'ornamentOpacity': ornamentOpacity,
        'glow': glow,
        'warmth': warmth,
        'lightness': lightness,
      };

  factory ThemeCustom.fromJson(Map<String, dynamic> json) => ThemeCustom(
        bg: json['bg'] is int ? Color(json['bg'] as int) : null,
        accent: json['accent'] is int ? Color(json['accent'] as int) : null,
        ornaments: json['ornaments'] as bool? ?? true,
        ornamentOpacity: (json['ornamentOpacity'] as num?)?.toDouble() ?? 0.35,
        glow: (json['glow'] as num?)?.toDouble() ?? 0.0,
        warmth: (json['warmth'] as num?)?.toDouble() ?? 0.0,
        lightness: (json['lightness'] as num?)?.toDouble() ?? 0.0,
      );
}

final ValueNotifier<Map<String, ThemeCustom>> themeCustomNotifier =
    ValueNotifier<Map<String, ThemeCustom>>(<String, ThemeCustom>{});

ThemeCustom themeCustomFor(String paletteId) =>
    themeCustomNotifier.value[paletteId] ?? const ThemeCustom();

Color _shiftLightness(Color color, double delta) {
  final hsl = HSLColor.fromColor(color);
  return hsl.withLightness((hsl.lightness + delta).clamp(0.02, 0.92)).toColor();
}

Color _applyWarmth(Color color, double warmth) {
  if (warmth == 0) return color;
  final target = warmth > 0 ? const Color(0xFFFF8A3D) : const Color(0xFF3D7BFF);
  return Color.lerp(color, target, warmth.abs() * 0.16) ?? color;
}

/// الثيم الفعلي بعد تطبيق تخصيصه المحفوظ.
DarkPalette effectiveDarkPalette(DarkPalette palette, ThemeCustom custom) {
  var bg = custom.bg ?? palette.bg;
  var surface = palette.surface;
  var card = palette.card;
  var outline = palette.outline;
  if (custom.bg != null) {
    surface = _shiftLightness(bg, 0.045);
    card = _shiftLightness(bg, 0.085);
    outline = _shiftLightness(bg, 0.17);
  }
  final delta = custom.lightness * 0.16;
  bg = _applyWarmth(_shiftLightness(bg, delta), custom.warmth);
  surface = _applyWarmth(_shiftLightness(surface, delta), custom.warmth);
  card = _applyWarmth(_shiftLightness(card, delta), custom.warmth);
  outline = _shiftLightness(outline, delta);
  return DarkPalette(
    id: palette.id,
    label: palette.label,
    bg: bg,
    surface: surface,
    card: card,
    outline: outline,
    accent: custom.accent ?? palette.accent,
    secondary: palette.secondary,
    onSurface: palette.onSurface,
    muted: palette.muted,
  );
}

/// شكل زخارف الخلفية الذي يختاره يوسف من الإعدادات
/// (2.15.5): نجوم هادئة (الأصل)، خاتم ثماني، أرابيسك،
/// أقواس، سبكة، أو بلا زخارف. كلها هادئة فاخرة وتُرسم
/// في الخلفية وحدها خلف المحتوى — لا تصل لصفحة المصحف
/// أبدًا، وفي القارئ في فراغي أعلى الصفحة وأسفلها فقط.
/// الاختيار عام محفوظ ([UiPrefsStore.ornamentStyleKey])
/// يبقى في الثيمات كلها؛ إظهارها وشفافيتها من تخصيص
/// كل ثيم ([ThemeCustom.ornaments]) كما كان.
enum OrnamentStyle {
  stars('stars', 'نجوم هادئة'),
  khatam('khatam', 'خاتم ثماني'),
  arabesque('arabesque', 'أرابيسك'),
  arches('arches', 'أقواس'),
  sebka('sebka', 'سبكة'),
  none('none', 'بدون زخارف');

  const OrnamentStyle(this.id, this.label);

  final String id;
  final String label;

  static OrnamentStyle fromId(String? id) => OrnamentStyle.values
      .firstWhere((style) => style.id == id, orElse: () => OrnamentStyle.stars);
}

/// الشكل المختار حيًّا: يسمعه التطبيق والقارئ ولوحة
/// الاختيار فتنعكس الزخرفة فور اختيارها بلا إعادة تشغيل.
final ValueNotifier<OrnamentStyle> ornamentStyleNotifier =
    ValueNotifier<OrnamentStyle>(OrnamentStyle.stars);

/// زخارف خفيفة في خلفية الواجهة فقط (خلف المحتوى، فلا
/// تظهر أبدًا فوق صفحة المصحف البيضاء)، لا تعيق اللمس.
/// حدّ إعادة رسم يحفظ صورتها فلا تُعاد رسمًا مع التمرير.
class OrnamentOverlay extends StatelessWidget {
  const OrnamentOverlay({
    super.key,
    required this.color,
    required this.opacity,
    this.style = OrnamentStyle.stars,
    this.scale = 1,
  });

  final Color color;
  final double opacity;
  final OrnamentStyle style;

  /// مقياس النقشة: أصغر في بلاطات المعاينة حتى يظهر
  /// شكلها كاملًا في مساحة صغيرة.
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (style == OrnamentStyle.none || opacity <= 0) {
      return const SizedBox.expand();
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _OrnamentPainter(
              color: color, opacity: opacity, style: style, scale: scale),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter({
    required this.color,
    required this.opacity,
    required this.style,
    required this.scale,
  });

  final Color color;
  final double opacity;
  final OrnamentStyle style;
  final double scale;

  /// خط النقوش الهندسية: خافت هادئ مهما علت الشفافية.
  Paint get _stroke => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..color = color.withValues(alpha: (opacity * 0.30).clamp(0.0, 1.0));

  Paint get _fill => Paint()
    ..color = color.withValues(alpha: (opacity * 0.16).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0 || size.isEmpty) return;
    // قصّ صارم على حدود المساحة: النقوش الهندسية تتجاوز
    // حواف بلاطتها، وفي القارئ مساحتها فراغ أعلى الصفحة
    // وأسفلها فقط فلا تصل الزخرفة للصفحة أبدًا.
    canvas.clipRect(Offset.zero & size);
    if (scale != 1) {
      canvas.scale(scale);
      size = Size(size.width / scale, size.height / scale);
    }
    switch (style) {
      case OrnamentStyle.stars:
        _paintStars(canvas, size);
      case OrnamentStyle.khatam:
        _paintKhatam(canvas, size);
      case OrnamentStyle.arabesque:
        _paintArabesque(canvas, size);
      case OrnamentStyle.arches:
        _paintArches(canvas, size);
      case OrnamentStyle.sebka:
        _paintSebka(canvas, size);
      case OrnamentStyle.none:
        break;
    }
  }

  /// النجوم الأصلية: بريق رباعي ونقاط متناثرة ببذرة ثابتة.
  void _paintStars(Canvas canvas, Size size) {
    var seed = 1234567;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    for (var i = 0; i < 120; i++) {
      final x = next() * size.width;
      final y = next() * size.height;
      final r = 1.0 + next() * 2.6;
      final alpha = (opacity * (0.14 + next() * 0.5)).clamp(0.0, 1.0);
      final paint = Paint()..color = color.withValues(alpha: alpha);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset(x, y), r * 0.32, paint);
      } else {
        final path = Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x, y, x + r, y)
          ..quadraticBezierTo(x, y, x, y + r)
          ..quadraticBezierTo(x, y, x - r, y)
          ..quadraticBezierTo(x, y, x, y - r)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  /// نجمة ثمانية (خاتم): مربعان متقاطعان بزاوية 45°.
  Path _eightPointStar(Offset center, double radius) {
    final path = Path();
    for (var k = 0; k < 2; k++) {
      final turn = k * math.pi / 4;
      for (var i = 0; i < 4; i++) {
        final angle = turn + i * math.pi / 2 + math.pi / 4;
        final point =
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
    }
    return path;
  }

  /// خاتم ثماني مكرر بصفوف متعاكسة ونقطة في قلبه.
  void _paintKhatam(Canvas canvas, Size size) {
    const spacing = 96.0;
    var row = 0;
    for (var y = spacing / 2; y < size.height + spacing; y += spacing) {
      final offset = row.isOdd ? spacing / 2 : 0.0;
      for (var x = -spacing / 2 + offset;
          x < size.width + spacing;
          x += spacing) {
        final center = Offset(x, y);
        canvas.drawPath(_eightPointStar(center, 27), _stroke);
        canvas.drawCircle(center, 2.4, _fill);
      }
      row++;
    }
  }

  /// أرابيسك: وردة رباعية البتلات (أربع دوائر متقاطعة)
  /// مكررة ونقطة في قلبها.
  void _paintArabesque(Canvas canvas, Size size) {
    const spacing = 104.0;
    var row = 0;
    for (var y = spacing / 2; y < size.height + spacing; y += spacing) {
      final offset = row.isOdd ? spacing / 2 : 0.0;
      for (var x = -spacing / 2 + offset;
          x < size.width + spacing;
          x += spacing) {
        final center = Offset(x, y);
        for (final direction in const [
          Offset(0, -17),
          Offset(0, 17),
          Offset(-17, 0),
          Offset(17, 0),
        ]) {
          canvas.drawCircle(center + direction, 17, _stroke);
        }
        canvas.drawCircle(center, 2.6, _fill);
      }
      row++;
    }
  }

  /// أقواس مدببة خفيفة بصفوف متعاكسة، كأقواس المساجد.
  void _paintArches(Canvas canvas, Size size) {
    const w = 68.0, h = 92.0;
    var row = 0;
    for (var y = -h / 2; y < size.height + h; y += h) {
      final offset = row.isOdd ? w / 2 : 0.0;
      for (var x = -w + offset; x < size.width + w; x += w) {
        final left = x + 9, right = x + w - 9;
        final top = y + 8, bottom = y + h - 8;
        final arch = Path()
          ..moveTo(left, bottom)
          ..lineTo(left, top + 30)
          ..quadraticBezierTo(left, top + 8, (left + right) / 2, top)
          ..quadraticBezierTo(right, top + 8, right, top + 30)
          ..lineTo(right, bottom);
        canvas.drawPath(arch, _stroke);
        canvas.drawCircle(Offset((left + right) / 2, top + 34), 2.2, _fill);
      }
      row++;
    }
  }

  /// سبكة: مثمنات متشابكة تصلها معيّنات صغيرة بينها.
  void _paintSebka(Canvas canvas, Size size) {
    const spacing = 92.0;
    Path octagon(Offset center, double radius) {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4 + math.pi / 8;
        final point =
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      return path..close();
    }

    var row = 0;
    for (var y = spacing / 2; y < size.height + spacing; y += spacing) {
      final offset = row.isOdd ? spacing / 2 : 0.0;
      for (var x = -spacing / 2 + offset;
          x < size.width + spacing;
          x += spacing) {
        final center = Offset(x, y);
        canvas.drawPath(octagon(center, 31), _stroke);
        canvas.drawCircle(center, 2.4, _fill);
        // معيّن صغير في الفراغ بين كل مثمنين متجاورين.
        final diamondCenter = center + const Offset(spacing / 2, spacing / 2);
        final diamond = Path()
          ..moveTo(diamondCenter.dx, diamondCenter.dy - 11)
          ..lineTo(diamondCenter.dx + 11, diamondCenter.dy)
          ..lineTo(diamondCenter.dx, diamondCenter.dy + 11)
          ..lineTo(diamondCenter.dx - 11, diamondCenter.dy)
          ..close();
        canvas.drawPath(diamond, _stroke);
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(_OrnamentPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.style != style ||
      oldDelegate.scale != scale;
}

/// لوحة اختيار شكل زخارف الخلفية: معاينة حية لكل شكل
/// على خلفية عميقة واسمه تحته، والمختار بإطار وصح.
/// الاختيار يُحفظ فورًا وينعكس في الخلفية لحظيًا.
/// [onPicked] لما يحتاجه المستدعي فوق الحفظ (إظهار
/// زخارف الثيم عند اختيار شكل في شاشة تخصيصه).
class OrnamentStylePicker extends StatelessWidget {
  const OrnamentStylePicker({super.key, this.onPicked});

  final ValueChanged<OrnamentStyle>? onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return ValueListenableBuilder<OrnamentStyle>(
      valueListenable: ornamentStyleNotifier,
      builder: (context, selected, _) {
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final style in OrnamentStyle.values)
              InkWell(
                onTap: () async {
                  await UiPrefsStore.setOrnamentStyle(style);
                  onPicked?.call(style);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: style == selected
                          ? accent
                          : theme.dividerColor.withValues(alpha: 0.6),
                      width: style == selected ? 2.4 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(15)),
                        child: Container(
                          height: 62,
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [Color(0xFF0A3527), Color(0xFF02120D)],
                            ),
                          ),
                          child: style == OrnamentStyle.none
                              ? Icon(Icons.block_outlined,
                                  color: Colors.white.withValues(alpha: 0.45),
                                  size: 26)
                              : OrnamentOverlay(
                                  color: const Color(0xFFF0C75E),
                                  opacity: 0.95,
                                  style: style,
                                  scale: 0.55,
                                ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 7, horizontal: 4),
                        // FittedBox: الاسم لا يفيض عن البلاطة
                        // مهما كبُر خط الواجهة.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (style == selected) ...[
                                Icon(Icons.check, size: 15, color: accent),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                style.label,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: style == selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

final ValueNotifier<bool> keywordsShownNotifier = ValueNotifier<bool>(true);
final ValueNotifier<bool> riwayaSubtitleNotifier = ValueNotifier<bool>(true);

/// خيار أيقونة لشاشة الآيفون الرئيسية. [nativeName] هو اسم
/// مجموعة الأيقونة البديلة في كتالوج الأصول
/// (`AppIconKaaba.appiconset` مثلًا) كما هو معلَن في Info.plist
/// وإعدادات البناء؛ null = الأيقونة الأصلية الأساسية.
class AppIconOption {
  const AppIconOption({
    required this.nativeName,
    required this.label,
    required this.asset,
  });

  final String? nativeName;
  final String label;
  final String asset;
}

/// الأيقونات المعروضة في الإعدادات: الفانوس الأساسية +
/// أربع بدائل (الكعبة، السبحة، الصفحات، القبة) — اختارها
/// يوسف 2026-12-27 وحُذفت كل الأيقونات القديمة.
const List<AppIconOption> appIconOptions = <AppIconOption>[
  AppIconOption(
      nativeName: null, label: 'الفانوس', asset: 'assets/icon/icon.png'),
  AppIconOption(
      nativeName: 'AppIconKaaba',
      label: 'الكعبة',
      asset: 'assets/icon/icon-kaaba.png'),
  AppIconOption(
      nativeName: 'AppIconTasbih',
      label: 'السبحة',
      asset: 'assets/icon/icon-tasbih.png'),
  AppIconOption(
      nativeName: 'AppIconPages',
      label: 'الصفحات',
      asset: 'assets/icon/icon-pages.png'),
  AppIconOption(
      nativeName: 'AppIconDome',
      label: 'القبة',
      asset: 'assets/icon/icon-dome.png'),
];

/// خطأ تغيير أيقونة التطبيق، برسالة عربية جاهزة للعرض.
class AppIconException implements Exception {
  const AppIconException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// تغيير أيقونة الشاشة الرئيسية عبر قناة iOS الأصلية
/// (`UIApplication.setAlternateIconName` في AppDelegate)، مع
/// حفظ الاختيار في SharedPreferences بالمفتاح `app_icon_name`
/// (غياب المفتاح = الأيقونة الأصلية). النظام نفسه يحتفظ
/// بالاختيار أيضًا؛ الحفظ هنا لعرض الاختيار فورًا في
/// الإعدادات ولو تعذّرت قراءته من النظام.
class AppIconStore {
  static const String prefsKey = 'app_icon_name';
  static const MethodChannel channel = MethodChannel('mushaf/app_icon');

  static bool isKnownName(String? name) =>
      appIconOptions.any((option) => option.nativeName == name);

  /// الاختيار المحفوظ محليًا (null = الأصلية أو لا اختيار).
  static Future<String?> savedName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(prefsKey);
    return isKnownName(name) ? name : null;
  }

  /// الأيقونة الحالية من النظام نفسه إن أمكنت قراءتها، وإلا
  /// الاختيار المحفوظ (منصة غير iOS/اختبارات بلا قناة أصلية).
  static Future<String?> currentName() async {
    try {
      final name = await channel.invokeMethod<String>('getAlternateIconName');
      return isKnownName(name) ? name : null;
    } on MissingPluginException {
      return savedName();
    } on PlatformException {
      return savedName();
    }
  }

  /// يبدّل الأيقونة فعليًا ثم يحفظ الاختيار بعد نجاح التبديل
  /// فقط، حتى لا يعرض الإعدادات اختيارًا لم يطبّقه النظام.
  /// يرمي [AppIconException] برسالة عربية عند أي فشل.
  static Future<void> setIcon(String? nativeName) async {
    if (!isKnownName(nativeName)) {
      throw const AppIconException('الأيقونة المطلوبة غير موجودة.');
    }
    try {
      await channel.invokeMethod<void>(
        'setAlternateIconName',
        <String, Object?>{'name': nativeName},
      );
    } on MissingPluginException {
      throw const AppIconException(
        'تغيير أيقونة التطبيق متاح على الآيفون فقط.',
      );
    } on PlatformException catch (e) {
      throw AppIconException(
        e.code == 'unsupported'
            ? 'هذا الجهاز لا يدعم تغيير أيقونة التطبيق.'
            : 'تعذّر تغيير أيقونة التطبيق، حاول مرة أخرى.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    if (nativeName == null) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, nativeName);
    }
  }
}

/// مفتاح إعدادات بنقطة (thumb) ظاهرة بوضوح في الحالتين:
/// مفتوحًا نقطة فاتحة/غامقة متباينة مع مسار أخضر، ومغلقًا
/// نقطة بيضاء على مسار رمادي متوسط بحدّ أوضح — لا نقطة بلون
/// المسار نفسه كما كان (`activeThumbColor` أخضر على مسار
/// أخضر فتختفي النقطة). علامة ✓/✕ داخل النقطة تزيد وضوحها.
class VisibleSwitchListTile extends StatelessWidget {
  const VisibleSwitchListTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Widget title;
  final Widget subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final activeTrack = scheme.primary;
    // نهاري: أبيض على الأخضر الغامق. ليلي: غامق على الأخضر
    // المزرقّ الفاتح — تباين واضح في الحالتين.
    final activeThumb = dark ? const Color(0xFF0A1E3C) : Colors.white;
    final inactiveTrack =
        dark ? const Color(0xFF2A3F63) : const Color(0xFF7A8288);
    const inactiveThumb = Colors.white;
    final inactiveOutline =
        dark ? const Color(0xFF7FA8D9) : const Color(0xFF5F6368);
    return SwitchListTile(
      title: title,
      subtitle: subtitle,
      value: value,
      activeThumbColor: activeThumb,
      activeTrackColor: activeTrack,
      inactiveThumbColor: inactiveThumb,
      inactiveTrackColor: inactiveTrack,
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? activeTrack
            : inactiveOutline,
      ),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => Icon(
          states.contains(WidgetState.selected) ? Icons.check : Icons.close,
          size: 16,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : inactiveOutline,
        ),
      ),
      onChanged: onChanged,
    );
  }
}

/// مؤشر سحب + خانة رقم قابلة للكتابة لقيمة واحدة (حجم
/// الخط، بلر الخلفية): السحب يحدّث الرقم، وكتابة الرقم
/// وتأكيده يحرّك المؤشر، وكلاهما يُحفظ فورًا.
class _SliderNumberTile extends StatefulWidget {
  const _SliderNumberTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.suffix,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final String suffix;
  final ValueChanged<double> onChanged;

  @override
  State<_SliderNumberTile> createState() => _SliderNumberTileState();
}

class _SliderNumberTileState extends State<_SliderNumberTile> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.value.round().toString());

  @override
  void didUpdateWidget(_SliderNumberTile old) {
    super.didUpdateWidget(old);
    final text = widget.value.round().toString();
    if (_controller.text != text &&
        int.tryParse(_controller.text) != widget.value.round()) {
      _controller.text = text;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) {
      _controller.text = widget.value.round().toString();
      return;
    }
    widget.onChanged(parsed.clamp(widget.min, widget.max));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(widget.subtitle, style: Theme.of(context).textTheme.bodySmall),
          Row(
            children: [
              Expanded(
                // بلا فقاعة label فوق المؤشر: كانت تطفو فوق نص
                // الشرح وتتداخل معه؛ الرقم ظاهر في الخانة بجانبه.
                child: Slider(
                  value: widget.value.clamp(widget.min, widget.max),
                  min: widget.min,
                  max: widget.max,
                  divisions: (widget.max - widget.min).round(),
                  onChanged: widget.onChanged,
                ),
              ),
              const SizedBox(width: 8),
              // خانة واسعة باتجاه LTR صريح: الرقم و٪ يظهران
              // كاملين (100٪/121٪) بلا قصّ ولا انعكاس، حتى مع
              // تكبير خط الواجهة نفسه.
              SizedBox(
                width: 112,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    style: const TextStyle(fontSize: 16),
                    decoration: InputDecoration(
                      isDense: true,
                      suffixText: widget.suffix,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _submit,
                    onEditingComplete: () => _submit(_controller.text),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// قسم واحد في قائمة الإعدادات.
class _SettingsSection {
  const _SettingsSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}

/// الإعدادات مقسمة: قائمة أقسام، وكل قسم يفتح صفحته الخاصة
/// بانزلاق فاخر (بدل القائمة الطويلة الواحدة في الأساسية).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <_SettingsSection>[
      _SettingsSection(
        title: 'المظهر',
        subtitle: 'الوضع الليلي، الثيمات، حجم الخط، الأيقونة',
        icon: Icons.palette_outlined,
        builder: (_) => const _AppearancePage(),
      ),
      _SettingsSection(
        title: 'المصحف والقراءة',
        subtitle: 'الكلمات المفتاحية، اسم الرواية، خلفية الصفحة',
        icon: Icons.menu_book_outlined,
        builder: (_) => const _ReadingPage(),
      ),
      _SettingsSection(
        title: 'العلامات والحفظ',
        subtitle: 'العلامات الأربع وآخر موضع قراءة',
        icon: Icons.bookmark_border,
        builder: (_) => const _MarksPage(),
      ),
      _SettingsSection(
        title: 'المتون والشرح',
        subtitle: 'المتون الثلاثة وشروحها ومصادرها',
        icon: Icons.library_books_outlined,
        builder: (_) => const _MutunSettingsPage(),
      ),
      _SettingsSection(
        title: 'عام',
        subtitle: 'عند فتح التطبيق، لمحة والمصادر، الإصدار',
        icon: Icons.settings_outlined,
        builder: (_) => const _GeneralPage(),
      ),
    ];
    return Scaffold(
      appBar: const GlassAppBar(title: Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (var i = 0; i < sections.length; i++)
            StaggerIn(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PressScale(
                  onTap: () => Navigator.of(context)
                      .push(PremiumRoute<void>(builder: sections[i].builder)),
                  child: GlassCard(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                        child: Icon(sections[i].icon,
                            color: Theme.of(context).colorScheme.primary),
                      ),
                      title: Text(sections[i].title,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                      subtitle: Text(sections[i].subtitle),
                      trailing: const Icon(Icons.chevron_left),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Center(
            child: Text('رَتِّل-تجريبي • الإصدار 2.15.5-trial',
                style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// هيكل صفحة قسم إعدادات: عنوان + بطاقة محتوى متدرجة الدخول.
class _SectionPage extends StatelessWidget {
  const _SectionPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (var i = 0; i < children.length; i++)
            StaggerIn(index: i, child: children[i]),
        ],
      ),
    );
  }
}

class _AppearancePage extends StatefulWidget {
  const _AppearancePage();

  @override
  State<_AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<_AppearancePage> {
  bool _darkMode = darkModeNotifier.value;
  DarkPalette _darkPalette = darkPaletteNotifier.value;
  bool _newLook = newLookNotifier.value;
  double _fontScale = fontScaleNotifier.value;
  double _bgBlur = bgBlurNotifier.value;
  String? _appIconName;
  bool _appIconBusy = false;

  @override
  void initState() {
    super.initState();
    UiPrefsStore.load().then((_) {
      if (!mounted) return;
      setState(() {
        _darkMode = darkModeNotifier.value;
        _darkPalette = darkPaletteNotifier.value;
        _newLook = newLookNotifier.value;
        _fontScale = fontScaleNotifier.value;
        _bgBlur = bgBlurNotifier.value;
      });
    });
    AppIconStore.currentName().then((name) {
      if (mounted) setState(() => _appIconName = name);
    });
  }

  Future<void> _setAppIcon(AppIconOption option) async {
    if (_appIconBusy || option.nativeName == _appIconName) return;
    setState(() => _appIconBusy = true);
    try {
      await AppIconStore.setIcon(option.nativeName);
      if (mounted) setState(() => _appIconName = option.nativeName);
    } on AppIconException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _appIconBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      title: 'المظهر',
      children: [
        GlassCard(
          child: Column(
            children: [
              VisibleSwitchListTile(
                title: const Text('الوضع الليلي'),
                subtitle: const Text(
                    'يلوّن واجهة التطبيق فقط؛ صفحة المصحف بيضاء دائمًا'),
                value: _darkMode,
                onChanged: (value) async {
                  setState(() => _darkMode = value);
                  await UiPrefsStore.setDarkMode(value);
                },
              ),
              const Divider(height: 1),
              VisibleSwitchListTile(
                title: const Text('المظهر الجديد'),
                subtitle: const Text(
                    'زخارف ونجوم خفيفة في خلفية الواجهة وبطاقات أدوَر'),
                value: _newLook,
                onChanged: (value) async {
                  setState(() => _newLook = value);
                  await UiPrefsStore.setNewLook(value);
                },
              ),
              const Divider(height: 1),
              _SliderNumberTile(
                title: 'حجم خط الواجهة',
                subtitle: 'يكبّر نصوص الواجهة والقوائم، لا صفحة المصحف',
                value: _fontScale * 100,
                min: UiPrefsStore.fontScaleMin * 100,
                max: UiPrefsStore.fontScaleMax * 100,
                suffix: '٪',
                onChanged: (value) async {
                  setState(() => _fontScale = value / 100);
                  await UiPrefsStore.setFontScale(value / 100);
                },
              ),
              const Divider(height: 1),
              _SliderNumberTile(
                title: 'بلر الخلفية',
                subtitle: 'تمويه النجوم والزخارف خلف النصوص فقط (0 = بلا بلر)',
                value: _bgBlur,
                min: UiPrefsStore.bgBlurMin,
                max: UiPrefsStore.bgBlurMax,
                suffix: '',
                onChanged: (value) async {
                  setState(() => _bgBlur = value);
                  await UiPrefsStore.setBgBlur(value);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('الثيم الليلي', Icons.nightlight_outlined),
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final palette in darkPalettes)
                  _DarkPaletteChoice(
                    palette: palette,
                    selected: palette.id == _darkPalette.id,
                    onTap: () async {
                      setState(() {
                        _darkPalette = palette;
                        _darkMode = true;
                      });
                      await UiPrefsStore.setDarkPalette(palette);
                    },
                    onCustomize: () => Navigator.of(context).push(
                      PremiumRoute<void>(
                        builder: (_) => ThemeCustomScreen(palette: palette),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('زخارف الخلفية', Icons.auto_awesome_outlined),
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'اختر شكل الزخرفة؛ تظهر هادئة في خلفية الواجهة فقط، ولا تصل لصفحة المصحف أبدًا. ليلًا مع زخارف الثيم، ونهارًا مع «المظهر الجديد».',
                  style: TextStyle(height: 1.7),
                ),
                const SizedBox(height: 12),
                OrnamentStylePicker(
                  onPicked: (style) {
                    // اختيار شكل يعني إرادة رؤيته: تُفتح
                    // زخارف الثيم الليلي الحالي معه.
                    if (style != OrnamentStyle.none) {
                      final paletteId = darkPaletteNotifier.value.id;
                      final custom = themeCustomFor(paletteId);
                      if (!custom.ornaments) {
                        UiPrefsStore.setThemeCustom(
                            paletteId, custom.copyWith(ornaments: true));
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('أيقونة التطبيق', Icons.apps_outlined),
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final option in appIconOptions)
                  _AppIconChoice(
                    option: option,
                    selected: option.nativeName == _appIconName,
                    enabled: !_appIconBusy,
                    onTap: () => _setAppIcon(option),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadingPage extends StatefulWidget {
  const _ReadingPage();

  @override
  State<_ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<_ReadingPage> {
  bool _keywordsShown = keywordsShownNotifier.value;
  bool _riwayaSubtitle = riwayaSubtitleNotifier.value;

  @override
  void initState() {
    super.initState();
    UiPrefsStore.load().then((_) {
      if (!mounted) return;
      setState(() {
        _keywordsShown = keywordsShownNotifier.value;
        _riwayaSubtitle = riwayaSubtitleNotifier.value;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      title: 'المصحف والقراءة',
      children: [
        GlassCard(
          child: Column(
            children: [
              VisibleSwitchListTile(
                title: const Text('اسم الرواية تحت اسم السورة'),
                subtitle: const Text(
                    'يظهر «قالون عن نافع» تحت اسم السورة في أعلى القارئ'),
                value: _riwayaSubtitle,
                onChanged: (value) async {
                  setState(() => _riwayaSubtitle = value);
                  await UiPrefsStore.setRiwayaSubtitleShown(value);
                },
              ),
              const Divider(height: 1),
              VisibleSwitchListTile(
                title: const Text('الكلمات المفتاحية'),
                subtitle: const Text(
                    'يُظهر شريط قالون الأصلي (الحرف المخالف لحفص، الإدغام، الإمالة) في الفراغ أسفل الآيات بين خطّين متوازيين، وإغلاقه يخفيه'),
                value: _keywordsShown,
                onChanged: (value) async {
                  setState(() => _keywordsShown = value);
                  await UiPrefsStore.setKeywordsShown(value);
                },
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.crop_portrait_outlined),
                title: Text('خلفية الصفحة'),
                subtitle: Text('بيضاء دائمًا، لا يمسّها أي ثيم'),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.zoom_in_outlined),
                title: Text('تكبير الصفحة'),
                subtitle: Text(
                    'قرّب بإصبعين أو انقر مرتين أو استخدم مؤشر الزوم وزراري التكبير والتصغير في الشريط السفلي'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarksPage extends StatefulWidget {
  const _MarksPage();

  @override
  State<_MarksPage> createState() => _MarksPageState();
}

class _MarksPageState extends State<_MarksPage> {
  Map<int, int> _marks = const {};
  int? _lastPage;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final marks = await TrialStore.marks();
    final last = await TrialStore.lastPage();
    if (!mounted) return;
    setState(() {
      _marks = marks;
      _lastPage = last;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      title: 'العلامات والحفظ',
      children: [
        GlassCard(
          child: Column(
            children: [
              for (var i = 0; i < TrialStore.markNames.length; i++) ...[
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(TrialStore.markNames[i]),
                  subtitle: Text(_marks[i] == null
                      ? 'غير محفوظة'
                      : 'صفحة ${_marks[i]} — ${trialSurahForPage(_marks[i]!)}'),
                  trailing: _marks[i] == null
                      ? null
                      : IconButton(
                          tooltip: 'حذف العلامة',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await TrialStore.deleteMark(i);
                            await _reload();
                          },
                        ),
                ),
                if (i < TrialStore.markNames.length - 1)
                  const Divider(height: 1),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('آخر موضع قراءة'),
                subtitle: Text(_lastPage == null
                    ? 'لا موضع محفوظ بعد'
                    : 'صفحة $_lastPage — ${trialSurahForPage(_lastPage!)}'),
                trailing: _lastPage == null
                    ? null
                    : IconButton(
                        tooltip: 'مسح آخر موضع',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await TrialStore.clearLastPage();
                          await _reload();
                        },
                      ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.delete_sweep_outlined,
                    color: Theme.of(context).colorScheme.error),
                title: Text('حذف كل العلامات',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: _marks.isEmpty
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => GlassAlertDialog(
                            title: const Text('حذف كل العلامات؟'),
                            content: const Text(
                                'ستُحذف العلامات الأربع المحفوظة في النسخة التجريبية.'),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(false),
                                child: const Text('إلغاء'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: const Text('حذف'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await TrialStore.deleteAllMarks();
                          await _reload();
                        }
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MutunSettingsPage extends StatelessWidget {
  const _MutunSettingsPage();

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      title: 'المتون والشرح',
      children: [
        const GlassCard(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'في النسخة التجريبية تظهر المتون الثلاثة في قائمتها لتجربة التنقل، ومحتواها الكامل (الصفحات والشروح والصوت) في النسخة الأساسية. شرح الشاطبية (الوافي) مضمّن هنا لأبيات «الشواهد» في قارئ قالون.',
              style: TextStyle(fontSize: 15, height: 1.8),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('لمحة والمصادر'),
            subtitle: const Text('مصادر المصاحف والمتون وشروحها'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              PremiumRoute<void>(builder: (_) => const _AboutScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _GeneralPage extends StatefulWidget {
  const _GeneralPage();

  @override
  State<_GeneralPage> createState() => _GeneralPageState();
}

class _GeneralPageState extends State<_GeneralPage> {
  LaunchMode _mode = LaunchMode.home;

  @override
  void initState() {
    super.initState();
    TrialStore.launchMode().then((mode) {
      if (mounted) setState(() => _mode = mode);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SectionPage(
      title: 'عام',
      children: [
        const _SectionTitle('عند فتح التطبيق', Icons.launch_outlined),
        GlassCard(
          child: RadioGroup<LaunchMode>(
            groupValue: _mode,
            onChanged: (value) async {
              if (value == null) return;
              setState(() => _mode = value);
              await TrialStore.setLaunchMode(value);
            },
            child: const Column(
              children: [
                RadioListTile<LaunchMode>(
                  value: LaunchMode.home,
                  title: Text('فتح الشاشة الرئيسية'),
                ),
                Divider(height: 1),
                RadioListTile<LaunchMode>(
                  value: LaunchMode.lastPosition,
                  title: Text('فتح آخر موضع قراءة'),
                  subtitle: Text('يكمل من آخر صفحة وصلت إليها في قالون'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        GlassCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('لمحة والمصادر'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  PremiumRoute<void>(builder: (_) => const _AboutScreen()),
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.science_outlined),
                title: Text('النسخة التجريبية'),
                subtitle: Text(
                    'رَتِّل-تجريبي 2.15.5-trial — نافع: قالون (الجزء الأول) فقط، لتجربة التفاعلات الجديدة قبل الأساسية'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// لمحة: وصف النسخة التجريبية ومصادرها.
class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('لمحة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          GlassCard(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'رَتِّل-تجريبي: نسخة خفيفة لتجربة التفاعلات الجديدة (المفتاح المنزلق، توسّع القارئ، أقسام الإعدادات). فيها قارئ واحد: نافع المدني، برواية قالون — الجزء الأول فقط (21 صفحة بالتصميم النهائي)، وورش ظاهر في القائمة لكنه غير متاح في التجريبي. المتون الثلاثة ظاهرة في قائمتها ومحتواها الكامل في الأساسية.',
                style: TextStyle(fontSize: 16, height: 1.8),
              ),
            ),
          ),
          SizedBox(height: 24),
          _SectionTitle('المصادر'),
          _SourceCard(
            title: 'مصدر صفحات قالون',
            body:
                'صفحات الجزء الأول من مصحف قالون عن نافع بالتصميم النهائي، معروضة كما هي بلا أي تعديل على النص القرآني.',
          ),
          _SourceCard(
            title: 'مصدر الشواهد وشرحها',
            body:
                'أبيات الشاطبية (حرز الأماني ووجه التهاني) وشرحها: الوافي في شرح الشاطبية — عبد الفتاح القاضي — المكتبة الشاملة:\nshamela.ws/book/38075',
          ),
          _SourceCard(
            title: 'مصادر المتون',
            body:
                'متن الشاطبية، والمقدمة الجزرية، وتحفة الأطفال — من نسخ مطبوعة معتمدة (المحتوى الكامل في النسخة الأساسية).',
          ),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(body, style: const TextStyle(fontSize: 15, height: 1.8)),
          ],
        ),
      ),
    );
  }
}

class _DarkPaletteChoice extends StatelessWidget {
  const _DarkPaletteChoice({
    required this.palette,
    required this.selected,
    required this.onTap,
    required this.onCustomize,
  });

  final DarkPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 96,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.white.withValues(alpha: 0.02),
          border: Border.all(
            color: selected ? accent : Colors.white.withValues(alpha: 0.16),
            width: selected ? 2.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.38),
                    blurRadius: 18,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Stack(
              children: [
                Container(
                  width: 72,
                  height: 52,
                  decoration: BoxDecoration(
                    // معاينة الثيم كما يظهر فعلًا: توهّج
                    // لونيه المشبعين فوق خلفيته العميقة،
                    // وشريحة زجاجية تنكسر فيها الألوان.
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color.alphaBlend(
                            palette.accent.withValues(alpha: 0.55), palette.bg),
                        palette.bg,
                        Color.alphaBlend(
                            palette.secondary.withValues(alpha: 0.50),
                            palette.bg),
                      ],
                      stops: const [0, 0.52, 1],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.28)),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      height: 16,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Colors.white.withValues(alpha: 0.55),
                            palette.accent.withValues(alpha: 0.28),
                            palette.secondary.withValues(alpha: 0.42),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.85),
                            width: 0.9),
                        boxShadow: [
                          BoxShadow(
                            color: palette.accent.withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    top: 2,
                    left: 2,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: accent,
                      child: Icon(
                        Icons.check,
                        size: 13,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              palette.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            IconButton(
              tooltip: 'تخصيص الثيم',
              icon: const Icon(Icons.tune, size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: onCustomize,
            ),
          ],
        ),
      ),
    );
  }
}

/// اختيار واحد في منتقي أيقونة التطبيق: صورة الأيقونة
/// واسمها، وإطار وعلامة ✓ على المختارة حاليًا.
class _AppIconChoice extends StatelessWidget {
  const _AppIconChoice({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final AppIconOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'أيقونة ${option.label}',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            selected ? scheme.primary : scheme.outlineVariant,
                        width: selected ? 3 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        option.asset,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        cacheWidth: 180,
                      ),
                    ),
                  ),
                  if (selected)
                    PositionedDirectional(
                      top: -6,
                      end: -6,
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        child: const Icon(Icons.check, size: 14),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                option.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, [this.icon]);

  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// لمحة: وصف التطبيق، وتحته المصادر كلها مجمعة في مكان واحد.
class ThemeCustomScreen extends StatefulWidget {
  const ThemeCustomScreen({super.key, required this.palette});

  final DarkPalette palette;

  @override
  State<ThemeCustomScreen> createState() => _ThemeCustomScreenState();
}

class _ThemeCustomScreenState extends State<ThemeCustomScreen> {
  late ThemeCustom _custom = themeCustomFor(widget.palette.id);

  static const List<Color> _bgColors = <Color>[
    Color(0xFF041F18),
    Color(0xFF0B0B0D),
    Color(0xFF20060E),
    Color(0xFF04252B),
    Color(0xFF1D1208),
    Color(0xFF020D09),
    Color(0xFF0A1030),
    Color(0xFF160A2E),
    Color(0xFF2B0A1E),
    Color(0xFF101820),
    Color(0xFF1A1A12),
    Color(0xFF000000),
  ];
  static const List<Color> _accentColors = <Color>[
    Color(0xFFD9A441),
    Color(0xFFF2E3C6),
    Color(0xFFA8E6C5),
    Color(0xFF7FD1B9),
    Color(0xFFE8A0B4),
    Color(0xFF9EC5FF),
    Color(0xFFFFB37F),
    Color(0xFFFF8FA3),
    Color(0xFFC3B2FF),
    Color(0xFF8FE3FF),
    Color(0xFFF7F3E8),
    Color(0xFFB7F07F),
  ];

  @override
  void initState() {
    super.initState();
    UiPrefsStore.setDarkPalette(widget.palette);
  }

  Future<void> _update(ThemeCustom custom) async {
    setState(() => _custom = custom);
    await UiPrefsStore.setThemeCustom(widget.palette.id, custom);
  }

  Widget _swatches(
      List<Color> colors, Color? selected, ValueChanged<Color?> onPick) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ChoiceChip(
          label: const Text('الافتراضي'),
          selected: selected == null,
          onSelected: (_) => onPick(null),
        ),
        for (final color in colors)
          InkWell(
            onTap: () => onPick(color),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == color
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).dividerColor,
                  width: selected == color ? 3 : 1,
                ),
              ),
              child: selected == color
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _slider(String title, double value, double min, double max,
      ValueChanged<double> onChanged,
      {String? low, String? high}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        Slider(value: value, min: min, max: max, onChanged: onChanged),
        if (low != null && high != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(low), Text(high)],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final effective = effectiveDarkPalette(widget.palette, _custom);
    return Scaffold(
      appBar: GlassAppBar(title: Text('تخصيص: ${widget.palette.label}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 170,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [effective.surface, effective.bg, effective.bg],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color:
                      effective.accent.withValues(alpha: _custom.glow * 0.55),
                  blurRadius: _custom.glow * 36,
                  spreadRadius: _custom.glow * 4,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AuroraBackground(
                      accent: effective.accent,
                      secondary: effective.secondary,
                      intensity: 0.9 + _custom.glow * 0.8,
                    ),
                  ),
                  if (_custom.ornaments)
                    Positioned.fill(
                      child: ValueListenableBuilder<OrnamentStyle>(
                        valueListenable: ornamentStyleNotifier,
                        builder: (context, style, _) => OrnamentOverlay(
                          color: effective.accent,
                          opacity: _custom.ornamentOpacity,
                          style: style,
                        ),
                      ),
                    ),
                  Center(
                    child: LiquidGlass(
                      tint: effective.surface,
                      accent: effective.accent,
                      secondary: effective.secondary,
                      radius: 22,
                      opacity: 0.28,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 26, vertical: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.palette.label,
                              style: TextStyle(
                                color: effective.accent,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: effective.accent,
                                foregroundColor: effective.bg,
                              ),
                              onPressed: () {},
                              child: const Text('زر تجريبي'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('لون الخلفية',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          _swatches(_bgColors, _custom.bg,
              (c) => _update(_custom.copyWith(bg: c, clearBg: c == null))),
          const SizedBox(height: 24),
          const Text('لون الأزرار والعناوين',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          _swatches(
              _accentColors,
              _custom.accent,
              (c) =>
                  _update(_custom.copyWith(accent: c, clearAccent: c == null))),
          const SizedBox(height: 16),
          VisibleSwitchListTile(
            title: const Text('الزخارف والنجوم'),
            subtitle: const Text(
                'زخارف خفيفة في خلفية الوضع الليلي فقط، لا على صفحة المصحف.'),
            value: _custom.ornaments,
            onChanged: (v) => _update(_custom.copyWith(ornaments: v)),
          ),
          const SizedBox(height: 8),
          const Text('شكل الزخارف',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          OrnamentStylePicker(
            onPicked: (style) {
              if (style != OrnamentStyle.none && !_custom.ornaments) {
                _update(_custom.copyWith(ornaments: true));
              }
            },
          ),
          const SizedBox(height: 8),
          _slider('شفافية الزخارف', _custom.ornamentOpacity, 0, 1,
              (v) => _update(_custom.copyWith(ornamentOpacity: v)),
              low: 'خفيفة', high: 'واضحة'),
          _slider('التوهج', _custom.glow, 0, 1,
              (v) => _update(_custom.copyWith(glow: v)),
              low: 'بدون', high: 'قوي'),
          _slider('دفء اللون', _custom.warmth, -1, 1,
              (v) => _update(_custom.copyWith(warmth: v)),
              low: 'بارد', high: 'دافئ'),
          _slider('غمق / فتح الألوان', _custom.lightness, -1, 1,
              (v) => _update(_custom.copyWith(lightness: v)),
              low: 'أغمق', high: 'أفتح'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _update(const ThemeCustom()),
            icon: const Icon(Icons.restart_alt),
            label: const Text('إعادة تعيين هذا الثيم'),
          ),
        ],
      ),
    );
  }
}
