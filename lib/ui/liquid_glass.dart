// Liquid Glass على طريقة آبل (إعادة بناء 2.15.4): سطح
// شفاف فعلًا يموّه ما خلفه ويشبّع ألوانه ويرفع إضاءته
// (انكسار)، بصبغة خفيفة جدًا حتى يبان ما خلفه، وحافة
// مضيئة متدرجة (specular rim) تلمع أعلى-يمين وتخفت
// أسفل-يسار، ولمعة قطرية ناعمة، وتوهّج داخلي علوي وظل
// داخلي سفلي يعطيان سمك الزجاج. في 2.15.3 كانت أغلب
// الأسطح مجرد لون شفاف بلا تمويه خلفية، والصبغة ثقيلة
// (0.52+) فوق توهّج خافت، فبدت مسطّحة لا زجاجًا.
// يُستعمل في الثيمات الليلية للأشرطة والقوائم والبطاقات
// واللوحات فقط — لا يمسّ صفحة المصحف أبدًا، والزخارف
// تبقى في الخلفية وحدها.
//
// أداء 2.15.5: تمويه الخلفية (BackdropFilter) أغلى ما في
// الواجهة، وكان على كل بطاقة منزلقة بتمويه 26 وتشبيع،
// فتقطّعت الحركة على آيفون 120Hz. الآن التمويه الحقيقي
// (مخفّضًا إلى 16) على الأشرطة والعناصر العائمة فقط،
// والبطاقات المنزلقة زجاج رخيص بلا تمويه: صبغة أعمق
// قليلًا بنفس الحافة واللمعة، فالمظهر نفسه تقريبًا لأن
// ما خلفها تدرّج وتوهّج ثابتان، والتمرير ناعم. الحواف
// الملتصقة بأطراف الشاشة بلا حافة مضيئة (GlassRim) فلا
// خطوط بيضاء مربعة عند أطراف الشاشة، والحافة تبقى على
// الجوانب الداخلية التي يحبها يوسف.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// مصفوفة تشبيع ألوان (saturation) مع رفع إضاءة خفيف
/// لفلتر الخلفية: ترفع حيوية ما خلف الزجاج كما يفعل
/// Liquid Glass في آبل، فلا يبدو رماديًا مغسولًا.
List<double> saturationMatrix(double s, [double brightness = 1.0]) {
  const lumR = 0.2126, lumG = 0.7152, lumB = 0.0722;
  final inv = 1 - s;
  final lift = (brightness - 1) * 255;
  return <double>[
    lumR * inv + s, lumG * inv, lumB * inv, 0, lift, //
    lumR * inv, lumG * inv + s, lumB * inv, 0, lift, //
    lumR * inv, lumG * inv, lumB * inv + s, 0, lift, //
    0, 0, 0, 1, 0,
  ];
}

/// فلتر خلفية الزجاج: تشبيع وإضاءة أولًا ثم تمويه واسع،
/// فيبدو ما خلف السطح ملوّنًا حيًّا منكسرًا لا مغسولًا.
ui.ImageFilter liquidGlassFilter({
  double blur = 16,
  double saturation = 1.45,
  double brightness = 1.05,
}) {
  return ui.ImageFilter.compose(
    outer: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
    inner: ui.ColorFilter.matrix(saturationMatrix(saturation, brightness)),
  );
}

/// أيّ حواف السطح تحمل الحافة المضيئة. الحافة الملتصقة
/// بطرف الشاشة (أعلى الشريط العلوي، أسفل الشريط السفلي،
/// جوانب الدرج واللوحات كاملة العرض) تُترك بلا حافة فلا
/// تظهر خطوط بيضاء مربعة عند أطراف الشاشة، والحافة
/// الداخلية (أسفل الشريط العلوي، جانب الدرج الداخلي،
/// أعلى اللوحة السفلية) تبقى كما يحبها يوسف.
class GlassRim {
  const GlassRim({
    this.top = true,
    this.bottom = true,
    this.left = true,
    this.right = true,
  });

  final bool top;
  final bool bottom;
  final bool left;
  final bool right;

  /// كل الحواف: للبطاقات والعناصر العائمة داخل الشاشة.
  static const GlassRim all = GlassRim();

