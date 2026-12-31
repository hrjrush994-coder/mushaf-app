// شاشة الإعدادات: خيار "عند فتح التطبيق"، والمظهر والصفحة
// (الوضع الليلي، الكلمات المفتاحية — الصفحة بيضاء دائمًا)،
// وأيقونة التطبيق على الشاشة الرئيسية، ولمحة عن التطبيق،
// ومصادر المصاحف والمتون وشروح المتون.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/enlarged_text.dart';
import '../data/launch_mode.dart';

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

/// ثيم ليلي واحد من الستة التي اختارها يوسف 2026-12-27.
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
    bg: Color(0xFF041F18),
    surface: Color(0xFF073227),
    card: Color(0xFF0B4232),
    outline: Color(0xFF1E5C48),
    accent: Color(0xFFD9A441),
    secondary: Color(0xFF7FD1B9),
    onSurface: Color(0xFFF4EFE2),
    muted: Color(0xFFA8CBBE),
  ),
  DarkPalette(
    id: 'charcoal',
    label: 'فحمي وذهبي',
    bg: Color(0xFF0B0B0D),
    surface: Color(0xFF16161A),
    card: Color(0xFF1F1F24),
    outline: Color(0xFF3A3A42),
    accent: Color(0xFFD9A441),
    secondary: Color(0xFFE8C87A),
    onSurface: Color(0xFFF5F1E8),
    muted: Color(0xFFB8B4AA),
  ),
  DarkPalette(
    id: 'burgundy',
    label: 'عنابي وذهبي',
    bg: Color(0xFF20060E),
    surface: Color(0xFF320A16),
    card: Color(0xFF421020),
    outline: Color(0xFF6B2438),
    accent: Color(0xFFE0B45C),
    secondary: Color(0xFFE8A0B4),
    onSurface: Color(0xFFF7ECEC),
    muted: Color(0xFFD3A7B0),
  ),
  DarkPalette(
    id: 'petrol',
    label: 'بترولي وكريمي',
    bg: Color(0xFF04252B),
    surface: Color(0xFF07363F),
    card: Color(0xFF0B4752),
    outline: Color(0xFF1E6373),
    accent: Color(0xFFF2E3C6),
    secondary: Color(0xFF7FD1C9),
    onSurface: Color(0xFFF2EDE0),
    muted: Color(0xFFA9CFC9),
  ),
  DarkPalette(
    id: 'bronze',
    label: 'بني برونزي وذهبي',
    bg: Color(0xFF1D1208),
    surface: Color(0xFF2C1B0E),
    card: Color(0xFF3A2514),
    outline: Color(0xFF5C3D22),
    accent: Color(0xFFD9A441),
    secondary: Color(0xFFE8C87A),
    onSurface: Color(0xFFF5EBDD),
    muted: Color(0xFFCBB59A),
  ),
  DarkPalette(
    id: 'mint',
    label: 'أخضر أسود ونعناعي',
    bg: Color(0xFF020D09),
    surface: Color(0xFF051A12),
    card: Color(0xFF08261A),
    outline: Color(0xFF17402E),
    accent: Color(0xFFA8E6C5),
    secondary: Color(0xFFD9A441),
    onSurface: Color(0xFFEAF7EF),
    muted: Color(0xFF9CC9B2),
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

/// زخارف ونجوم خفيفة في خلفية الواجهة فقط (خلف المحتوى،
/// فلا تظهر أبدًا فوق صفحة المصحف البيضاء)، لا تعيق اللمس.
class OrnamentOverlay extends StatelessWidget {
  const OrnamentOverlay({
    super.key,
    required this.color,
    required this.opacity,
  });

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _OrnamentPainter(color: color, opacity: opacity),
        size: Size.infinite,
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0 || size.isEmpty) return;
    var seed = 1234567;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    for (var i = 0; i < 90; i++) {
      final x = next() * size.width;
      final y = next() * size.height;
      final r = 1.6 + next() * 3.4;
      final alpha = (opacity * (0.18 + next() * 0.5)).clamp(0.0, 1.0);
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

  @override
  bool shouldRepaint(_OrnamentPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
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

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  LaunchMode _mode = LaunchMode.home;
  bool _loaded = false;

  // تكبير نص المصاحف (الافتراضي مفعّل).
  bool _enlarged = true;

  // المظهر والصفحة.
  bool _darkMode = darkModeNotifier.value;
  DarkPalette _darkPalette = darkPaletteNotifier.value;
  bool _keywordsShown = keywordsShownNotifier.value;
  bool _riwayaSubtitle = riwayaSubtitleNotifier.value;
  bool _newLook = newLookNotifier.value;
  double _fontScale = fontScaleNotifier.value;
  double _bgBlur = bgBlurNotifier.value;

  // أيقونة الشاشة الرئيسية الحالية (null = الأصلية)، وحارس
  // أثناء تبديلها حتى لا تتداخل نقرتان.
  String? _appIconName;
  Map<BookmarkKind, Bookmark?> _marks = <BookmarkKind, Bookmark?>{};
  bool _changingAppIcon = false;

  @override
  void initState() {
    super.initState();
    LaunchModeStore.get().then((mode) {
      if (mounted) {
        setState(() {
          _mode = mode;
          _loaded = true;
        });
      }
    });
    EnlargedTextStore.get().then((value) {
      if (mounted) setState(() => _enlarged = value);
    });
    UiPrefsStore.load().then((_) {
      if (mounted) {
        setState(() {
          _darkMode = darkModeNotifier.value;
          _darkPalette = darkPaletteNotifier.value;
          _keywordsShown = keywordsShownNotifier.value;
          _riwayaSubtitle = riwayaSubtitleNotifier.value;
          _newLook = newLookNotifier.value;
          _fontScale = fontScaleNotifier.value;
          _bgBlur = bgBlurNotifier.value;
        });
      }
    });
    AppIconStore.currentName().then((name) {
      if (mounted) setState(() => _appIconName = name);
    });
    _loadMarks();
  }

  Future<void> _setAppIcon(AppIconOption option) async {
    if (_changingAppIcon || option.nativeName == _appIconName) return;
    setState(() => _changingAppIcon = true);
    try {
      await AppIconStore.setIcon(option.nativeName);
      if (!mounted) return;
      setState(() => _appIconName = option.nativeName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تغيير أيقونة التطبيق إلى: ${option.label}')),
      );
    } on AppIconException catch (e) {
      if (!mounted) return;
      // يبقى الاختيار المعروض كما كان: لم يطبّق النظام شيئًا.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _changingAppIcon = false);
    }
  }

  Future<void> _loadMarks() async {
    final marks = <BookmarkKind, Bookmark?>{};
    for (final kind in BookmarkKind.values) {
      marks[kind] = await BookmarkStore.get(kind);
    }
    if (mounted) setState(() => _marks = marks);
  }

  Future<void> _deleteMark(BookmarkKind kind) async {
    await BookmarkStore.clear(kind);
    await _loadMarks();
  }

  Future<void> _deleteAllMarks() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الأربع علامات؟'),
        content: const Text(
          'سيتم حذف علامة 1 وعلامة 2 والورد والإجازة كلها.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await BookmarkStore.clearAll();
    await _loadMarks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف الأربع علامات')),
      );
    }
  }

  Future<void> _setMode(LaunchMode mode) async {
    setState(() => _mode = mode);
    await LaunchModeStore.set(mode);
  }

  @override
  Widget build(BuildContext context) {
    final green = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1) المظهر: الوضع الليلي وثيماته الستة + أيقونة التطبيق.
          const _SectionTitle('المظهر', Icons.palette_outlined),
          Card(
            child: Column(
              children: [
                VisibleSwitchListTile(
                  title: const Text('الوضع الليلي'),
                  subtitle: const Text(
                    'لواجهة التطبيق فقط؛ صفحات المصاحف والمتون تبقى بيضاء كما هي دون أي تغيير. اختر الثيم الليلي من تحت.',
                  ),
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
                    'شكل زجاجي متدرج للواجهة كلها مع نجوم في الخلفية فقط، لا فوق صفحة المصحف. أطفئه إن لم يعجبك فيعود الشكل الأصلي.',
                  ),
                  value: _newLook,
                  onChanged: (value) async {
                    setState(() => _newLook = value);
                    await UiPrefsStore.setNewLook(value);
                  },
                ),
                const Divider(height: 1),
                _SliderNumberTile(
                  title: 'حجم الخط',
                  subtitle:
                      'تكبير/تصغير خط الواجهة بالمؤشر أو بكتابة الرقم (٪). لا يمسّ صفحة المصحف.',
                  value: _fontScale * 100,
                  min: UiPrefsStore.fontScaleMin * 100,
                  max: UiPrefsStore.fontScaleMax * 100,
                  suffix: '٪',
                  onChanged: (v) async {
                    setState(() => _fontScale = v / 100);
                    await UiPrefsStore.setFontScale(v / 100);
                  },
                ),
                const Divider(height: 1),
                _SliderNumberTile(
                  title: 'بلر الخلفية',
                  subtitle:
                      'ضبابية نجوم الخلفية فقط؛ البطاقات والهيدر والنصوص ثابتة واضحة لا يمسّها البلر. صفر = مفيش خالص (الافتراضي)، وكلما زاد الرقم زادت ضبابية النجوم.',
                  value: _bgBlur,
                  min: UiPrefsStore.bgBlurMin,
                  max: UiPrefsStore.bgBlurMax,
                  suffix: '',
                  onChanged: (v) async {
                    setState(() => _bgBlur = v);
                    await UiPrefsStore.setBgBlur(v);
                  },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الثيم الليلي',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final palette in darkPalettes)
                            _DarkPaletteChoice(
                              palette: palette,
                              selected: palette.id == _darkPalette.id,
                              onCustomize: () async {
                                setState(() {
                                  _darkPalette = palette;
                                  _darkMode = true;
                                });
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ThemeCustomScreen(palette: palette),
                                  ),
                                );
                              },
                              onTap: () async {
                                setState(() {
                                  _darkPalette = palette;
                                  _darkMode = true;
                                });
                                await UiPrefsStore.setDarkPalette(palette);
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'أيقونة التطبيق',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'اختر شكل أيقونة التطبيق على الشاشة الرئيسية للآيفون.',
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (final option in appIconOptions)
                            _AppIconChoice(
                              option: option,
                              selected: option.nativeName == _appIconName,
                              enabled: !_changingAppIcon,
                              onTap: () => _setAppIcon(option),
                            ),
                        ],
                      ),
                      if (_changingAppIcon) ...[
                        const SizedBox(height: 16),
                        const LinearProgressIndicator(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 2) المصحف والقراءة.
          const _SectionTitle('المصحف والقراءة', Icons.menu_book_outlined),
          Card(
            child: Column(
              children: [
                VisibleSwitchListTile(
                  title: const Text('الكلمات المفتاحية'),
                  subtitle: Text(
                    _keywordsShown
                        ? 'مفتوحة: تظهر الكلمات المفتاحية أسفل صفحة المصحف.'
                        : 'مغلقة: تُخفى الكلمات المفتاحية من أسفل صفحة المصحف.',
                  ),
                  value: _keywordsShown,
                  onChanged: (value) async {
                    setState(() => _keywordsShown = value);
                    await UiPrefsStore.setKeywordsShown(value);
                  },
                ),
                const Divider(height: 1),
                VisibleSwitchListTile(
                  title: const Text('اسم الرواية تحت اسم السورة'),
                  subtitle: const Text(
                    'يظهر اسم الرواية بين قوسين بخط صغير هادئ تحت اسم السورة في الشريط العلوي للقارئ.',
                  ),
                  value: _riwayaSubtitle,
                  onChanged: (value) async {
                    setState(() => _riwayaSubtitle = value);
                    await UiPrefsStore.setRiwayaSubtitleShown(value);
                  },
                ),
                const Divider(height: 1),
                VisibleSwitchListTile(
                  title: const Text('تكبير نص المصاحف'),
                  subtitle: const Text(
                    'يكبّر نص صفحات المصاحف كلها مع بقاء إطار كل مصحف وصندوق ألوانه، لتسهيل القراءة. أوقفها للعودة للعرض العادي.',
                  ),
                  value: _enlarged,
                  onChanged: (value) async {
                    setState(() => _enlarged = value);
                    await EnlargedTextStore.set(value);
                  },
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.contrast_outlined),
                  title: Text('خلفية الصفحة'),
                  subtitle: Text(
                    'بيضاء دائمًا؛ صفحات المصاحف والمتون لا يغيّرها أي ثيم.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 3) العلامات والحفظ: الأربع علامات وحذفها.
          const _SectionTitle('العلامات والحفظ', Icons.bookmark_outline),
          Card(
            child: Column(
              children: [
                for (final kind in BookmarkKind.values) ...[
                  ListTile(
                    leading: Icon(
                      Icons.bookmark,
                      color: Color(kind.colorValue),
                    ),
                    title: Text(kind.label),
                    subtitle: Text(
                      _marks[kind] == null
                          ? 'غير محفوظة'
                          : '${findBook(_marks[kind]!.bookId)?.title ?? _marks[kind]!.bookId} — صفحة ${_marks[kind]!.page}',
                    ),
                    trailing: _marks[kind] == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'حذف ${kind.label}',
                            onPressed: () => _deleteMark(kind),
                          ),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('حذف الأربع علامات'),
                  onTap: _deleteAllMarks,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 4) المتون والشرح.
          const _SectionTitle('المتون والشرح', Icons.library_books_outlined),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.menu_book_outlined, color: green),
                  title: const Text('شروح المتون ومصادرها'),
                  subtitle: const Text(
                    'الوافي في شرح الشاطبية، والمنح الفكرية في شرح الجزرية، وفتح ذي الجلال في شرح تحفة الأطفال — تفاصيلها في لمحة والمصادر.',
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const _AboutScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 5) عام: عند فتح التطبيق + لمحة والمصادر.
          const _SectionTitle('عام', Icons.settings_outlined),
          Card(
            child: Column(
              children: [
                RadioGroup<LaunchMode>(
                  groupValue: _loaded ? _mode : null,
                  onChanged: (mode) {
                    if (mode != null) _setMode(mode);
                  },
                  child: Column(
                    children: [
                      const ListTile(
                        title: Text(
                          'عند فتح التطبيق',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      RadioListTile<LaunchMode>(
                        title: const Text('فتح آخر موضع'),
                        subtitle: const Text(
                          'يفتح التطبيق على آخر مصحف أو متن قُرئ، وعلى صفحته.',
                        ),
                        value: LaunchMode.last,
                        activeColor: green,
                      ),
                      const Divider(height: 1),
                      RadioListTile<LaunchMode>(
                        title: const Text('فتح الشاشة الرئيسية'),
                        subtitle: const Text(
                          'يفتح التطبيق دائمًا على قائمة المصاحف والمتون.',
                        ),
                        value: LaunchMode.home,
                        activeColor: green,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info_outline, color: green),
                  title: const Text('لمحة والمصادر'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const _AboutScreen()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// اختيار واحد في منتقي الثيم الليلي: معاينة بألوان الثيم
/// (خلفية وبطاقة وتمييز) واسمه، وإطار وعلامة ✓ على المختار.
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : Theme.of(context).dividerColor,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Stack(
              children: [
                Container(
                  width: 72,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.outline),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      height: 16,
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: palette.accent, width: 1.5),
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
class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لمحة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'تطبيق مصاحف القراءات العشر: واحد وعشرون مصحفًا بروايات القراءات العشر، مع قسم المتون: متن الشاطبية، والمقدمة الجزرية، وتحفة الأطفال، وشروحها، لتيسير قراءة القرآن الكريم ومدارسة علم القراءات والتجويد.',
                style: TextStyle(fontSize: 16, height: 1.8),
              ),
            ),
          ),
          SizedBox(height: 24),
          _SectionTitle('المصادر'),
          _SourceCard(
            title: 'مصادر المصاحف',
            body:
                'المصاحف الواحد والعشرون مأخوذة من موقع إسلام ويب — صفحة القراءات العشر:\nislamweb.net/ar/rewayat/القراءات-العشر',
          ),
          _SourceCard(
            title: 'مصادر المتون',
            body:
                'متن الشاطبية (حرز الأماني ووجه التهاني في القراءات السبع)، والمقدمة الجزرية، وتحفة الأطفال — من نسخ مطبوعة معتمدة.',
          ),
          _SourceCard(
            title: 'مصادر شروح المتون',
            body:
                'الوافي في شرح الشاطبية — عبد الفتاح القاضي — المكتبة الشاملة:\nshamela.ws/book/38075\n\nفتح ذي الجلال في شرح تحفة الأطفال — موقع الألوكة:\nalukah.net/literature_language/0/36192\n\nالمنح الفكرية في شرح المقدمة الجزرية — ملا علي القاري — موقع ذهبي (مرآة الشاملة):\nthahabi.org/book/21890',
          ),
          _SourceCard(
            title: 'مصادر السير الذاتية',
            body:
                'معرفة القراء الكبار على الطبقات والأعصار — شمس الدين الذهبي — المكتبة الشاملة:\nshamela.ws/book/8349\n\nغاية النهاية في طبقات القراء — ابن الجزري — المكتبة الشاملة:\nshamela.ws/book/30040',
          ),
          _SourceCard(
            title: 'مصادر صوت المتون',
            body:
                'متن الشاطبية: قراءة الشيخ عبد الرشيد صوفي — سلسلة «قراءة متن الشاطبية» — موقع إسلام هاوس (IslamHouse).\n\nالمقدمة الجزرية: قراءة الشيخ سعد بن سعيد الغامدي — «متن المقدمة الجزرية» — أرشيف الإنترنت (archive.org).\n\nتحفة الأطفال: قراءة الشيخ سعد بن سعيد الغامدي — «متن تحفة الأطفال» — أرشيف الإنترنت (archive.org).',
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
    return Card(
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

/// صفحة التحكم الكاملة في ثيم ليلي واحد؛ كل تغيير يُحفظ
/// لهذا الثيم وحده وينعكس فورًا على التطبيق.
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
      appBar: AppBar(title: Text('تخصيص: ${widget.palette.label}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 150,
            decoration: BoxDecoration(
              color: effective.bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: effective.outline),
              boxShadow: [
                BoxShadow(
                  color:
                      effective.accent.withValues(alpha: _custom.glow * 0.55),
                  blurRadius: _custom.glow * 36,
                  spreadRadius: _custom.glow * 4,
                ),
              ],
            ),
            child: Stack(
              children: [
                if (_custom.ornaments)
                  Positioned.fill(
                    child: OrnamentOverlay(
                      color: effective.accent,
                      opacity: _custom.ornamentOpacity,
                    ),
                  ),
                Center(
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
              ],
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
            subtitle: const Text('زخارف خفيفة فوق واجهة الوضع الليلي.'),
            value: _custom.ornaments,
            onChanged: (v) => _update(_custom.copyWith(ornaments: v)),
          ),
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
