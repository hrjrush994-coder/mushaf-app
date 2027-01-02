// رَتِّل-تجريبي 2.15.6-trial: نسخة خفيفة لتجربة التفاعلات
// الجديدة — نافع (قالون، الجزء الأول) فقط. الثيمات والخلفية
// كما في الأساسية: النجوم/البلر خلف الواجهة فقط، وصفحة
// المصحف بيضاء دائمًا لا يمسّها ثيم.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/trial_store.dart';
import 'screens/home_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/settings_screen.dart';
import 'ui/liquid_glass.dart';
import 'ui/splash.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // حمّل تفضيلات المظهر قبل أول إطار حتى لا يومض الثيم النهاري.
  UiPrefsStore.load().whenComplete(() {
    runApp(const MushafApp());
  });
}

class MushafApp extends StatefulWidget {
  const MushafApp({super.key});

  @override
  State<MushafApp> createState() => _MushafAppState();
}

class _MushafAppState extends State<MushafApp> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    UiPrefsStore.load();
  }

  void _onSplashDone() {
    if (!mounted || _splashDone) return;
    setState(() => _splashDone = true);
    _maybeOpenLastPosition();
  }

  /// خيار «عند فتح التطبيق = فتح آخر موضع».
  Future<void> _maybeOpenLastPosition() async {
    final mode = await TrialStore.launchMode();
    if (mode != LaunchMode.lastPosition) return;
    final last = await TrialStore.lastPage();
    if (last == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => ReaderScreen(initialPage: last),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, dark, _) {
        return ValueListenableBuilder<DarkPalette>(
          valueListenable: darkPaletteNotifier,
          builder: (context, basePalette, _) {
            return ValueListenableBuilder<Map<String, ThemeCustom>>(
              valueListenable: themeCustomNotifier,
              builder: (context, customs, _) {
                final custom = customs[basePalette.id] ?? const ThemeCustom();
                final palette = effectiveDarkPalette(basePalette, custom);
                return ValueListenableBuilder<double>(
                  valueListenable: bgBlurNotifier,
                  builder: (context, bgBlur, _) => ValueListenableBuilder<bool>(
                    valueListenable: newLookNotifier,
                    builder: (context, newLook, _) => MaterialApp(
                      title: 'رَتِّل-تجريبي',
                      navigatorKey: navigatorKey,
                      debugShowCheckedModeBanner: false,
                      locale: const Locale('ar'),
                      supportedLocales: const [Locale('ar'), Locale('en')],
                      localizationsDelegates: const [
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                      theme: _lightTheme(newLook),
                      darkTheme: _darkTheme(palette, custom, newLook),
                      builder: (context, child) {
                        return ValueListenableBuilder<OrnamentStyle>(
                          valueListenable: ornamentStyleNotifier,
                          builder: (context, ornamentStyle, _) =>
                              ValueListenableBuilder<double>(
                            valueListenable: fontScaleNotifier,
                            builder: (context, fontScale, _) {
                              final mq = MediaQuery.of(context);
                              final scaled = MediaQuery(
                                data: mq.copyWith(
                                  textScaler: TextScaler.linear(
                                      mq.textScaler.scale(1) * fontScale),
                                ),
                                child: child!,
                              );
                              final showStars =
                                  ornamentStyle != OrnamentStyle.none &&
                                      (newLook || (dark && custom.ornaments));
                              if (!dark && !showStars) {
                                return Stack(children: [
                                  Positioned.fill(
                                    child: ColoredBox(
                                      color: dark
                                          ? palette.bg
                                          : const Color(0xFFF2F3F5),
                                    ),
                                  ),
                                  scaled,
                                  if (!_splashDone)
                                    Positioned.fill(
                                      child:
                                          RattelSplash(onDone: _onSplashDone),
                                    ),
                                ]);
                              }
                              // الزخارف المختارة في الخلفية فقط
                              // خلف المحتوى: صفحة المصحف البيضاء
                              // تحجبها تمامًا. البلر على طبقتها
                              // وحدها.
                              Widget ornaments = showStars
                                  ? OrnamentOverlay(
                                      color: dark
                                          ? Color.lerp(palette.accent,
                                              Colors.white, 0.35)!
                                          : const Color(0xFF0B6B4F),
                                      opacity:
                                          dark ? custom.ornamentOpacity : 0.35,
                                      style: ornamentStyle,
                                    )
                                  : const SizedBox.expand();
                              if (bgBlur > 0) {
                                ornaments = Transform.scale(
                                  scale: 1.15,
                                  child: ImageFiltered(
                                    imageFilter: ui.ImageFilter.blur(
                                        sigmaX: bgBlur, sigmaY: bgBlur),
                                    child: ornaments,
                                  ),
                                );
                              }
                              final Widget background = Stack(
                                children: [
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topRight,
                                          end: Alignment.bottomLeft,
                                          colors: dark
                                              ? [
                                                  palette.surface,
                                                  palette.bg,
                                                  palette.bg,
                                                  palette.surface,
                                                ]
                                              : const [
                                                  Color(0xFFF4F6F4),
                                                  Color(0xFFF7F5EE),
                                                  Color(0xFFF2F5F7),
                                                ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  // توهّجات Aurora بلوني الثيم خلف
                                  // الزجاج ليلًا، في الخلفية فقط.
                                  if (dark)
                                    Positioned.fill(
                                      child: AuroraBackground(
                                        // توهّج من عائلة لون
                                        // الثيم نفسه فقط، لا
                                        // لون دخيل في التدرج.
                                        accent: palette.outline,
                                        secondary: palette.card,
                                        intensity: 0.55 + custom.glow * 0.6,
                                      ),
                                    ),
                                  Positioned.fill(child: ornaments),
                                ],
                              );
                              return Stack(
                                children: [
                                  // الخلفية كلها (تدرّج وتوهّج
                                  // ونجوم) ثابتة: حدّ إعادة رسم
                                  // يحفظ صورتها فلا تُعاد مع كل
                                  // إطار تمرير أو حركة فوقها.
                                  Positioned.fill(
                                    child: RepaintBoundary(child: background),
                                  ),
                                  scaled,
                                  // شاشة البداية فوق الكل أول
                                  // 3.6 ثانية ثم تبهت وتختفي.
                                  if (!_splashDone)
                                    Positioned.fill(
                                      child:
                                          RattelSplash(onDone: _onSplashDone),
                                    ),
                                ],
                              );
                            },
                          ),
                        );
                      },
                      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                      home: const HomeScreen(),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// ألوان مفاتيح التبديل في الثيمين: نقطة (thumb) ظاهرة بوضوح
/// مفتوحًا ومغلقًا — لا نقطة بلون مسارها أبدًا. مفتوحًا:
/// نقطة بيضاء على الأخضر الغامق نهاريًا، ونقطة غامقة على
/// الأخضر المزرقّ الفاتح ليليًا. مغلقًا: نقطة بيضاء على
/// مسار رمادي متوسط بحدّ أوضح منه، مع علامة ✓/✕ داخلها.
/// (إعدادات التطبيق تفرض نفس الألوان صراحة في
/// VisibleSwitchListTile؛ هذا الثيم لأي مفتاح آخر.)
SwitchThemeData mushafSwitchTheme({required bool dark, DarkPalette? palette}) {
  final activeTrack = dark
      ? (palette?.accent ?? darkPalettes.first.accent)
      : const Color(0xFF0B6B4F);
  final activeThumb =
      dark ? (palette?.bg ?? darkPalettes.first.bg) : Colors.white;
  final inactiveTrack = dark
      ? (palette?.outline ?? darkPalettes.first.outline)
      : const Color(0xFF7A8288);
  const inactiveThumb = Colors.white;
  final inactiveOutline = dark
      ? (palette?.muted ?? darkPalettes.first.muted)
      : const Color(0xFF5F6368);
  return SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? activeThumb : inactiveThumb,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? activeTrack : inactiveTrack,
    ),
    trackOutlineColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? activeTrack : inactiveOutline,
    ),
    thumbIcon: WidgetStateProperty.resolveWith(
      (states) => Icon(
        states.contains(WidgetState.selected) ? Icons.check : Icons.close,
        size: 16,
        color: states.contains(WidgetState.selected)
            ? activeTrack
            : inactiveOutline,
      ),
    ),
  );
}

/// شفافية الشاشة الداخلة أثناء التنقل: تبدأ بعد خروج
/// السابقة تمامًا (0.4) وتكتمل عند 0.65.
double mushafIncomingOpacity(double animationValue) =>
    const Interval(0.4, 0.65, curve: Curves.easeOut)
        .transform(animationValue.clamp(0.0, 1.0));

/// شفافية الشاشة المغطاة أثناء الدخول فوقها: تختفي تمامًا
/// عند 0.4، قبل أن تبدأ الداخلة الظهور — فلا تظهر شاشتان
/// معًا أبدًا في الدخول.
double mushafOutgoingOpacity(double secondaryValue) =>
    1 -
    const Interval(0.0, 0.4, curve: Curves.easeIn)
        .transform(secondaryValue.clamp(0.0, 1.0));

/// شفافية الشاشة الراجعة أثناء خروج ما فوقها: تظهر من أول
/// إطار بالمقدار المكمل لبهتان الخارجة. قبل هذا الإصلاح
/// كانت تبقى مخفية حتى آخر 40٪ من
/// الرجوع ومحجوبة بخلفية الخارجة المعتمة، فتقف الشاشة على
/// خلفية فارغة جزءًا من الثانية ثم تقفز السابقة فجأة —
/// وهو تعثّر خروج الإعدادات في 2.15.0.
double mushafReturningOpacity(double secondaryValue) =>
    Curves.easeOutCubic.transform((1 - secondaryValue).clamp(0.0, 1.0));

/// شفافية الشاشة الخارجة نفسها أثناء الرجوع: تبهت على مدى
/// الرجوع كله (لا منطقة موت في أوله أو آخره).
double mushafExitingOpacity(double animationValue) =>
    1 - Curves.easeOutCubic.transform((1 - animationValue).clamp(0.0, 1.0));

/// انتقال تنقّل بلا تداخل في الدخول وناعم في الخروج:
/// الشاشات شفافة الخلفية (النجوم والتدرج خلف المتصفح
/// كله)، فالانتقال الافتراضي المنزلق كان يُظهر نصّي
/// الشاشتين فوق بعضهما. الدخول كما كان: تختفي المغطاة
/// أولًا ثم تدخل الجديدة بصعود خفيف فوق خلفية معتمة.
/// الخروج عكسه بنفس النعومة: الخارجة (بخلفيتها) تبهت
/// وتهبط قليلًا على مدى الرجوع كله والسابقة تظهر تحتها
/// تدريجيًا في الوقت نفسه، فلا وقفة فارغة ولا قفزة أخيرة.
class MushafPageTransitionsBuilder extends PageTransitionsBuilder {
  const MushafPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[animation, secondaryAnimation]),
      builder: (context, child) {
        final exiting = animation.status == AnimationStatus.reverse;
        final returning = secondaryAnimation.status == AnimationStatus.reverse;
        final double opacity;
        final double rise;
        if (exiting) {
          opacity = mushafExitingOpacity(animation.value);
          rise = opacity;
        } else if (returning) {
          opacity = mushafReturningOpacity(secondaryAnimation.value);
          rise = 1;
        } else {
          opacity = mushafIncomingOpacity(animation.value) *
              mushafOutgoingOpacity(secondaryAnimation.value);
          rise = const Interval(0.4, 0.85, curve: Curves.easeOut)
              .transform(animation.value.clamp(0.0, 1.0));
        }
        final settled = animation.status == AnimationStatus.completed &&
            secondaryAnimation.status == AnimationStatus.dismissed;
        final content = IgnorePointer(
          ignoring: opacity < 0.99,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - rise)),
            child: child,
          ),
        );
        if (settled) return content;
        // خلفية معتمة خلف الشاشة أثناء الانتقال وحده: لا
        // يُرى من خلالها أيّ نص من الشاشة الأخرى في الدخول،
        // وتختفي عند الاستقرار فتعود النجوم/التدرج. في
        // الخروج/الرجوع تبهت الخلفية مع المحتوى (الشفافية
        // على المكدس كله) فتظهر السابقة تدريجيًا لا فجأة؛
        // وفي الدخول تبقى الخلفية معتمة والشفافية على
        // المحتوى وحده كما كان (الدخول ناعم أصلًا).
        final dark = Theme.of(context).brightness == Brightness.dark;
        final background = Positioned.fill(
          child: ColoredBox(
            color: dark
                ? Theme.of(context).colorScheme.surface
                : const Color(0xFFF4F6F4),
          ),
        );
        if (exiting || returning) {
          return Opacity(
            opacity: opacity,
            child: Stack(children: [background, content]),
          );
        }
        return Stack(
          children: [
            background,
            Opacity(opacity: opacity, child: content),
          ],
        );
      },
      child: child,
    );
  }
}

const PageTransitionsTheme mushafPageTransitionsTheme = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.iOS: MushafPageTransitionsBuilder(),
    TargetPlatform.macOS: MushafPageTransitionsBuilder(),
    TargetPlatform.android: MushafPageTransitionsBuilder(),
  },
);