  /// بلا أي حافة: سطح ملتصق بأطراف الشاشة من كل جهة
  /// (شريط القارئ السفلي خطّه العلوي الأصلي موجود أصلًا).
  static const GlassRim none =
      GlassRim(top: false, bottom: false, left: false, right: false);

  /// الحافة السفلية وحدها: الشريط العلوي الملتصق بأعلى
  /// الشاشة وجوانبها.
  static const GlassRim bottomOnly =
      GlassRim(top: false, left: false, right: false);

  /// الحافة العلوية وحدها: لوحة سفلية كاملة العرض
  /// ملتصقة بأسفل الشاشة وجوانبها، قوساها العلويان
  /// مضيئان وجانباها بلا خط.
  static const GlassRim topOnly =
      GlassRim(bottom: false, left: false, right: false);

  /// الجانب الأيسر وحده: درج يفتح من اليمين (عربي)
  /// فجانبه الداخلي هو الأيسر.
  static const GlassRim leftOnly =
      GlassRim(top: false, bottom: false, right: false);

  /// الجانب الأيمن وحده: درج يفتح من اليسار.
  static const GlassRim rightOnly =
      GlassRim(top: false, bottom: false, left: false);

  @override
  bool operator ==(Object other) =>
      other is GlassRim &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);
}

/// سطح Liquid Glass: صبغة خفيفة متدرجة، حافة specular،
/// لمعة قطرية، توهّج داخلي، وتمويه وتشبيع حقيقيان
/// للخلفية متى كان [backdrop] مفتوحًا (الأشرطة والعناصر
/// العائمة). البطاقات المنزلقة تغلقه وتعمّق صبغتها
/// قليلًا: نفس المظهر تقريبًا بلا كلفة التمويه كل إطار.
/// [tint] لون السطح (من الثيم)، و[accent]/[secondary]
/// لونا اللمعة والحافة. [opacity] صبغة السطح فوق الخلفية
/// — خفيفة (0.24–0.4) مع التمويه حتى يبان الانكسار،
/// وأعمق (نحو 0.62) بدونه حتى تبقى النصوص واضحة.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    required this.tint,
    required this.accent,
    this.secondary,
    this.radius = 0,
    this.borderRadius,
    this.blur = 16,
    this.saturation = 1.45,
    this.opacity = 0.32,
    this.borderOpacity = 0.55,
    this.shadow = true,
    this.shadowStrength = 1,
    this.backdrop = true,
    this.rim = GlassRim.all,
  });

  final Widget child;
  final Color tint;
  final Color accent;
  final Color? secondary;
  final double radius;
  final BorderRadius? borderRadius;
  final double blur;
  final double saturation;

  /// شفافية صبغة السطح فوق الخلفية.
  final double opacity;
  final double borderOpacity;
  final bool shadow;

  /// قوة الظل الخارجي (البطاقات أخف من اللوحات العائمة).
  final double shadowStrength;

  /// تمويه الخلفية الحقيقي. يُغلق للبطاقات المنزلقة
  /// والعناصر شبه المعتمة أصلًا (حبة المفتاح) توفيرًا
  /// لكلفة كل إطار؛ المظهر يبقى زجاجيًا بالصبغة والحافة.
  final bool backdrop;

  /// الحواف التي تحمل الحافة المضيئة (انظر [GlassRim]).
  final GlassRim rim;

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(radius);
    final second = secondary ?? accent;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: 0.15),
              tint.withValues(alpha: opacity * 0.72),
            ),
            tint.withValues(alpha: opacity),
            Color.alphaBlend(
              second.withValues(alpha: 0.20),
              tint.withValues(alpha: (opacity + 0.10).clamp(0.0, 1.0)),
            ),
          ],
          stops: const [0, 0.45, 1],
        ),
      ),
      child: CustomPaint(
        foregroundPainter: _GlassEdgePainter(
          borderRadius: br,
          accent: accent,
          secondary: second,
          borderOpacity: borderOpacity,
          rim: rim,
        ),
        child: child,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.34 * shadowStrength),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                // توهّج اللون الثاني للوحات العائمة وحدها؛
                // ظل ثانٍ على كل بطاقة منزلقة كلفة بلا فائدة.
                if (shadowStrength >= 0.6)
                  BoxShadow(
                    color: accent.withValues(alpha: 0.14 * shadowStrength),
                    blurRadius: 32,
                    offset: const Offset(0, 4),
                  ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: backdrop
            ? BackdropFilter(
                filter: liquidGlassFilter(blur: blur, saturation: saturation),
                child: surface,
              )
            : surface,
      ),
    );
  }
}

