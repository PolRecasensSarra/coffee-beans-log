import 'package:flutter/material.dart';

import '../../domain/equipment.dart';

/// Outline moka pot (Material has no such icon). Drawn on a 24×24 grid like
/// Material icons; takes size and colour from [IconTheme] by default.
class MokaPotIcon extends StatelessWidget {
  const MokaPotIcon({super.key, this.size, this.color});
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
        painter: _MokaPainter(color ?? theme.color ?? Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

class _MokaPainter extends CustomPainter {
  _MokaPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    Offset o(double x, double y) => Offset(x * k, y * k);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * k
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Lid knob.
    canvas.drawLine(o(11, 2.2), o(13, 2.2), stroke);
    // Upper chamber: wide lid, narrowing to the waist; spout on the left.
    final upper = Path()
      ..moveTo(o(4.6, 4.6).dx, o(4.6, 4.6).dy)
      ..lineTo(o(17, 4).dx, o(17, 4).dy)
      ..lineTo(o(15.2, 11.2).dx, o(15.2, 11.2).dy)
      ..lineTo(o(8.8, 11.2).dx, o(8.8, 11.2).dy)
      ..lineTo(o(7.2, 5.4).dx, o(7.2, 5.4).dy);
    canvas.drawPath(upper, stroke);
    // Waist.
    canvas.drawLine(o(8.4, 12.6), o(15.6, 12.6), stroke);
    // Boiler: narrow at the waist, wide at the base.
    final lower = Path()
      ..moveTo(o(8.8, 12.6).dx, o(8.8, 12.6).dy)
      ..lineTo(o(6.4, 21).dx, o(6.4, 21).dy)
      ..lineTo(o(17.6, 21).dx, o(17.6, 21).dy)
      ..lineTo(o(15.2, 12.6).dx, o(15.2, 12.6).dy);
    canvas.drawPath(lower, stroke);
    // Handle.
    final handle = Path()
      ..moveTo(o(16.8, 5.4).dx, o(16.8, 5.4).dy)
      ..lineTo(o(20.4, 6.2).dx, o(20.4, 6.2).dy)
      ..lineTo(o(19.6, 11).dx, o(19.6, 11).dy)
      ..lineTo(o(15.6, 10).dx, o(15.6, 10).dy);
    canvas.drawPath(handle, stroke);
  }

  @override
  bool shouldRepaint(_MokaPainter old) => old.color != color;
}

/// Icon for a type of equipment (the moka pot is custom-drawn).
Widget equipmentGlyph(EquipmentType? type,
    {double? size, Color? color, IconData fallback = Icons.coffee_maker_outlined}) {
  if (type == EquipmentType.moka) return MokaPotIcon(size: size, color: color);
  return Icon(type?.icon ?? fallback, size: size, color: color);
}
