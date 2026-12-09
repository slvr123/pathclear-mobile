import 'package:flutter/material.dart';

/// An abstract product illustration, not a claim about the final enclosure.
class GlassesIllustration extends StatelessWidget {
  const GlassesIllustration({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 150,
      width: double.infinity,
      child: CustomPaint(
        painter: _GlassesPainter(
          Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    ),
  );
}

class _GlassesPainter extends CustomPainter {
  _GlassesPainter(this.dark);
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate((size.width - 280) / 2, 10);
    final frame = Paint()
      ..color = dark ? const Color(0xffc4c9d3) : const Color(0xff30343d)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: .10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawOval(const Rect.fromLTWH(24, 113, 235, 12), shadow);
    canvas.drawPath(
      Path()
        ..moveTo(23, 62)
        ..lineTo(58, 13)
        ..quadraticBezierTo(62, 8, 72, 12)
        ..lineTo(100, 24),
      frame..strokeWidth = 7,
    );
    canvas.drawPath(
      Path()
        ..moveTo(257, 62)
        ..lineTo(227, 13)
        ..quadraticBezierTo(223, 8, 213, 12)
        ..lineTo(188, 24),
      frame,
    );
    final lens = Paint()
      ..shader = LinearGradient(
        colors: dark
            ? [const Color(0xff627a95), const Color(0xff303b4d)]
            : [const Color(0xffd3dfe5), const Color(0xfff1f4f6)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(const Rect.fromLTWH(20, 45, 240, 65));
    for (final x in [23.0, 158.0]) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 48, 100, 62),
        const Radius.circular(23),
      );
      canvas.drawRRect(rect, lens);
      canvas.drawRRect(rect, frame..strokeWidth = 9);
    }
    canvas.drawPath(
      Path()
        ..moveTo(123, 65)
        ..quadraticBezierTo(140, 53, 158, 65),
      frame,
    );
    canvas.drawCircle(
      const Offset(250, 56),
      8,
      Paint()..color = const Color(0xff171b24),
    );
    canvas.drawCircle(
      const Offset(250, 56),
      3,
      Paint()..color = const Color(0xff8297c6),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassesPainter oldDelegate) => oldDelegate.dark != dark;
}
