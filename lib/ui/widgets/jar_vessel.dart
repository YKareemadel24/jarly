/// The signature animated jar graphic: glass silhouette with wood lid,
/// spring fill, finite arrival slosh with rising bubbles, coin-drop deposit
/// effect, etched milestone ticks (highlighted when crossed), dark-mode glow,
/// and a sealed-lid completion badge.
///
/// Animations are finite (so tests and battery life settle cleanly) and honor
/// reduced-motion.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/hex_color.dart';
import '../../core/jar_icon.dart';
import '../../core/theme/palette.dart';

enum JarVesselSize { small, medium, large }

class _VesselMetrics {
  const _VesselMetrics(this.width, this.height, this.icon, this.label);
  final double width;
  final double height;
  final double icon;
  final double label;
}

_VesselMetrics _metricsFor(JarVesselSize size) => switch (size) {
  JarVesselSize.small => const _VesselMetrics(74, 88, 24, 10),
  JarVesselSize.medium => const _VesselMetrics(104, 126, 33, 11),
  JarVesselSize.large => const _VesselMetrics(164, 198, 49, 13),
};

const List<int> _tickLevels = [25, 50, 75];

class JarVessel extends StatefulWidget {
  const JarVessel({
    super.key,
    required this.accent,
    required this.icon,
    required this.progress,
    this.size = JarVesselSize.medium,
    this.label,
    this.coinDropKey = 0,
    this.showMilestones = true,
  });

  final String accent;
  final String icon;
  final num progress;
  final JarVesselSize size;
  final String? label;

  /// Goal jars show 25/50/75 ticks and a completion badge; habit jars fill to
  /// their current-period progress without a finish line.
  final bool showMilestones;

  /// Increment to replay the coin-drop deposit effect.
  final int coinDropKey;

  @override
  State<JarVessel> createState() => _JarVesselState();
}

class _JarVesselState extends State<JarVessel> with TickerProviderStateMixin {
  late AnimationController _fillController;
  late AnimationController _coinController;
  late AnimationController _sloshController;
  bool _didStartArrival = false;

