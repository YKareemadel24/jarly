/// Finite celebratory confetti burst rendered over milestone modals.
/// Completely disabled under reduced motion so it settles cleanly.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/hex_color.dart';

class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({
    super.key,
    required this.active,
    required this.accent,
  });

  final bool active;
  final String accent;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.active && !_started) {
      _play();
    }
  }

  @override
  void didUpdateWidget(ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _play();
    } else if (!widget.active && oldWidget.active) {
      _started = false;
      _controller.reset();
    }
  }

  void _play() {
    _started = true;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!widget.active || reduceMotion) return const SizedBox.shrink();
    final primary = parseHex(widget.accent);
    final colors = [
      primary,
      const Color(0xFFF5B942),
      const Color(0xFF159A7C),
      const Color(0xFFFFF3D6),
    ];
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (!_controller.isAnimating && _controller.value == 0) {
              return const SizedBox.shrink();
            }
            if (_controller.isCompleted) return const SizedBox.shrink();
            return CustomPaint(
              painter: _ConfettiPainter(
                progress: _controller.value,
                colors: colors,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 48;
    final rng = math.Random(20261220);
    for (var i = 0; i < count; i++) {
      final startX = rng.nextDouble() * size.width;
      final driftX = (rng.nextDouble() - 0.5) * 90;
      final delay = rng.nextDouble() * 0.22;
      final speed = 0.72 + rng.nextDouble() * 0.35;
      final t = ((progress - delay) / speed).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      final width = 5 + rng.nextDouble() * 5;
      final height = width * 0.45;
      final x = startX + driftX * t;
      final y =
          -16 +
          (size.height + 40) * t * t * 0.45 +
          (size.height + 40) * t * 0.55;
      final angle = rng.nextDouble() * math.pi * 2 + t * 8;
      final alpha = (t > 0.75 ? (1 - t) / 0.25 : 1.0).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = colors[i % colors.length].withAlpha((alpha * 235).round());

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: width, height: height),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
