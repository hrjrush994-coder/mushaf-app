// تفاعلات النسخة التجريبية الفاخرة: ضغطة تنكمش بنعومة مع
// اهتزاز خفيف، دخول متدرج للعناصر، مفتاح سفلي بحبة منزلقة،
// وانتقال منزلق بين الصفحات بلا تداخل نصوص.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'liquid_glass.dart';

/// منحنى «نابض» ناعم: سريع في البداية ويستقر بلا قفز.
const Curve premiumCurve = Curves.easeOutCubic;

/// بطاقة/زر ينكمش قليلًا عند اللمس (scale) مع اهتزاز خفيف،
/// ثم يعود بنابض. المحتوى نفسه لا يستقبل اللمس؛ [onTap] هنا.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapUp: widget.onTap == null ? null : (_) => _set(false),
      onTapCancel: widget.onTap == null ? null : () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// دخول متدرج: كل عنصر يظهر (fade) ويصعد قليلًا بعد سابقه
/// بفارق صغير، فيبدو التوسّع/القائمة حيًّا لا قفزة واحدة.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.step = const Duration(milliseconds: 70),
  });

  final int index;
  final Widget child;
  final Duration step;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.08),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: premiumCurve));

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.step * widget.index, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// خيار واحد في المفتاح السفلي المنزلق.
class PillOption {
  const PillOption({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// مفتاح سفلي بحبة (pill) تنزلق بنابض بين خيارين، والأيقونة
/// المختارة تكبر قليلًا والنص يثقل. الخيار الأول على اليمين
/// (اتجاه عربي).
class AnimatedPillSwitch extends StatelessWidget {
  const AnimatedPillSwitch({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });

  final List<PillOption> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final trackColor = dark ? scheme.surface : Colors.white;
    final pillColor = scheme.primary;
    final selectedFg = scheme.onPrimary;
    final unselectedFg = dark ? scheme.onSurfaceVariant : Colors.black54;

    final track = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: dark ? Colors.transparent : trackColor,
        borderRadius: BorderRadius.circular(32),
        border: dark ? null : Border.all(color: scheme.outlineVariant),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cellWidth = constraints.maxWidth / options.length;
          // في الاتجاه العربي الخيار الأول يمينًا: الحبة تبدأ
          // من اليمين وتنزلق لليسار عند اختيار الثاني.
          final pillRight = index * cellWidth;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 480),
                curve: Curves.easeOutBack,
                right: pillRight,
                top: 0,
                bottom: 0,
                width: cellWidth,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color.alphaBlend(
                            Colors.white.withValues(alpha: dark ? 0.35 : 0.18),
                            pillColor),
                        pillColor,
                        Color.alphaBlend(
                            scheme.secondary.withValues(alpha: 0.35),
                            pillColor),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: dark ? 0.55 : 0.25),
                      width: 0.8,
                    ),
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: pillColor.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < options.length; i++)
                    Expanded(
                      child: PressScale(
                        pressedScale: 0.94,
                        onTap: () => onChanged(i),
                        child: SizedBox(
                          height: 52,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: i == index ? 1.18 : 1.0,
                                duration: const Duration(milliseconds: 320),
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  options[i].icon,
                                  size: 22,
                                  color: i == index ? selectedFg : unselectedFg,
                                ),
                              ),
                              const SizedBox(height: 2),
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 260),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: i == index
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: i == index ? selectedFg : unselectedFg,
                                ),
                                child: Text(options[i].label),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: dark
          ? LiquidGlass(
              tint: scheme.surface,
              accent: scheme.primary,
              radius: 32,
              opacity: 0.45,
              child: track,
            )
          : track,
    );
  }
}

/// تقدّم الخروج (0 = مستقر، 1 = خرج تمامًا): يتحرك من أول
/// إطار (easeOut كالدخول) ويستقر بنعومة، والشاشة الراجعة
/// تظهر بالمقدار المكمل نفسه فلا وقفة فارغة. سبب تعثّر
/// خروج الإعدادات في 2.15.0: المحتوى يختفي سريعًا فوق
/// خلفية معتمة تحجب الشاشة السابقة حتى نهاية الرجوع،
/// والسابقة نفسها مخفية حتى آخر 40٪، فتقف الشاشة على
/// خلفية فارغة جزءًا من الثانية ثم تقفز السابقة فجأة.
double premiumExitProgress(double animationValue) =>
    Curves.easeOutCubic.transform((1 - animationValue).clamp(0.0, 1.0));

/// انتقال صفحة منزلق فاخر (لأقسام الإعدادات وتفاصيل الرواية):
/// انزلاق خفيف من جهة القراءة + ظهور تدريجي، وخلفية معتمة
/// أثناء الدخول وحده فلا تتداخل نصوص الشاشتين أبدًا
/// (درس 2.14.1)، ثم تختفي عند الاستقرار فتعود خلفية النجوم.
/// الخروج بنفس مدة الدخول ونعومته: الخلفية والمحتوى يبهتان
/// معًا فوق الشاشة السابقة وهي تظهر تدريجيًا في الوقت نفسه
/// (انظر MushafPageTransitionsBuilder)، فلا خلفية فارغة ولا
/// قفزة في النهاية.
class PremiumRoute<T> extends PageRouteBuilder<T> {
  PremiumRoute({required WidgetBuilder builder})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionDuration: const Duration(milliseconds: 440),
          reverseTransitionDuration: const Duration(milliseconds: 440),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            // AnimatedBuilder ضروري: transitionsBuilder لا
            // يُستدعى كل إطار، فبدونه تُحسب شفافية الخروج
            // مرة واحدة عند قيمتها الأولى وتبقى ثابتة.
            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, child) {
                final dark = Theme.of(context).brightness == Brightness.dark;
                final background = Positioned.fill(
                  child: ColoredBox(
                    color: dark
                        ? Theme.of(context).colorScheme.surface
                        : const Color(0xFFF4F6F4),
                  ),
                );
                if (animation.status == AnimationStatus.reverse) {
                  // الخروج: بهتان وانزلاق للخلفية والمحتوى معًا
                  // من أول إطار، والشاشة السابقة تظهر تحتهما
                  // تدريجيًا — حركة متصلة من أول إطار لآخره.
                  final exit = premiumExitProgress(animation.value);
                  return Opacity(
                    opacity: 1 - exit,
                    child: Transform.translate(
                      // اتجاه عربي: تخرج عائدةً لجهة اليسار.
                      offset: Offset(
                          -0.14 * MediaQuery.sizeOf(context).width * exit, 0),
                      child: Stack(children: [background, child!]),
                    ),
                  );
                }
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: premiumCurve,
                  reverseCurve: Curves.easeInCubic,
                );
                final slide = Tween<Offset>(
                  // اتجاه عربي: الصفحة الجديدة تدخل من اليسار.
                  begin: const Offset(-0.14, 0),
                  end: Offset.zero,
                ).animate(curved);
                final content = FadeTransition(
                  opacity: curved,
                  child: SlideTransition(position: slide, child: child),
                );
                if (animation.status == AnimationStatus.completed) {
                  return content;
                }
                return Stack(children: [background, content]);
              },
            );
          },
        );
}

/// سهم يدور بنعومة عند التوسّع/الطي.
class RotatingChevron extends StatelessWidget {
  const RotatingChevron({super.key, required this.expanded, this.color});

  final bool expanded;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: expanded ? 0.5 : 0,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutBack,
      child: Icon(Icons.keyboard_arrow_down, color: color),
    );
  }
}
