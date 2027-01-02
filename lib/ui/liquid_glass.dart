// Liquid Glass على طريقة آبل: سطح شفاف يموّه ما خلفه
// ويشبّع ألوانه (انكسار)، مع لمعة حافة علوية (specular)
// وحدّ مضيء متدرج وظل ناعم. يُستعمل في الثيمات الليلية
// للأشرطة والقوائم والبطاقات العائمة فقط — لا يمسّ صفحة
// المصحف أبدًا، والزخارف تبقى في الخلفية وحدها.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// مصفوفة تشبيع ألوان (saturation) لفلتر الخلفية: ترفع
/// حيوية ما خلف الزجاج كما يفعل Liquid Glass في آبل.
List<double> saturationMatrix(double s) {
  const lumR = 0.2126, lumG = 0.7152, lumB = 0.0722;
  final inv = 1 - s;
  return <double>[
    lumR * inv + s, lumG * inv, lumB * inv, 0, 0, //
    lumR * inv, lumG * inv + s, lumB * inv, 0, 0, //
    lumR * inv, lumG * inv, lumB * inv + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// فلتر خلفية الزجاج: تشبيع أولًا ثم تمويه، فيبدو ما خلف
/// السطح ملوّنًا حيًّا لا رماديًا مغسولًا.
ui.ImageFilter liquidGlassFilter({double blur = 22, double saturation = 1.45}) {
  return ui.ImageFilter.compose(
    outer: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
    inner: ui.ColorFilter.matrix(saturationMatrix(saturation)),
  );
}

/// سطح Liquid Glass: تمويه وتشبيع للخلفية، تدرّج صبغة
/// شفاف، لمعة على الحافة العلوية، وحدّ مضيء. [tint] لون
/// السطح (من الثيم)، و[accent] لون اللمعة والحدّ.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    required this.tint,
    required this.accent,
    this.radius = 0,
    this.blur = 22,
    this.opacity = 0.52,
    this.borderOpacity = 0.38,
    this.shadow = true,
  });

  final Widget child;
  final Color tint;
  final Color accent;
  final double radius;
  final double blur;

  /// شفافية صبغة السطح فوق الخلفية المموّهة.
  final double opacity;
  final double borderOpacity;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: accent.withValues(alpha: 0.14),
                  blurRadius: 34,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: liquidGlassFilter(blur: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color.alphaBlend(
                    Colors.white.withValues(alpha: 0.16),
                    tint.withValues(alpha: opacity),
                  ),
                  tint.withValues(alpha: opacity),
                  Color.alphaBlend(
                    accent.withValues(alpha: 0.10),
                    tint.withValues(alpha: (opacity + 0.14).clamp(0.0, 1.0)),
                  ),
                ],
                stops: const [0, 0.45, 1],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: borderOpacity),
                width: 0.8,
              ),
            ),
            child: Stack(
              children: [
                // لمعة الحافة العلوية: خط ضوء يخفت عند الطرفين.
                Positioned(
                  top: 0,
                  left: radius * 0.6,
                  right: radius * 0.6,
                  height: 1.4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: 0.75),
                          accent.withValues(alpha: 0.55),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.35, 0.7, 1],
                      ),
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// توهّجات Aurora خلفية الثيم الليلي: بقع ضوء ناعمة بلوني
/// الثيم (الأساسي والثانوي) تنكسر من خلال الزجاج فوقها.
/// في الخلفية فقط، خلف المحتوى كله، فلا تصل لصفحة المصحف.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({
    super.key,
    required this.accent,
    required this.secondary,
    this.intensity = 1,
  });

  final Color accent;
  final Color secondary;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _AuroraPainter(
          accent: accent,
          secondary: secondary,
          intensity: intensity,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter({
    required this.accent,
    required this.secondary,
    required this.intensity,
  });

  final Color accent;
  final Color secondary;
  final double intensity;

  void _orb(
      Canvas canvas, Offset center, double radius, Color color, double alpha) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha * intensity),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    _orb(canvas, Offset(w * 0.88, h * 0.06), w * 0.85, accent, 0.34);
    _orb(canvas, Offset(w * 0.05, h * 0.38), w * 0.7, secondary, 0.26);
    _orb(canvas, Offset(w * 0.75, h * 0.92), w * 0.9, accent, 0.22);
    _orb(canvas, Offset(w * 0.2, h * 1.02), w * 0.65, secondary, 0.18);
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.accent != accent ||
      old.secondary != secondary ||
      old.intensity != intensity;
}
