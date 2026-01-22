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
        // Radar animation overlay - always show, but only animate when scanning
        Positioned.fill(
          child: CustomPaint(
            painter: _RadarPainter(
              animation: _controller,
              color: primaryColor,
              blips: widget.blips,
              animate: widget.animate,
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
  final bool animate;

  _RadarPainter({
    required this.animation,
    required this.color,
    required this.blips,
    required this.animate,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // 1. Draw Radar Background Grid (always visible)
    _drawRadarGrid(canvas, center, radius);

    // 2. Draw Rotating Sweep Beam (only when animating)
    if (animate) {
      _drawSweepBeam(canvas, center, radius);
    }

    // 3. Draw Breathing Pulse (only when animating)
    if (animate) {
      _drawBreathingPulse(canvas, center, radius);
    }

    // 4. Draw blips (found devices)
    _drawBlips(canvas, center, radius);
  }

  void _drawRadarGrid(Canvas canvas, Offset center, double radius) {
    final gridPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Concentric Circles
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, radius * (i / 4), gridPaint);
    }

    // Crosshairs
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      gridPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      gridPaint,
    );
  }

  void _drawSweepBeam(Canvas canvas, Offset center, double radius) {
    final angle = animation.value * 2 * math.pi;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final sweepPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          color.withOpacity(0.0),
          color.withOpacity(0.4),
          color.withOpacity(0.8),
        ],
        stops: const [0.0, 0.7, 1.0],
        transform: GradientRotation(angle - math.pi),
      ).createShader(rect);

    canvas.drawCircle(center, radius, sweepPaint);

    // Bright leading edge line
    final edgePaint = Paint()
      ..color = color.withOpacity(0.6)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final edgeX = center.dx + radius * math.cos(angle);
    final edgeY = center.dy + radius * math.sin(angle);
    canvas.drawLine(center, Offset(edgeX, edgeY), edgePaint);
  }

  void _drawBreathingPulse(Canvas canvas, Offset center, double radius) {
    final value = animation.value;
    final pulseRadius = radius * value;
    final opacity = (1.0 - value).clamp(0.0, 1.0);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = color.withOpacity(opacity * 0.3);

    canvas.drawCircle(center, pulseRadius, paint);
  }

  void _drawBlips(Canvas canvas, Offset center, double radius) {
    if (blips.isEmpty) return;

    for (final blip in blips) {
      final blipX = center.dx + radius * blip.distance * math.cos(blip.angle);
      final blipY = center.dy + radius * blip.distance * math.sin(blip.angle);
      final blipCenter = Offset(blipX, blipY);

      // Calculate how close the sweep is to this blip for a "detect" effect
      final sweepAngle = (animation.value * 2 * math.pi) % (2 * math.pi);
      double blipAngleNorm = blip.angle % (2 * math.pi);
      if (blipAngleNorm < 0) blipAngleNorm += 2 * math.pi;

      double diff = (sweepAngle - blipAngleNorm).abs();
      if (diff > math.pi) diff = 2 * math.pi - diff;

      // Blips glow when scanned
      final intensity = (1.0 - (diff / 0.5)).clamp(0.2, 1.0);

      final paint = Paint()
        ..color = blip.color.withOpacity(intensity)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(blipCenter, 5, paint);

      // Outer glow for blip
      final glowPaint = Paint()
        ..color = blip.color.withOpacity(intensity * 0.4)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      canvas.drawCircle(blipCenter, 8, glowPaint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) {
    return true; // Always repaint during animation
  }
}