  @override
  void initState() {
    super.initState();
    final metrics = _metricsFor(widget.size);
    final fillTarget = metrics.height * _clampedFill / 100;
    _fillController = AnimationController.unbounded(vsync: this)
      ..value = fillTarget;
    _coinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    _sloshController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didStartArrival) {
      _didStartArrival = true;
      final reduceMotion =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!reduceMotion && _clampedFill > 0) {
        _sloshController.forward(from: 0);
      }
    }
  }

  double get _clampedFill =>
      widget.progress.toDouble().clamp(0, 100).toDouble();

  @override
  void didUpdateWidget(JarVessel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final metrics = _metricsFor(widget.size);
    final target = metrics.height * _clampedFill / 100;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (oldWidget.progress != widget.progress ||
        oldWidget.size != widget.size) {
      final from = _fillController.value;
      if (reduceMotion) {
        _fillController.value = target;
      } else {
        _fillController
          ..reset()
          ..animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 105, damping: 20),
              from,
              target,
              0,
            ),
          );
      }
    }
    if (widget.progress > oldWidget.progress && !reduceMotion) {
      _sloshController.forward(from: 0);
    }
    if (widget.coinDropKey > oldWidget.coinDropKey &&
        widget.coinDropKey > 0 &&
        !reduceMotion) {
      _coinController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fillController.dispose();
    _coinController.dispose();
    _sloshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metricsFor(widget.size);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final accent = widget.accent;
    final fill = _clampedFill;
    final complete = widget.showMilestones && fill >= 100;
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final palette = Palette.of(Theme.brightnessOf(context));

    Widget coinLayer() {
      return Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: AnimatedBuilder(
          animation: _coinController,
          builder: (context, _) {
            final t = _coinController.value;
            // Fall: -36 -> 30% height over 430ms with easeIn quad; then a
            // spring settle up to 24% (approximated with easeOutBack).
            const fallEnd = 430 / 760;
            final y = t < fallEnd
                ? _lerpEase(
                    -36,
                    metrics.height * 0.3,
                    t / fallEnd,
                    Curves.easeInQuad,
                  )
                : _lerpEase(
                    metrics.height * 0.3,
                    metrics.height * 0.24,
                    ((t - fallEnd) / (1 - fallEnd)).clamp(0.0, 1.0),
                    Curves.easeOutBack,
                  );
            final opacity = t < 70 / 760
                ? t / (70 / 760)
                : t < 480 / 760
                ? 1.0
                : 1.0 - ((t - 480 / 760) / (260 / 760)).clamp(0.0, 1.0);
            final coinSize = metrics.icon * 0.52;
            return Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, y),
                child: Center(
                  child: Container(
                    width: coinSize,
                    height: coinSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFE8BE5F),
                      border: Border.all(
                        color: const Color(0xFFB8860B),
                        width: 1.5,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x334A3324),
                          blurRadius: 3,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    Widget body() {
      return Positioned(
        bottom: 0,
        left: 0,
        child: Container(
          width: metrics.width,
          height: metrics.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: hexAlpha(accent, '10'),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(27),
              topRight: Radius.circular(27),
              bottomLeft: Radius.circular(35),
              bottomRight: Radius.circular(35),
            ),
            border: Border.all(color: hexAlpha(accent, '9B'), width: 1.5),
            boxShadow: [
              const BoxShadow(
                color: Color(0x294A3324),
                blurRadius: 12,
                offset: Offset(0, 9),
              ),
              if (isDark)
                BoxShadow(
                  color: parseHex(accent).withAlpha(0x55),
                  blurRadius: 22,
                ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(25.5),
                    bottom: Radius.circular(33.5),
                  ),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _fillController,
                      _sloshController,
                    ]),
                    builder: (context, _) {
                      final springRipple = reduceMotion
                          ? 0.0
                          : (_fillController.value -
                                    metrics.height * fill / 100)
                                .abs()
                                .clamp(0.0, 3.0);
                      final t = _sloshController.value;
                      final sloshRipple =
                          reduceMotion || !_sloshController.isAnimating
                          ? 0.0
                          : (2.5 * math.sin(t * math.pi * 3) * (1 - t))
                                .abs()
                                .clamp(0.0, 3.0);
                      return CustomPaint(
                        painter: _LiquidPainter(
                          fraction: _fillController.value / metrics.height,
                          ripple: math.max(springRipple, sloshRipple),
                          color: hexAlpha(accent, 'A8'),
                          bubbleProgress:
                              !reduceMotion && _sloshController.isAnimating
                              ? t
                              : -1,
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Reflection
              Positioned(
                top: metrics.height * 0.16,
                left: metrics.width * 0.15,
                width: metrics.width * 0.13,
                height: metrics.height * 0.35,
                child: Transform.rotate(
                  angle: -12 * 3.141592653589793 / 180,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0x78FFFFFF),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
              // Milestone ticks
              if (widget.showMilestones)
                for (final level in _tickLevels)
                  Positioned(
                    bottom: metrics.height * level / 100,
                    left: metrics.width * 0.58,
                    right: metrics.width * 0.10,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 1.5,
                            decoration: BoxDecoration(
                              color: fill >= level
                                  ? (isDark
                                        ? const Color(0xB3FFFFFF)
                                        : const Color(0x8C2C231D))
                                  : (isDark
                                        ? const Color(0x40FFFFFF)
                                        : const Color(0x432C231D)),
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                        if (widget.size == JarVesselSize.large) ...[
                          const SizedBox(width: 3),
                          Text(
                            '$level',
                            style: TextStyle(
                              color: fill >= level
                                  ? (isDark
                                        ? const Color(0xD9FFFFFF)
                                        : const Color(0xB32C231D))
                                  : (isDark
                                        ? const Color(0x73FFFFFF)
                                        : const Color(0x7A2C231D)),
                              fontSize: 7,
                              fontWeight: FontWeight.w800,
                              fontFamily: null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              // Completion badge
              if (complete)
                Positioned(
                  top: metrics.height * 0.14,
                  right: -6,
                  child: Container(
                    width: switch (widget.size) {
                      JarVesselSize.large => 32.0,
                      JarVesselSize.medium => 27.0,
                      JarVesselSize.small => 23.0,
                    },
                    height: switch (widget.size) {
                      JarVesselSize.large => 32.0,
                      JarVesselSize.medium => 27.0,
                      JarVesselSize.small => 23.0,
                    },
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFFFFDF9),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x384A3324),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.verified,
                      size: switch (widget.size) {
                        JarVesselSize.large => 20.0,
                        JarVesselSize.medium => 17.0,
                        JarVesselSize.small => 14.0,
                      },
                      color: parseHex(accent),
                    ),
                  ),
                ),
              // Label pill
              if (widget.label != null)
                Positioned(
                  bottom: 9,
                  left: metrics.width * 0.06,
                  right: metrics.width * 0.06,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x61201B18),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        widget.label!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xF5FFFDF9),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.35,
                          fontSize: metrics.label,
                          fontFamily: null,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final neck = Positioned(
      top: 7,
      left: metrics.width * 0.19,
      child: Container(
        width: metrics.width * 0.62,
        height: 17,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
          border: Border(
            top: BorderSide(color: hexAlpha(accent, 'A8')),
            left: BorderSide(color: hexAlpha(accent, 'A8')),
            right: BorderSide(color: hexAlpha(accent, 'A8')),
          ),
        ),
      ),
    );

    final lid = Positioned(
      top: 0,
      left: complete ? metrics.width * 0.14 : metrics.width * 0.24,
      child: Container(
        width: metrics.width * (complete ? 0.72 : 0.52),
        height: complete ? 11 : 9,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF8A6F45), Color(0xFF5F4A2B)]
                : const [Color(0xFFD8C39A), Color(0xFFB99A68)],
          ),
          borderRadius: BorderRadius.circular(complete ? 6 : 5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x24000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      image: true,
      label: widget.label,
      child: SizedBox(
        width: metrics.width,
        height: metrics.height + 12,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            if (!reduceMotion || widget.coinDropKey > 0) coinLayer(),
            neck,
            lid,
            body(),
            Positioned(
              top: 4,
              left: 1,
              child: ExcludeSemantics(
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.surface,
                    border: Border.all(color: palette.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x243B2D24),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: switch (jarIconRender(widget.icon)) {
                    JarIconFont(:final icon) => Icon(
                      icon,
                      size: 15,
                      color: palette.foreground,
                    ),
                    JarIconText(:final text) => Text(
                      text,
                      style: TextStyle(fontSize: 14, color: palette.foreground),
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidPainter extends CustomPainter {
  const _LiquidPainter({
    required this.fraction,
    required this.ripple,
    required this.color,
    this.bubbleProgress = -1,
  });

  final double fraction;
  final double ripple;
  final Color color;

  /// Finite arrival/deposit bubble phase in `0..1`; negative hides bubbles.
  final double bubbleProgress;

  static const List<double> _bubbleX = [0.2, 0.35, 0.52, 0.68, 0.82];
  static const List<double> _bubbleDelay = [0.0, 0.18, 0.08, 0.26, 0.14];
  static const List<double> _bubbleRadius = [2.6, 2.0, 3.0, 2.1, 2.4];

  @override
  void paint(Canvas canvas, Size size) {
    final level = fraction.clamp(0.0, 1.0) * size.height;
    if (level == 0) return;
    final surface = size.height - level;
    final amplitude = ripple.clamp(0.0, level < surface ? level : surface);
    final liquid = Path()
      ..moveTo(0, surface)
      ..cubicTo(
        size.width / 3,
        surface - amplitude,
        size.width * 2 / 3,
        surface + amplitude,
        size.width,
        surface,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(liquid, Paint()..color = color);

    if (bubbleProgress >= 0 && bubbleProgress <= 1) {
      canvas.save();
      canvas.clipPath(liquid);
      for (var i = 0; i < _bubbleX.length; i++) {
        final local = ((bubbleProgress - _bubbleDelay[i]) / 0.72).clamp(
          0.0,
          1.0,
        );
        if (local <= 0 || local >= 1) continue;
        final fade = math.sin(local * math.pi);
        final y = size.height - 6 - local * (level * 0.92);
        final x = size.width * _bubbleX[i] + math.sin(local * math.pi * 2) * 2;
        canvas.drawCircle(
          Offset(x, y),
          _bubbleRadius[i],
          Paint()..color = Color.fromARGB((0x8C * fade).round(), 255, 255, 255),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LiquidPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.ripple != ripple ||
      oldDelegate.color != color ||
      oldDelegate.bubbleProgress != bubbleProgress;
}

double _lerpEase(double from, double to, double t, Curve curve) =>
    from + (to - from) * curve.transform(t.clamp(0.0, 1.0));
