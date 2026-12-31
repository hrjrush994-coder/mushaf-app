import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:home_widget/home_widget.dart';

import 'data/books.dart';
import 'data/bookmarks.dart';
import 'data/launch_mode.dart';
import 'screens/home_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/settings_screen.dart';

/// مفتاح التنقل العام: يسمح بفتح قارئ من رابط الودجت حتى بعد
/// تشغيل التطبيق من خارج واجهته.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // حمّل تفضيلات المظهر قبل أول إطار حتى لا يومض الثيم النهاري
  // لحظة عند من فعّل الوضع الليلي.
  UiPrefsStore.load().whenComplete(() {
    runApp(const MushafApp());
    _listenForWidgetTaps();
  });
}

/// يستمع لنقرات الودجت (أثناء التشغيل وعند الإطلاق منه) ويفتح
/// المكان المطلوب: `mushaf://open?book=<id>&page=<n>`.
void _listenForWidgetTaps() {
  unawaited(
    HomeWidget.initiallyLaunchedFromHomeWidget()
        .then(_openWidgetUri)
        .catchError(
          (_) => null,
        ),
  );
  HomeWidget.widgetClicked.listen(_openWidgetUri);
}

void _openWidgetUri(Uri? uri) {
  if (uri == null) return;
  final bookId = uri.queryParameters['book'];
  final page = int.tryParse(uri.queryParameters['page'] ?? '');
  if (bookId == null || page == null) return;
  final book = findBook(bookId);
  if (book == null) return;
  // قد تأتي النقرة قبل اكتمال بناء المتصفح؛ نؤجل قليلًا عند الحاجة.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(book: book, initialPage: page),
      ),
    );
  });
}

class MushafApp extends StatefulWidget {
  const MushafApp({super.key});

  @override
  State<MushafApp> createState() => _MushafAppState();
}

class _MushafAppState extends State<MushafApp> {
  @override
  void initState() {
    super.initState();
    UiPrefsStore.load();
    _maybeOpenLastPosition();
  }

  /// خيار "عند فتح التطبيق = فتح آخر موضع": إن كان مضبوطًا وكان
  /// هناك موضع محفوظ ولم يُفتح التطبيق من نقرة ودجت، يُدفع قارئ
  /// آخر موضع فوق الشاشة الرئيسية بعد أول إطار. نقرة الودجت
  /// (إن وُجدت) تفتح هدفها الخاص في [_listenForWidgetTaps]،
  /// فلا يُفتح موضعان معًا أبدًا.
  Future<void> _maybeOpenLastPosition() async {
    Uri? widgetUri;
    try {
      widgetUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      widgetUri = null;
    }
    if (widgetUri != null) return;
    final mode = await LaunchModeStore.get();
    final last = await BookmarkStore.lastOpened();
    if (!shouldOpenLastPosition(
      mode: mode,
      lastOpened: last,
      widgetDeepLinkPending: false,
    )) {
      return;
    }
    final book = findBook(last!.bookId);
    if (book == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => ReaderScreen(book: book, initialPage: last.page),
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
                      title: 'مصاحف القراءات العشر',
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
                        // حجم خط الواجهة من الإعدادات (مؤشر + رقم،
                        // محفوظ) مضروبًا في مقياس النظام.
                        return ValueListenableBuilder<double>(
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
                                newLook || (dark && custom.ornaments);
                            // الخلفية تُرسم دائمًا لأن Scaffold شفاف.
                            if (!showStars) {
                              return Stack(children: [
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: dark
                                        ? palette.bg
                                        : const Color(0xFFF2F3F5),
                                  ),
                                ),
                                scaled,
                              ]);
                            }
                            // النجوم والتدرج في الخلفية فقط خلف المحتوى:
                            // صفحة المصحف البيضاء المعتمة تحجبها تمامًا،
                            // فلا تظهر إلا على خلفية الواجهة الملونة.
                            // البلر (من الإعدادات، افتراضيه صفر)
                            // على طبقة النجوم وحدها: التدرج يبقى
                            // حادًا، والبطاقات والهيدر والنصوص
                            // فوق الخلفية لا يمسّها شيء. كان بلر
                            // الخلفية كلها + بطاقات شفافة يغسل
                            // الشاشة كلها في النهاري والليلي.
                            Widget ornaments = OrnamentOverlay(
                              color: dark
                                  ? palette.accent
                                  : const Color(0xFF0B6B4F),
                              opacity: dark ? custom.ornamentOpacity : 0.35,
                            );
                            if (bgBlur > 0) {
                              ornaments = Transform.scale(
                                // تكبير طفيف حتى لا تبهت الحواف بالبلر.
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
                                                palette.bg,
                                                palette.surface,
                                                palette.bg,
                                              ]
                                            // نهاري هادئ جدًا: إطفاء
                                            // الليلي لا يقفز لأخضر فاتح.
                                            : const [
                                                Color(0xFFF4F6F4),
                                                Color(0xFFF7F5EE),
                                                Color(0xFFF2F5F7),
                                              ],
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned.fill(child: ornaments),
                              ],
                            );
                            return Stack(
                              children: [
                                Positioned.fill(child: background),
                                scaled,
                              ],
                            );
                          },
                        );
                      },
                      // الوضع الليلي من الإعدادات (dark_mode): رمادي غامق
                      // لواجهة التطبيق فقط؛ صفحات المصاحف والمتون صور كما هي
                      // لا يمسّها الثيم.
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

