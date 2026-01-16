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

    // 1. Draw static outer circle (very faint)
    final outerRingPaint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius, outerRingPaint);

    // 2. Draw rotating segment instead of sweep beam
    _drawRotatingSegment(canvas, center, radius);

    // 3. Draw subtle pulse
    _drawBreathingPulse(canvas, center, radius);

    // 4. Draw blips (found devices)
    _drawBlips(canvas, center, radius);
  }

  void _drawRotatingSegment(Canvas canvas, Offset center, double radius) {
    // A thin arc that rotates around the edge
    final angle = animation.value * 2 * math.pi;

    // We draw the arc manually to match gradient rotation
    // Or just draw a stroked circle with a gradient sweep
    // Let's do the arc
    
    // We can just draw a circle with the sweep gradient if we want a continuous tail
    // But we want a "segment".
    
    // Simpler approach: Draw a stroked arc that rotates
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    
    final arcRect = Rect.fromCircle(center: Offset.zero, radius: radius);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
           color.withOpacity(0.0),
           color.withOpacity(0.5),
           color,
        ],
        stops: const [0.0, 0.5, 1.0],
        startAngle: math.pi, // tail starts 180 deg back?
        endAngle: 2 * math.pi, // ends at 0 (effectively 360)
        transform: const GradientRotation(0), 
      ).createShader(arcRect);
      
    // Draw the "active" part of the scanner ring
    canvas.drawArc(arcRect, math.pi, math.pi, false, arcPaint);
    
    canvas.restore();
  }

  void _drawBreathingPulse(Canvas canvas, Offset center, double radius) {
    // A single circle that breathes in/out slightly or opacity changes
    // Let's make it a ring that expands endlessly from center (ripple)
    // Minimalist: just one ripple
    
    final value = animation.value;
    final pulseRadius = radius * value;
    final opacity = (1.0 - value).clamp(0.0, 1.0);
    
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color.withOpacity(opacity * 0.3);

    if (pulseRadius < radius) {
      canvas.drawCircle(center, pulseRadius, paint);
    }
  }

  // Blips visualization (dots on the radar)
  void _drawBlips(Canvas canvas, Offset center, double radius) {
      // ... same logic but cleaner style ... 
     if (blips.isEmpty) return;

    for (final blip in blips) {
      final blipX = center.dx + radius * blip.distance * math.cos(blip.angle);
      final blipY = center.dy + radius * blip.distance * math.sin(blip.angle);
      
      // Clean filled dot
      final paint = Paint()
        ..color = blip.color
        ..style = PaintingStyle.fill;
        
      canvas.drawCircle(Offset(blipX, blipY), 4, paint);
      
      // Ring around it
      final ringPaint = Paint()
        ..color = blip.color.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
        
      canvas.drawCircle(Offset(blipX, blipY), 8, ringPaint);
    }
  }

  // Removed unused methods to keep file clean


  @override
  bool shouldRepaint(_RadarPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.blips.length != blips.length;
  }
}

