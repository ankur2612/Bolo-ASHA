import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The Bolo ASHA mark: a speech bubble (her voice) holding a microphone,
/// with two warm sound waves, on a forest-green tile. Same geometry as
/// assets/brand/logo.svg (512×512 design grid).
class BoloLogo extends StatelessWidget {
  const BoloLogo({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter()),
      );
}

class BoloWordmark extends StatelessWidget {
  const BoloWordmark({super.key, this.size = 40, this.light = false});
  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final c = light ? Colors.white : AppColors.text;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BoloLogo(size: size),
      SizedBox(width: size * 0.28),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: 'BOLO ', style: TextStyle(color: light ? Colors.white : AppColors.primary)),
          TextSpan(text: 'ASHA', style: TextStyle(color: c)),
        ]),
        style: TextStyle(fontSize: size * 0.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
      ),
    ]);
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.scale(s);
    // Tile
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 512, 512), const Radius.circular(116)),
      Paint()..color = AppColors.primary,
    );
    // Speech bubble with tail (bottom-left)
    final bubble = Path()
      ..addOval(Rect.fromCircle(center: const Offset(256, 238), radius: 158));
    final tail = Path()
      ..moveTo(150, 340)
      ..quadraticBezierTo(140, 400, 104, 428)
      ..quadraticBezierTo(178, 420, 222, 384)
      ..close();
    canvas.drawPath(Path.combine(PathOperation.union, bubble, tail), Paint()..color = Colors.white);
    // Microphone capsule
    final green = Paint()..color = AppColors.primary;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(220, 128, 72, 132), const Radius.circular(36)),
      green,
    );
    // Stand arc, stem and base
    final stroke = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: const Offset(256, 222), radius: 66), 0.15, math.pi - 0.3, false, stroke);
    canvas.drawLine(const Offset(256, 290), const Offset(256, 322), stroke);
    canvas.drawLine(const Offset(222, 330), const Offset(290, 330), stroke);
    // Sound waves (warm amber)
    final wave = Paint()
      ..color = AppColors.warning
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: const Offset(256, 196), radius: 92), -0.55, 1.1, false, wave);
    canvas.drawArc(Rect.fromCircle(center: const Offset(256, 196), radius: 124), -0.5, 1.0, false,
        wave..color = AppColors.warning.withValues(alpha: 0.6));
    // Sage leaf dot = care
    canvas.drawCircle(const Offset(150, 186), 14, Paint()..color = AppColors.sage);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
