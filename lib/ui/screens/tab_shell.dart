/// Bottom tab bar: 3 tabs (Jars, Progress, You) with warm paper background
/// and amber active-icon highlight.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/palette.dart';
import '../../state/providers.dart';

class TabShell extends ConsumerWidget {
  const TabShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(paletteProvider);
    final bottomPadding = kIsWeb
        ? 10.0
        : math.max(MediaQuery.paddingOf(context).bottom, 8.0);

    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: palette.background,
          border: Border(top: BorderSide(color: palette.border, width: 1)),
        ),
        padding: EdgeInsets.only(bottom: bottomPadding),
        child: Row(
          children: [
            _tab(
              context,
              palette,
              index: 0,
              label: 'Jars',
              iconBuilder: (color) => _JarNavIcon(color: color, size: 23),
            ),
            _tab(
              context,
              palette,
              index: 1,
              label: 'Progress',
              iconBuilder: (color) =>
                  Icon(Icons.bar_chart_rounded, size: 25, color: color),
            ),
            _tab(
              context,
              palette,
              index: 2,
              label: 'You',
              iconBuilder: (color) =>
                  Icon(Icons.person_outline_rounded, size: 24, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Expanded _tab(
    BuildContext context,
    Palette palette, {
    required int index,
    required String label,
    required Widget Function(Color color) iconBuilder,
  }) {
    final selected = shell.currentIndex == index;
    final labelColor = selected ? palette.foreground : palette.muted;
    final iconColor = selected ? palette.warning : palette.muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 25,
                    child: Center(child: iconBuilder(iconColor)),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp outline jar icon matching the redesign prototype tab bar.
class _JarNavIcon extends StatelessWidget {
  const _JarNavIcon({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _JarNavIconPainter(color: color),
    );
  }
}

class _JarNavIconPainter extends CustomPainter {
  const _JarNavIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24;
    final sy = size.height / 24;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * sx
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Lid line
    canvas.drawLine(Offset(7 * sx, 3.5 * sy), Offset(17 * sx, 3.5 * sy), paint);

    // Jar body silhouette
    final body = Path()
      ..moveTo(8 * sx, 3.5 * sy)
      ..lineTo(8 * sx, 5.7 * sy)
      ..cubicTo(8 * sx, 6.3 * sy, 7.6 * sx, 6.7 * sy, 7 * sx, 7.1 * sy)
      ..cubicTo(5.9 * sx, 7.8 * sy, 5.5 * sx, 9 * sy, 5.5 * sx, 10.5 * sy)
      ..lineTo(5.5 * sx, 17 * sy)
      ..arcToPoint(
        Offset(9 * sx, 20.5 * sy),
        radius: Radius.elliptical(3.5 * sx, 3.5 * sy),
        clockwise: false,
      )
      ..lineTo(15 * sx, 20.5 * sy)
      ..arcToPoint(
        Offset(18.5 * sx, 17 * sy),
        radius: Radius.elliptical(3.5 * sx, 3.5 * sy),
        clockwise: false,
      )
      ..lineTo(18.5 * sx, 10.5 * sy)
      ..cubicTo(18.5 * sx, 9 * sy, 18.1 * sx, 7.8 * sy, 17 * sx, 7.1 * sy)
      ..cubicTo(16.4 * sx, 6.7 * sy, 16 * sx, 6.3 * sy, 16 * sx, 5.7 * sy)
      ..lineTo(16 * sx, 3.5 * sy);
    canvas.drawPath(body, paint);

    // Liquid wave
    final wave = Path()
      ..moveTo(5.8 * sx, 14.5 * sy)
      ..cubicTo(7.8 * sx, 13.3 * sy, 10 * sx, 15.7 * sy, 12 * sx, 14.5 * sy)
      ..cubicTo(14 * sx, 13.3 * sy, 16.2 * sx, 15.7 * sy, 18.2 * sx, 14.5 * sy);
    canvas.drawPath(wave, paint);
  }

  @override
  bool shouldRepaint(covariant _JarNavIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