/// الثيم النهاري كما كان: أخضر على رمادي فاتح.
ThemeData _lightTheme([bool newLook = false]) {
  const green = Color(0xFF0B6B4F);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: green,
      primary: green,
      secondary: const Color(0xFF00897B),
    ),
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      backgroundColor: green,
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      // بطاقات نهارية بيضاء ناعمة بحدّ خفيف وظل هادئ؛
      // مع «المظهر الجديد» شبه معتمة فوق التدرج.
      color: newLook ? Colors.white.withValues(alpha: 0.94) : Colors.white,
      elevation: newLook ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.10),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: green.withValues(alpha: 0.16)),
      ),
    ),
    // زر «أكمل القراءة» العائم: زمردي عميق هادئ بنص
    // أبيض، لا نعناعي فاتح كما كان يخرج من لون الحاوية.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: const Color(0xFF0B5C43),
      foregroundColor: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: green.withValues(alpha: 0.55)),
      ),
    ),
    switchTheme: mushafSwitchTheme(dark: false),
    // بلا فقاعة رقم فوق أي مؤشر: كانت تتداخل مع النص فوقها.
    sliderTheme: const SliderThemeData(
      showValueIndicator: ShowValueIndicator.never,
    ),
    pageTransitionsTheme: mushafPageTransitionsTheme,
  );
}