/// شفافية الشاشة الخارجة/المغطاة: تختفي تمامًا عند 0.4،
/// قبل أن تبدأ الداخلة الظهور — فلا تظهر شاشتان معًا أبدًا
/// (لا في الدخول ولا في الرجوع، لأن المنحنيين متكاملان
/// على القيمة نفسها في الاتجاهين).
double mushafOutgoingOpacity(double secondaryValue) =>
    1 -
    const Interval(0.0, 0.4, curve: Curves.easeIn)
        .transform(secondaryValue.clamp(0.0, 1.0));

/// انتقال تنقّل بلا تداخل: الشاشات شفافة الخلفية (النجوم
/// والتدرج خلف المتصفح كله)، فالانتقال الافتراضي المنزلق
/// كان يُظهر نصّي الشاشتين فوق بعضهما. هنا تختفي الخارجة
/// أولًا ثم تدخل الجديدة بصعود خفيف، والخلفية ثابتة خلفهما.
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
        final opacity = mushafIncomingOpacity(animation.value) *
            mushafOutgoingOpacity(secondaryAnimation.value);
        final rise = const Interval(0.4, 0.85, curve: Curves.easeOut)
            .transform(animation.value.clamp(0.0, 1.0));
        final settled = animation.status == AnimationStatus.completed &&
            secondaryAnimation.status == AnimationStatus.dismissed;
        final content = IgnorePointer(
          ignoring: opacity < 0.99,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - rise)),
              child: child,
            ),
          ),
        );
        if (settled) return content;
        // خلفية معتمة خلف الشاشة أثناء الانتقال وحده: لا
        // يُرى من خلالها أيّ نص من الشاشة الأخرى أبدًا،
        // وتختفي عند الاستقرار فتعود النجوم/التدرج.
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: dark
                    ? Theme.of(context).colorScheme.surface
                    : const Color(0xFFF4F6F4),
              ),
            ),
            content,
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
    cardTheme: newLook
        ? CardThemeData(
            // شبه معتمة: الزجاجي الشفاف كان يغسل النص فوق
            // التدرج؛ الخلفية تبان من حول البطاقة لا من خلالها.
            color: Colors.white.withValues(alpha: 0.94),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: green.withValues(alpha: 0.18)),
            ),
          )
        : null,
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
      backgroundColor: surface,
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
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: bg,
        elevation: custom.glow * 10,
        shadowColor: accent.withValues(alpha: custom.glow * 0.7),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: accent),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent),
    ),
    cardTheme: CardThemeData(
      color: newLook ? card.withValues(alpha: 0.92) : card,
      elevation: custom.glow * 12,
      shadowColor: accent.withValues(alpha: custom.glow * 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(newLook ? 24 : 16),
        side: BorderSide(
            color: newLook ? accent.withValues(alpha: 0.35) : outline),
      ),
    ),
    dividerTheme: DividerThemeData(color: outline),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: accent,
      unselectedItemColor: muted,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      hintStyle: TextStyle(color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: card,
      contentTextStyle: TextStyle(color: onSurface),
    ),
    listTileTheme: ListTileThemeData(
      textColor: onSurface,
      iconColor: muted,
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
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: bg,
      elevation: 6 + custom.glow * 14,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
  );
}