/// رسم سمك الزجاج فوق السطح: حافة مضيئة متدرجة على
/// الحواف المختارة وحدها ([GlassRim] — فلا خط أبيض على
/// حافة ملتصقة بطرف الشاشة)، خط specular علوي متى كانت
/// الحافة العلوية داخلية، لمعة قطرية بتدرّج (بلا تمويه
/// قناع غالٍ كل إطار)، توهّج داخلي من الأعلى، وظل داخلي
/// عند الأسفل — كلها داخل حدود السطح نفسه.
class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter({
    required this.borderRadius,
    required this.accent,
    required this.secondary,
    required this.borderOpacity,
    required this.rim,
  });

  final BorderRadius borderRadius;
  final Color accent;
  final Color secondary;
  final double borderOpacity;
  final GlassRim rim;

  /// يرسم حافة واحدة (خطوطها المستقيمة وأقواس زواياها)
  /// على بُعد [inset] من حدود السطح. القوس يُرسم متى
  /// كانت إحدى حافتيه مضيئة، فيكتمل قوس اللوحة السفلية
  /// العلوي وإن كان جانباها بلا خط.
  void _drawRim(Canvas canvas, Size size, Paint paint, double inset) {
    final w = size.width, h = size.height;
    final tl = borderRadius.topLeft.x;
    final tr = borderRadius.topRight.x;
    final br = borderRadius.bottomRight.x;
    final bl = borderRadius.bottomLeft.x;
    if (rim.top) {
      canvas.drawLine(Offset(tl, inset), Offset(w - tr, inset), paint);
    }
    if (rim.bottom) {
      canvas.drawLine(Offset(bl, h - inset), Offset(w - br, h - inset), paint);
    }
    if (rim.left) {
      canvas.drawLine(Offset(inset, tl), Offset(inset, h - bl), paint);
    }
    if (rim.right) {
      canvas.drawLine(Offset(w - inset, tr), Offset(w - inset, h - br), paint);
    }
    void arc(Offset center, double radius, double start) {
      if (radius <= inset) return;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - inset),
        start,
        1.5707963267948966,
        false,
        paint,
      );
    }

    if (rim.top || rim.left) arc(Offset(tl, tl), tl, 3.141592653589793);
    if (rim.top || rim.right) {
      arc(Offset(w - tr, tr), tr, -1.5707963267948966);
    }
    if (rim.bottom || rim.right) arc(Offset(w - br, h - br), br, 0);
    if (rim.bottom || rim.left) {
      arc(Offset(bl, h - bl), bl, 1.5707963267948966);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    canvas.save();
    canvas.clipRRect(rrect);

    // توهّج داخلي علوي: ضوء ينحدر من الحافة العليا.
    // يخفّ كثيرًا متى التصقت الحافة بأعلى الشاشة حتى لا
    // يبدو شريطًا أبيض عند الطرف.
    final topGlow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: rim.top ? 0.12 : 0.05),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 30));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 30), topGlow);

    // لمعة قطرية ناعمة تعبر السطح كالانعكاس على الزجاج:
    // تدرّج أفقي يخفت عند طرفي الشريط بدل تمويه قناع
    // (MaskFilter.blur) كان يُعاد حسابه على كل بطاقة.
    final gloss = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.055),
          Colors.white.withValues(alpha: 0),
        ],
        stops: const [0, 0.5, 1],
      ).createShader(
          Rect.fromLTWH(size.width * -0.04, 0, size.width * 0.56, size.height));
    final band = Path()
      ..moveTo(size.width * 0.18, -20)
      ..lineTo(size.width * 0.52, -20)
      ..lineTo(size.width * 0.30, size.height + 20)
      ..lineTo(size.width * -0.04, size.height + 20)
      ..close();
    // اللمعة القطرية للأسطح العائمة وحدها؛ على الدرج
    // والأشرطة الملتصقة بأطراف الشاشة كانت تبدو خطًا
    // أبيض معووجًا نازلًا على الطرف.
    if (rim == GlassRim.all) canvas.drawPath(band, gloss);

    // ظل داخلي سفلي يعطي السطح سمكًا وعمقًا.
    final bottomShade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0.20),
        ],
      ).createShader(Rect.fromLTWH(0, size.height - 22, size.width, 22));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height - 22, size.width, 22), bottomShade);

    // خط specular على الحافة العلوية يخفت عند الطرفين —
    // للحافة الداخلية وحدها؛ على أعلى الشاشة كان خطًا
    // أبيض مربعًا عند الطرف.
    if (rim.top) {
      final inset = (borderRadius.topLeft.x * 0.55).clamp(0.0, 28.0);
      final spec = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.95),
            accent.withValues(alpha: 0.75),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.38, 0.72, 1],
        ).createShader(Rect.fromLTWH(inset, 0, size.width - inset * 2, 2));
      canvas.drawRect(
          Rect.fromLTWH(inset, 0, size.width - inset * 2, 1.6), spec);
    }

    canvas.restore();

    // الحافة المضيئة المتدرجة على الحواف المختارة: ألمع
    // ما تكون أعلى-يمين (جهة الضوء) وتخفت أسفل-يسار، مع
    // لمسة من اللون الثانوي عند الزاوية المقابلة.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Colors.white.withValues(alpha: borderOpacity + 0.30),
          accent.withValues(alpha: borderOpacity),
          Colors.white.withValues(alpha: borderOpacity * 0.35),
          secondary.withValues(alpha: borderOpacity * 0.8),
        ],
        stops: const [0, 0.35, 0.72, 1],
      ).createShader(rect);
    _drawRim(canvas, size, rimPaint, 0.6);

    // خط داخلي ثانٍ خافت: حافة الزجاج الداخلية، على
    // الحواف نفسها وحدها.
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.14);
    _drawRim(canvas, size, inner, 2.0);
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) =>
      old.borderRadius != borderRadius ||
      old.accent != accent ||
      old.secondary != secondary ||
      old.borderOpacity != borderOpacity ||
      old.rim != rim;
}

