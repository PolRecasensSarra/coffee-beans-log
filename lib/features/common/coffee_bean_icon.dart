import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Filled coffee bean with its centre crease cut out, matching the app icon.
/// Drawn on a 24×24 grid like Material icons; takes size and colour from
/// [IconTheme] by default.
class CoffeeBeanIcon extends StatelessWidget {
  const CoffeeBeanIcon({super.key, this.size, this.color});
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _BeanPainter(color ?? theme.color ?? Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

class _BeanPainter extends CustomPainter {
  _BeanPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.saveLayer(Offset.zero & size, Paint());
    // Tilt the bean 30° to the left around the centre.
    canvas.translate(12 * k, 12 * k);
    canvas.rotate(-30 * math.pi / 180);
    canvas.translate(-12 * k, -12 * k);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(12 * k, 12 * k), width: 13.2 * k, height: 18.8 * k),
      Paint()..color = color,
    );
    // Crease: punched out so the background shows through.
    final crease = Path()
      ..moveTo(12 * k, 2.8 * k)
      ..cubicTo(8.6 * k, 7.6 * k, 15.4 * k, 16.4 * k, 12 * k, 21.2 * k);
    canvas.drawPath(
      crease,
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * k
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BeanPainter old) => old.color != color;
}
