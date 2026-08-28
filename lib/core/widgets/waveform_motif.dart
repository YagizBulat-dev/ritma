import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ritma ekranlarına düşük kontrastlı, ince bir nefes/ritim çizgisi ekler.
class WaveformMotif extends StatelessWidget {
  const WaveformMotif({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _WaveformPainter(
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.22),
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) {
      return;
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(0, size.height / 2);
    for (double x = 0; x <= size.width; x += 2) {
      final envelope = math.sin(math.pi * x / size.width).abs();
      final wave = math.sin(x / 13) * 3.5 + math.sin(x / 6.5) * 1.4;
      path.lineTo(x, size.height / 2 + wave * envelope);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.color != color;
}