/// بطاقة زجاجية ليلًا وبطاقة عادية نهارًا كما كانت.
/// بديل مباشر عن [Card] في الشاشات. ليلًا زجاج رخيص بلا
/// تمويه خلفية (2.15.5): البطاقات تنزلق مع التمرير
/// وتمويه كل واحدة كل إطار كان سبب التقطيع؛ صبغة أعمق
/// قليلًا بنفس الحافة واللمعة تعطي المظهر نفسه تقريبًا
/// فوق خلفية ثابتة، وحدّ إعادة رسم يحفظ صورتها أثناء
/// التمرير. التمويه الحقيقي باقٍ على الأشرطة والعائم.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.margin,
    this.color,
    this.clipBehavior,
    this.radius = 26,
  });

  final Widget child;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Clip? clipBehavior;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.dark) {
      return Card(
        margin: margin,
        color: color,
        clipBehavior: clipBehavior,
        child: child,
      );
    }
    final scheme = theme.colorScheme;
    final tint = color == null
        ? scheme.surface
        : Color.alphaBlend(color!, scheme.surface);
    return Padding(
      padding: margin ?? const EdgeInsets.all(4),
      child: RepaintBoundary(
        child: LiquidGlass(
          tint: tint,
          accent: scheme.primary,
          secondary: scheme.secondary,
          radius: radius,
          opacity: 0.80,
          shadowStrength: 0.38,
          backdrop: false,
          child: Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(radius),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// شريط علوي زجاجي ليلًا: الخلفية (توهّج الثيم والنجوم)
/// تنكسر من خلاله بتمويه وتشبيع حقيقيين، ونهارًا الشريط
/// الأخضر الأصلي كما هو.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    return AppBar(
      title: title,
      leading: leading,
      actions: actions,
      backgroundColor: dark ? Colors.transparent : null,
      foregroundColor: dark ? scheme.primary : null,
      elevation: dark ? 0 : null,
      scrolledUnderElevation: dark ? 0 : null,
      shape: dark ? const Border() : null,
      flexibleSpace: dark
          ? LiquidGlass(
              tint: scheme.surface,
              accent: scheme.primary,
              secondary: scheme.secondary,
              radius: 0,
              opacity: 0.26,
              shadow: false,
              // ملتصق بأعلى الشاشة وجوانبها: الحافة
              // المضيئة على جانبه الداخلي (الأسفل) وحدها،
              // فلا خطوط بيضاء مربعة عند أطراف الشاشة.
              rim: GlassRim.bottomOnly,
              child: const SizedBox.expand(),
            )
          : null,
    );
  }
}

