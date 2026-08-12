import 'dart:ui';
import 'package:flutter/material.dart';

class FaceOverlayPainter extends CustomPainter {
  final bool isPerfectMatch;

  FaceOverlayPainter({required this.isPerfectMatch});

  @override
  void paint(Canvas canvas, Size size) {
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2.3),
      width: size.width * 0.70,
      height: size.height * 0.45,
    );

    // Dark Overlay with Cutout
    final paintBg = Paint()..color = Colors.black.withOpacity(0.85);
    final backgroundPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final ovalPath = Path()..addOval(ovalRect);

    final cutoutPath = Path.combine(PathOperation.difference, backgroundPath, ovalPath);
    canvas.drawPath(cutoutPath, paintBg);

    // Border drawing
    if (isPerfectMatch) {
      final paintBorder = Paint()
        ..color = const Color(0xFF00C853)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4;
      canvas.drawOval(ovalRect, paintBorder);
    } else {
      final paintDashed = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;

      Path dashedPath = Path();
      for (PathMetric measurePath in ovalPath.computeMetrics()) {
        double distance = 0;
        while (distance < measurePath.length) {
          dashedPath.addPath(measurePath.extractPath(distance, distance + 15), Offset.zero);
          distance += 30;
        }
      }
      canvas.drawPath(dashedPath, paintDashed);
    }
  }

  @override
  bool shouldRepaint(covariant FaceOverlayPainter oldDelegate) {
    return oldDelegate.isPerfectMatch != isPerfectMatch;
  }
}