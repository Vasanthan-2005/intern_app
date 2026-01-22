import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Custom-painted fingerprint icon widget
/// Replaces static image assets with programmatically drawn UI
/// Similar to radar animation - uses CustomPaint for vector graphics
class FingerprintIconWidget extends StatefulWidget {
  final double size;
  final Color? color;

  const FingerprintIconWidget({
    super.key,
    this.size = 120,
    this.color,
  });

  @override
  State<FingerprintIconWidget> createState() => _FingerprintIconWidgetState();
}

class _FingerprintIconWidgetState extends State<FingerprintIconWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.color ?? Theme.of(context).colorScheme.primary;

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _FingerprintPainter(
                color: effectiveColor,
                animationValue: _controller.value,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FingerprintPainter extends CustomPainter {
  final Color color;
  final double animationValue;

  _FingerprintPainter({
    required this.color,
    required this.animationValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Draw fingerprint ridges (concentric curved lines)
    _drawFingerprintRidges(canvas, center, radius);

    // Draw central core
    _drawCore(canvas, center, radius);

    // Draw subtle glow effect
    _drawGlow(canvas, center, radius);
  }

  void _drawFingerprintRidges(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = color.withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    // Number of ridge layers
    const ridgeCount = 8;

    for (int i = 0; i < ridgeCount; i++) {
      final ridgeRadius = radius * (0.3 + (i * 0.08));

      // Create curved path for each ridge
      final path = Path();

      // Draw curved arcs to simulate fingerprint pattern
      // Left side curves
      path.addArc(
        Rect.fromCircle(center: center, radius: ridgeRadius),
        math.pi * 0.6,
        math.pi * 0.4,
      );

      // Right side curves
      path.addArc(
        Rect.fromCircle(center: center, radius: ridgeRadius),
        -math.pi * 0.4,
        math.pi * 0.4,
      );

      // Vary opacity for depth effect
      paint.color = color.withOpacity(0.5 + (i * 0.05));
      canvas.drawPath(path, paint);

      // Add some broken segments for realistic fingerprint look
      if (i % 2 == 0) {
        final breakPath = Path();
        breakPath.addArc(
          Rect.fromCircle(center: center, radius: ridgeRadius),
          math.pi * 1.2,
          math.pi * 0.3,
        );
        paint.color = color.withOpacity(0.4 + (i * 0.04));
        canvas.drawPath(breakPath, paint);
      }
    }
  }

  void _drawCore(Canvas canvas, Offset center, double radius) {
    // Central circular core
    final corePaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius * 0.15, corePaint);

    // Core outline
    final coreOutlinePaint = Paint()
      ..color = color.withOpacity(0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawCircle(center, radius * 0.15, coreOutlinePaint);
  }

  void _drawGlow(Canvas canvas, Offset center, double radius) {
    // Subtle glow effect
    final glowPaint = Paint()
      ..color = color.withOpacity(0.1 * animationValue)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);

    canvas.drawCircle(center, radius * 0.9, glowPaint);
  }

  @override
  bool shouldRepaint(_FingerprintPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.color != color;
  }
}