/// حوار زجاجي ليلًا (لوحة عائمة بتمويه خلفية) وحوار عادي
/// نهارًا. بديل مباشر عن [AlertDialog].
class GlassAlertDialog extends StatelessWidget {
  const GlassAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.dark) {
      return AlertDialog(title: title, content: content, actions: actions);
    }
    final scheme = theme.colorScheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: LiquidGlass(
        tint: scheme.surface,
        accent: scheme.primary,
        secondary: scheme.secondary,
        radius: 28,
        opacity: 0.38,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                DefaultTextStyle(
                  style: theme.textTheme.titleLarge!
                      .copyWith(color: scheme.onSurface),
                  child: title!,
                ),
              if (content != null) ...[
                const SizedBox(height: 16),
                DefaultTextStyle(
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: scheme.onSurfaceVariant),
                  child: content!,
                ),
              ],
              if (actions != null && actions!.isNotEmpty) ...[
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: actions!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// توهّجات Aurora خلفية الثيم الليلي: بقع ضوء مشبعة بلوني
/// الثيم ولون ثالث مشتق منهما، وأشرطة ضوء مائلة، وتعتيم
/// حواف (vignette) — تنكسر كلها من خلال الزجاج فوقها فتظهر
/// حركتها في الأسطح. في الخلفية فقط، خلف المحتوى كله، فلا
/// تصل لصفحة المصحف أبدًا.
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
    // حدّ إعادة رسم: التوهّجات ثابتة، فتُحفظ صورتها ولا
    // تُعاد تدرّجاتها الشعاعية كاملة الشاشة مع كل إطار
    // تمرير أو حركة فوقها.
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AuroraPainter(
            accent: accent,
            secondary: secondary,
            intensity: intensity,
          ),
          size: Size.infinite,
        ),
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
          color.withValues(alpha: (alpha * intensity).clamp(0.0, 1.0)),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 1],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  /// شريط ضوء مائل ممتد (كشفق يمر خلف الزجاج).
  void _ribbon(Canvas canvas, Size size, double y, double angle, Color color,
      double alpha) {
    canvas.save();
    canvas.translate(size.width / 2, size.height * y);
    canvas.rotate(angle);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 1.7,
      height: size.height * 0.16,
    );
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: (alpha * intensity).clamp(0.0, 1.0)),
          color.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawOval(rect, paint);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final tertiary = Color.lerp(accent, secondary, 0.5)!;
    // بقع مشبعة قوية: هي ما ينكسر في الزجاج فيُرى أثره.
    _orb(canvas, Offset(w * 0.95, h * 0.0), w * 0.80, accent, 0.16);
    _orb(canvas, Offset(w * 0.0, h * 0.34), w * 0.85, secondary, 0.20);
    _orb(canvas, Offset(w * 0.85, h * 0.72), w * 0.85, tertiary, 0.15);
    _orb(canvas, Offset(w * 0.08, h * 1.02), w * 0.85, accent, 0.06);
    _orb(canvas, Offset(w * 0.55, h * 0.48), w * 0.62, secondary, 0.08);
    // أشرطة شفق مائلة.
    _ribbon(canvas, size, 0.20, -0.42, accent, 0.06);
    _ribbon(canvas, size, 0.62, -0.42, secondary, 0.05);
    _ribbon(canvas, size, 0.90, -0.42, tertiary, 0.04);
    // تعتيم حواف يركّز الضوء في الوسط كإضاءة مسرح.
    final vignette = Paint()
      ..shader = RadialGradient(
        radius: 1.15,
        colors: [
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0.28),
        ],
        stops: const [0.55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignette);
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.accent != accent ||
      old.secondary != secondary ||
      old.intensity != intensity;
}
