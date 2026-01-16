import 'dart:math';

/// A simple step detector based on accelerometer magnitude
class StepDetector {
  final Function() onStep;
  
  // Configuration
  final double threshold;     // Threshold in G (gravity units) to trigger a step
  final int latencyMs;        // Minimum time between steps in ms
  
  // State
  int _lastStepTime = 0;
  bool _isPeak = false;
  
  // Vector magnitude history (optional, for smoother detection if needed)
  // For now, simpler is better: Instantaneous magnitude check with debounce.

  StepDetector({
    required this.onStep,
    this.threshold = 1.25, // Slightly above 1G (standing still)
    this.latencyMs = 250,  // Approx 4 steps per second max (fast run)
  });

  /// Process new accelerometer sample
  /// [x], [y], [z] are in G units (1.0 = earth gravity)
  void onSensorChanged(double x, double y, double z) {
    // Calculate 3D magnitude
    double magnitude = sqrt(x * x + y * y + z * z);
    
    int now = DateTime.now().millisecondsSinceEpoch;
    
    // Check if we exceed threshold
    if (magnitude > threshold) {
      if (!_isPeak) {
        // We just crossed the threshold upwards
        _isPeak = true;
        
        // Check debounce/latency
        if (now - _lastStepTime > latencyMs) {
          onStep();
          _lastStepTime = now;
        }
      }
    } else {
       // We fell back below threshold, reset peak state
       // We might want a lower "reset" threshold (hysteresis) e.g. 1.05
       // to avoid noise around the threshold line.
       if (magnitude < 1.1) {
         _isPeak = false;
       }
    }
  }
}
