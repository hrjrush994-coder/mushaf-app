// شاشة بداية رَتِّل (Splash Screen) على طريقة البرامج
// العالمية الـ Premium: لوجو البرنامج الحالي (يتغير مع
// اختيار الأيقونة من الإعدادات) يظهر بنعومة، وتحته
// ﴿وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا﴾ كلمة كلمة، ثم تبهت
// الشاشة كلها وتدخل الرئيسية. كلها بسلاسة واحدة متصلة،
// نجوم هادئة وتوهّج خفيف في الخلفية فقط.

import 'package:flutter/material.dart';

import '../screens/settings_screen.dart';

/// مدة شاشة البداية كاملة حتى اختفائها.
const Duration splashDuration = Duration(milliseconds: 3600);

/// كلمات الآية كما تظهر واحدة واحدة.
const List<String> splashVerseWords = <String>[
  'وَرَتِّلِ',
  'الْقُرْآنَ',
  'تَرْتِيلًا',
];

class RattelSplash extends StatefulWidget {
  const RattelSplash({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<RattelSplash> createState() => _RattelSplashState();
}

class _RattelSplashState extends State<RattelSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: splashDuration,
  );
  String _logoAsset = appIconOptions.first.asset;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    AppIconStore.currentName().then((name) {
      if (!mounted) return;
      final option = appIconOptions.firstWhere(
        (o) => o.nativeName == name,
        orElse: () => appIconOptions.first,
      );
      setState(() => _logoAsset = option.asset);
    });
    _controller.forward().whenComplete(() {
      if (mounted && !_done) {
        _done = true;
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end,
          [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(
        parent: _controller,
        curve: Interval(begin, end, curve: curve),
      );

  @override
  Widget build(BuildContext context) {
    final dark = darkModeNotifier.value;
    final palette = effectiveDarkPalette(
      darkPaletteNotifier.value,
      themeCustomFor(darkPaletteNotifier.value.id),
    );
    final bg = dark ? palette.bg : const Color(0xFF06231A);
    final surface = dark ? palette.surface : const Color(0xFF0A3527);
    final accent = dark ? palette.accent : const Color(0xFFF0C75E);
    final logoIn = _interval(0.02, 0.30);
    final ringIn = _interval(0.10, 0.45);
    final fadeOut = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.86, 1, curve: Curves.easeInOutCubic),
      ),
    );
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Opacity(
          opacity: fadeOut.value,
          child: ColoredBox(
            color: bg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [surface, bg, bg],
                    ),
                  ),
                ),
                // نجوم هادئة وتوهّج خفيف، في الخلفية فقط.
                OrnamentOverlay(
                  color: accent,
                  opacity: 0.55,
                  style: OrnamentStyle.stars,
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // اللوجو داخل حلقة ذهبية رقيقة تتسع
                      // بنعومة، وظل توهّج هادئ حوله.
                      Transform.scale(
                        scale: 0.86 + 0.14 * logoIn.value,
                        child: Opacity(
                          opacity: logoIn.value,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: accent.withValues(
                                    alpha: 0.25 + 0.55 * ringIn.value),
                                width: 1.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(
                                      alpha: 0.28 * ringIn.value),
                                  blurRadius: 42,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                _logoAsset,
                                key: const ValueKey<String>('splash-logo'),
                                width: 118,
                                height: 118,
                                fit: BoxFit.cover,
                                cacheWidth: 354,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Text(
                        'رَتِّل',
                        style: TextStyle(
                          color: accent,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      // الآية كلمة كلمة: كل كلمة تظهر
                      // وتصعد قليلًا بعد سابقتها بنعومة.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          textDirection: TextDirection.rtl,
                          children: [
                            for (var i = 0; i < splashVerseWords.length; i++)
                              _verseWord(i, accent),
                          ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      // خط ذهبي رفيع يتمدد تحت الآية.
                      Container(
                        width: 150 * ringIn.value,
                        height: 1.4,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              accent.withValues(alpha: 0),
                              accent.withValues(alpha: 0.85),
                              accent.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _verseWord(int index, Color accent) {
    final begin = 0.34 + index * 0.16;
    final anim = _interval(begin, begin + 0.20);
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) {
        return Opacity(
          opacity: anim.value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - anim.value)),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Text(
          splashVerseWords[index],
          style: const TextStyle(
            color: Color(0xFFFBF6E9),
            fontSize: 29,
            fontWeight: FontWeight.w600,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}
