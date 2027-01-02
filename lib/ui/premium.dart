// تفاعلات النسخة التجريبية الفاخرة: ضغطة تنكمش بنعومة مع
// اهتزاز خفيف، دخول متدرج للعناصر، مفتاح سفلي بحبة منزلقة،
// وانتقال منزلق بين الصفحات بلا تداخل نصوص.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'liquid_glass.dart';

/// منحنى فاخر ناعم: انطلاق سريع ثم استقرار طويل هادئ
/// بلا أي تجاوز للهدف (لا ارتداد يصطدم بحافة أبدًا).
const Curve premiumCurve = Cubic(0.22, 1, 0.36, 1);

/// نابض الحبة المنزلقة: فيزياء نابض حقيقية بتخميد شبه
/// كامل (0.98) فتستقر بسلاسة ولا تتجاوز موضعها إلا
/// بجزء من البكسل يمتصه هامش الحبة الداخلي. سبب «المربع/
/// النتوء» في 2.15.3: منحنى easeOutBack يتجاوز الهدف
/// بنحو 10٪ من المسافة، والحبة تملأ خليتها حتى حافة
/// المسار، فكان التجاوز يدفعها خارج المسار فيقصّها
/// إطار الزجاج المستدير فتبدو مسطّحة مربعة لحظة ثم ترتد.
final SpringDescription pillSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 210,
  ratio: 0.98,
);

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
        duration: const Duration(milliseconds: 160),
        curve: premiumCurve,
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

/// مفتاح سفلي بحبة (pill) زجاجية تنزلق بنابض فيزيائي
/// حقيقي بين خيارين، وتمتد قليلًا مع سرعتها كالسائل
/// (liquid stretch) ثم تستقر بلا تجاوز ولا اصطدام بحافة:
/// الحبة أصغر من خليتها بهامش داخلي يمتص أي بقية تجاوز،
/// والتخميد شبه كامل فلا ارتداد أصلًا. الأيقونة والنص
/// يتلوّنان ويكبران تدريجيًا مع موضع الحبة نفسه لا بقفزة.
/// الخيار الأول على اليمين (اتجاه عربي).
class AnimatedPillSwitch extends StatefulWidget {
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
  State<AnimatedPillSwitch> createState() => _AnimatedPillSwitchState();
}

class _AnimatedPillSwitchState extends State<AnimatedPillSwitch>
    with SingleTickerProviderStateMixin {
  /// موضع الحبة بوحدة الخلية (0 = الأول يمينًا).
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );

  @override
  void didUpdateWidget(AnimatedPillSwitch old) {
    super.didUpdateWidget(old);
    if (widget.index != old.index) {
      _controller.animateWith(
        SpringSimulation(
          pillSpring,
          _controller.value,
          widget.index.toDouble(),
          _controller.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final selectedFg = scheme.onPrimary;
    final unselectedFg = dark ? scheme.onSurfaceVariant : Colors.black54;

    final track = Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? Colors.transparent : Colors.white,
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
          final cellWidth = constraints.maxWidth / widget.options.length;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final position = _controller.value;
              // امتداد سائل مع السرعة، يختفي عند الاستقرار
              // فلا يمسّ الحافة أبدًا.
              final double stretch =
                  1 + math.min(_controller.velocity.abs() * 0.022, 0.045);
              // هامش داخلي حول الحبة داخل خليتها: لا تلامس
              // حافة المسار في أي لحظة من الحركة.
              const inset = 3.0;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    key: const ValueKey<String>('pill-indicator'),
                    // في الاتجاه العربي الخيار الأول يمينًا:
                    // الحبة تبدأ من اليمين وتنزلق لليسار.
                    right: position * cellWidth + inset,
                    top: 2,
                    bottom: 2,
                    width: cellWidth - inset * 2,
                    child: Transform.scale(
                      scaleX: stretch,
                      // الحبة شبه معتمة أصلًا (0.80–0.92)
                      // فتمويه خلفيتها لا يُرى ويُعاد كل
                      // إطار من النابض: زجاج رخيص بلا تمويه
                      // وحدّ إعادة رسم، والمسار وحده يموّه.
                      child: RepaintBoundary(
                        child: LiquidGlass(
                          tint: scheme.primary,
                          accent: Colors.white,
                          secondary: scheme.secondary,
                          radius: 24,
                          opacity: dark ? 0.80 : 0.92,
                          borderOpacity: 0.65,
                          shadowStrength: 0.5,
                          backdrop: false,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < widget.options.length; i++)
                        Expanded(
                          child: _option(context, i,
                              position: position,
                              selectedFg: selectedFg,
                              unselectedFg: unselectedFg),
                        ),
                    ],
                  ),
                ],
              );
            },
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
              secondary: scheme.secondary,
              radius: 32,
              opacity: 0.24,
              shadowStrength: 0.65,
              child: track,
            )
          : track,
    );
  }

  Widget _option(
    BuildContext context,
    int i, {
    required double position,
    required Color selectedFg,
    required Color unselectedFg,
  }) {
    // قرب الحبة من هذا الخيار (1 = فوقه تمامًا): اللون
    // والحجم والثقل يتبعونه إطارًا بإطار.
    final selectedness = (1 - (position - i).abs()).clamp(0.0, 1.0).toDouble();
    final fg = Color.lerp(unselectedFg, selectedFg, selectedness)!;
    return Semantics(
      button: true,
      selected: i == widget.index,
      label: widget.options[i].label,
      child: PressScale(
        pressedScale: 0.96,
        onTap: () => widget.onChanged(i),
        child: SizedBox(
          height: 52,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: 1 + 0.16 * selectedness,
                child: Icon(widget.options[i].icon, size: 22, color: fg),
              ),
              const SizedBox(height: 2),
              Text(
                widget.options[i].label,
                style: TextStyle(
                  fontSize: 13 + 0.5 * selectedness,
                  fontWeight: FontWeight.lerp(
                      FontWeight.w400, FontWeight.w700, selectedness),
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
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
      duration: const Duration(milliseconds: 380),
      curve: premiumCurve,
      child: Icon(Icons.keyboard_arrow_down, color: color),
    );
  }
}
