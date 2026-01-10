import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Radar-style scanning animation overlay for BLE scanning
/// Includes concentric pulsing rings, rotating sweep beam, and animated blips
/// This is a pure overlay that doesn't modify the underlying widget layout
class RadarAnimation extends StatefulWidget {
  final bool animate;
  final double size;
  final Widget child;
  final List<RadarBlip> blips;

  const RadarAnimation({
    super.key,
    required this.animate,
    required this.size,
    required this.child,
    this.blips = const [],
  });

  @override
  State<RadarAnimation> createState() => _RadarAnimationState();
}

class _RadarAnimationState extends State<RadarAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Duration _currentDuration = const Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _currentDuration,
    );
    if (widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RadarAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Update duration if devices found state changed
    final bool hadDevices = oldWidget.blips.isNotEmpty;
    final bool hasDevices = widget.blips.isNotEmpty;
    
    if (hasDevices && !hadDevices) {
      // Slow down when devices are found
      _currentDuration = const Duration(seconds: 5);
      _updateControllerDuration();
    } else if (!hasDevices && hadDevices) {
      // Speed up when no devices
      _currentDuration = const Duration(seconds: 3);
      _updateControllerDuration();
    }
    
    if (widget.animate != oldWidget.animate) {
      if (widget.animate) {
        _controller.repeat();
      } else {
        _controller.stop();
        _controller.reset();
      }
    }
  }
  
  void _updateControllerDuration() {
    final wasRunning = _controller.isAnimating;
    final currentValue = _controller.value;
    _controller.stop();
    _controller.reset();
    _controller.duration = _currentDuration;
    _controller.value = currentValue % 1.0;
    if (wasRunning && widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Existing child (image) stays at the bottom - no layout changes
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: widget.child,
        ),
        // Radar animation overlay - pure overlay, doesn't affect layout
        if (widget.animate)
          Positioned.fill(
            child: CustomPaint(
              painter: _RadarPainter(
                animation: _controller,
                color: primaryColor,
                blips: widget.blips,
              ),
            ),
          ),
      ],
    );
  }
}

/// Data class for radar blips (detected devices)
class RadarBlip {
  final double angle; // Angle in radians (0 to 2π)
  final double distance; // Distance from center (0.0 to 1.0)
  final Color color;

  RadarBlip({
    required this.angle,
    required this.distance,
    Color? color,
  }) : color = color ?? Colors.green;
}

class _RadarPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  final List<RadarBlip> blips;

  _RadarPainter({
    required this.animation,
    required this.color,
    required this.blips,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // Draw concentric circles (grid lines)
    _drawConcentricRings(canvas, center, radius);

    // Draw pulsing rings
    _drawPulsingRings(canvas, center, radius);

    // Draw rotating sweep beam
    _drawSweepBeam(canvas, center, radius);

    // Draw radar blips (detected devices)
    _drawBlips(canvas, center, radius);
  }

  void _drawConcentricRings(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw 3 concentric circles
    for (int i = 1; i <= 3; i++) {
      final circleRadius = radius * (i / 4);
      canvas.drawCircle(center, circleRadius, paint);
    }

    // Draw cross lines (radar grid)
    paint.strokeWidth = 0.5;
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      paint,
    );
  }

  void _drawPulsingRings(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Draw 3 pulsing rings
    for (int i = 0; i < 3; i++) {
      final ringValue = (animation.value + (i * 0.33)) % 1.0;
      final ringRadius = radius * 0.3 * ringValue;
      final opacity = (1.0 - ringValue).clamp(0.0, 1.0);

      paint.color = color.withOpacity(opacity * 0.4);
      if (ringRadius < radius) {
        canvas.drawCircle(center, ringRadius, paint);
      }
    }
  }

  void _drawSweepBeam(Canvas canvas, Offset center, double radius) {
    // Rotate sweep beam based on animation (360 degrees)
    final sweepAngle = animation.value * 2 * math.pi;

    // Create sweep beam path (pie slice)
    final sweepPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withOpacity(0.15);

    // Draw main sweep beam (60 degree arc)
    final sweepPath = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + radius * math.cos(sweepAngle),
        center.dy + radius * math.sin(sweepAngle),
      )
      ..arcToPoint(
        Offset(
          center.dx + radius * math.cos(sweepAngle + math.pi / 6),
          center.dy + radius * math.sin(sweepAngle + math.pi / 6),
        ),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..close();

    canvas.drawPath(sweepPath, sweepPaint);

    // Draw sweep beam leading edge with gradient effect
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = color.withOpacity(0.6);

    canvas.drawLine(
      center,
      Offset(
        center.dx + radius * math.cos(sweepAngle + math.pi / 12),
        center.dy + radius * math.sin(sweepAngle + math.pi / 12),
      ),
      edgePaint,
    );

    // Draw center point
    final centerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 4, centerPaint);
  }

  void _drawBlips(Canvas canvas, Offset center, double radius) {
    if (blips.isEmpty) return;

    for (final blip in blips) {
      // Calculate blip position based on angle and distance
      final blipX = center.dx + radius * blip.distance * math.cos(blip.angle);
      final blipY = center.dy + radius * blip.distance * math.sin(blip.angle);
      final blipPosition = Offset(blipX, blipY);

      // Draw pulsing blip (larger circle with glow)
      final blipAnimation = (animation.value * 2) % 1.0;
      final blipRadius = 8 + (4 * math.sin(blipAnimation * math.pi));

      // Outer glow
      final glowPaint = Paint()
        ..color = blip.color.withOpacity(0.3)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(blipPosition, blipRadius + 4, glowPaint);

      // Inner blip
      final blipPaint = Paint()
        ..color = blip.color
        ..style = PaintingStyle.fill;
      canvas.drawCircle(blipPosition, blipRadius, blipPaint);

      // Blip center dot
      final dotPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(blipPosition, 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.blips.length != blips.length;
  }
}