/// الوضع الليلي: رمادي غامق فاخر لواجهة التطبيق فقط — خلفية
/// فحمية، وبطاقات رمادية أفتح قليلًا بحدود هادئة، وتمييز أخضر
/// مزرقّ ناعم. لا يُطبَّق على صفحات المصاحف ولا المتون (صور
/// تُعرض كما هي داخل إطار الواجهة).
ThemeData _darkTheme(DarkPalette palette,
    [ThemeCustom custom = const ThemeCustom(), bool newLook = false]) {
  final bg = palette.bg;
  final surface = palette.surface;
  final card = palette.card;
  final outline = palette.outline;
  final accent = palette.accent;
  final onSurface = palette.onSurface;
  final muted = palette.muted;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    primary: accent,
    secondary: palette.secondary,
    onPrimary: bg,
    surfaceContainerHighest: card,
    surfaceContainer: card,
    surface: surface,
    onSurface: onSurface,
    onSurfaceVariant: muted,
    outline: outline,
    outlineVariant: outline,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      // الأشرطة الفعلية GlassAppBar بتمويه خلفية حقيقي؛
      // هذا احتياط لأي شريط عادي: شفاف بحدّ مضيء.
      backgroundColor: surface.withValues(alpha: 0.30),
      // حدّ سفلي داخلي خافت وحده؛ لا خطوط على حواف
      // الشاشة نفسها (الأشرطة الفعلية GlassAppBar).
      shape: Border(
        bottom:
            BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 0.8),
      ),
      foregroundColor: accent,
      titleTextStyle: TextStyle(
        color: accent,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
      centerTitle: true,
      elevation: custom.glow * 6,
      shadowColor: accent.withValues(alpha: custom.glow * 0.6),
      scrolledUnderElevation: custom.glow * 6,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: bg,
        elevation: custom.glow * 10,
        shadowColor: accent.withValues(alpha: custom.glow * 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: bg,
        elevation: custom.glow * 10,
        shadowColor: accent.withValues(alpha: custom.glow * 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        backgroundColor: Colors.white.withValues(alpha: 0.05),
        side: BorderSide(color: accent.withValues(alpha: 0.75)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent),
    ),
    cardTheme: CardThemeData(
      // البطاقات الفعلية GlassCard بتمويه خلفية حقيقي؛
      // هذا احتياط: صبغة خفيفة وحدّ مضيء.
      color: card.withValues(alpha: 0.30),
      elevation: custom.glow * 12,
      shadowColor: accent.withValues(alpha: 0.25 + custom.glow * 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.30)),
      ),
    ),
    dividerTheme: DividerThemeData(color: Colors.white.withValues(alpha: 0.14)),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface.withValues(alpha: 0.55),
      selectedItemColor: accent,
      unselectedItemColor: muted,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.06),
      hintStyle: TextStyle(color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.20)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card.withValues(alpha: 0.45),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: card.withValues(alpha: 0.55),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: surface.withValues(alpha: 0.35),
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: card.withValues(alpha: 0.78),
      behavior: SnackBarBehavior.floating,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
      ),
      contentTextStyle: TextStyle(color: onSurface),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white.withValues(alpha: 0.08),
      selectedColor: accent.withValues(alpha: 0.28),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
      labelStyle: TextStyle(color: onSurface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    listTileTheme: ListTileThemeData(
      textColor: onSurface,
      iconColor: accent.withValues(alpha: 0.90),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      inactiveTrackColor: outline,
      showValueIndicator: ShowValueIndicator.never,
    ),
    pageTransitionsTheme: mushafPageTransitionsTheme,
    switchTheme: mushafSwitchTheme(dark: true, palette: palette),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent : card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? bg : onSurface,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: outline)),
      ),
    ),
    // زر عائم هادئ فاخر ليلًا: سطح عميق ملوّن بلمسة من
    // لون الثيم ونص وحدّ بلونه، لا كتلة مضيئة صارخة.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      // «أكمل القراءة» بلون الثيم نفسه، لا لون موحد.
      backgroundColor: accent,
      foregroundColor: bg,
      elevation: 6 + custom.glow * 14,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
  );
}
