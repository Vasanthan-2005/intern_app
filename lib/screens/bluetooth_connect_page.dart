import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_snackbar.dart';
import '../services/bluetooth_helper.dart';
import '../config/devices.dart';
import '../widgets/radar_animation.dart';
import '../services/auth_service.dart';

// Helper class for vector math
class Vector2 {
  double x;
  double y;
  Vector2(this.x, this.y);

  double get length => sqrt(x * x + y * y);

  Vector2 normalized() {
    double l = length;
    if (l == 0) return Vector2(0, 0);
    return Vector2(x / l, y / l);
  }

  Vector2 operator +(Vector2 other) => Vector2(x + other.x, y + other.y);
  Vector2 operator -(Vector2 other) => Vector2(x - other.x, y - other.y);
  Vector2 operator *(double scalar) => Vector2(x * scalar, y * scalar);
}

class BluetoothConnectPage extends StatefulWidget {
  const BluetoothConnectPage({super.key});

  @override
  State<BluetoothConnectPage> createState() => _BluetoothConnectPageState();
}

class _BluetoothConnectPageState extends State<BluetoothConnectPage>
    with SingleTickerProviderStateMixin {
  bool _scanning = false;
  bool _showStillScanningMessage = false;
  final List<ScanResult> _devicesList = [];
  bool _checkingProfile = true;
  bool _profileComplete = false;
  Timer? _scanningTimer;

  // Animation controller for smooth position updates
  late AnimationController _layoutController;
  // Store target positions (normalized -1 to 1) for each device ID
  final Map<String, Vector2> _devicePositions = {};

  // Configuration for radar physics
  static const double _centerExclusionRadius =
      0.35; // Keep center clear (relative to radar radius)
  static const double _maxPlacementRadius =
      0.75; // Stay inside outer rings (relative to radar radius)
  static const double _deviceCollisionRadius =
      0.15; // Approximate size of device icon (relative)

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _checkProfileCompletion();

    // Continuous layout simulation loop
    _layoutController =
        AnimationController(vsync: this, duration: const Duration(seconds: 1))
          ..repeat();
    _layoutController.addListener(_updateLayoutPhysics);
  }

  @override
  void dispose() {
    _layoutController.dispose();
    _scanningTimer?.cancel();
    if (_scanning) {
      FlutterBluePlus.stopScan();
    }
    super.dispose();
  }

  void _updateLayoutPhysics() {
    if (_devicesList.isEmpty) return;

    bool changed = false;
    final ids = _devicesList.map((d) => d.device.id.toString()).toList();

    // Physics simulation step
    // We run a few iterations per frame to stabilize faster
    for (int iter = 0; iter < 5; iter++) {
      for (int i = 0; i < ids.length; i++) {
        String idA = ids[i];
        if (!_devicePositions.containsKey(idA)) continue;

        Vector2 posA = _devicePositions[idA]!;
        Vector2 force = Vector2(0, 0);

        // 1. Repulsion from other devices
        for (int j = 0; j < ids.length; j++) {
          if (i == j) continue;
          String idB = ids[j];
          if (!_devicePositions.containsKey(idB)) continue;

          Vector2 posB = _devicePositions[idB]!;
          Vector2 diff = posA - posB;
          double dist = diff.length;

          // Minimum acceptable distance
          double minDist = _deviceCollisionRadius * 2.0;

          if (dist < minDist) {
            double forceMag =
                (minDist - dist) / minDist; // stronger when closer
            // Add some jitter to break symmetry if exactly on top
            if (dist < 0.001) {
              diff = Vector2(
                  _random.nextDouble() - 0.5, _random.nextDouble() - 0.5);
              dist = diff.length;
            }
            force = force + (diff.normalized() * forceMag * 0.05);
          }
        }

        // 2. Boundary constraints (Force field)
        double currentR = posA.length;

        // Push out from center
        if (currentR < _centerExclusionRadius) {
          Vector2 dir = posA.normalized();
          double strength = (_centerExclusionRadius - currentR) * 0.1;
          force = force + (dir * strength);
        }

        // Push in from edge
        if (currentR > _maxPlacementRadius) {
          Vector2 dir = posA.normalized();
          double strength = (currentR - _maxPlacementRadius) * 0.1;
          force = force - (dir * strength);
        }

        // Apply force
        if (force.length > 0) {
          _devicePositions[idA] = posA + force;
          changed = true;
        }

        // Hard clamp logic to ensure absolutely no boundary violation at end of step
        // Re-read position after force application
        Vector2 finalPos = _devicePositions[idA]!;
        double finalR = finalPos.length;

        if (finalR < 0.001) {
          // Handle exactly zero case
          finalPos = Vector2(0, _centerExclusionRadius);
          finalR = _centerExclusionRadius;
        }

        if (finalR < _centerExclusionRadius) {
          finalPos = finalPos.normalized() * _centerExclusionRadius;
          _devicePositions[idA] = finalPos;
          changed = true;
        } else if (finalR > _maxPlacementRadius) {
          finalPos = finalPos.normalized() * _maxPlacementRadius;
          _devicePositions[idA] = finalPos;
          changed = true;
        }
      }
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  Future<void> _checkProfileCompletion() async {
    try {
      final isComplete = await AuthService.instance.isProfileComplete();

      if (mounted) {
        setState(() {
          _profileComplete = isComplete;
          _checkingProfile = false;
        });

        // ⚠️ Only redirect if explicitly incomplete.
        // We avoid aggressive redirects here to prevent loops.
        // The user can't scan anyway if _profileComplete is false (scan button blocked)
        if (!isComplete) {
          // Optional: You could show a dialog instead of auto-redirecting to be less jarring
          CustomSnackbar.show(context,
              "Please complete your profile to use Bluetooth features.",
              backgroundColor: Colors.orange);

          // If we REALLY need to redirect:
          /*
           Navigator.pushNamedAndRemoveUntil(
              context,
              '/details',
              (_) => false,
              // ... args
           );
           */
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _checkingProfile = false;
          _profileComplete = false;
        });
        // On error, let them stay but show error
        CustomSnackbar.show(context, "Could not verify profile status",
            backgroundColor: Colors.red);
      }
    }
  }

  void _initializePosition(String deviceId) {
    if (!_devicePositions.containsKey(deviceId)) {
      // Find a random angle
      double theta = _random.nextDouble() * 2 * pi;
      // Find a random radius within safe zone
      // sqrt() for uniform area distribution
      double rMin = _centerExclusionRadius;
      double rMax = _maxPlacementRadius;
      double r = sqrt(
          _random.nextDouble() * (rMax * rMax - rMin * rMin) + rMin * rMin);

      _devicePositions[deviceId] = Vector2(r * cos(theta), r * sin(theta));
    }
  }

  Future<void> _toggleScan() async {
    if (_scanning) {
      await _stopScan();
    } else {
      await _startScan();
    }
  }

  Future<void> _stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
      _scanningTimer?.cancel();
      if (mounted) {
        setState(() {
          _scanning = false;
          _showStillScanningMessage = false;
        });
      }
    } catch (e) {
      debugPrint("Error stopping scan: $e");
    }
  }

  Future<void> _startScan() async {
    if (!_profileComplete) {
      CustomSnackbar.show(
        context,
        "Please complete your profile first",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }
    bool granted = await BluetoothHelper.requestPermissions();
    if (!granted) {
      CustomSnackbar.show(context, "Bluetooth permissions not granted",
          backgroundColor: Colors.red);
      return;
    }

    var state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      CustomSnackbar.show(context, "Please enable Bluetooth",
          backgroundColor: Colors.red);
      return;
    }

    setState(() {
      _scanning = true;
      _showStillScanningMessage = false;
      _devicesList.clear();
      _devicePositions.clear();
    });

    await FlutterBluePlus.startScan(
        timeout: null, androidUsesFineLocation: true);

    _scanningTimer?.cancel();
    _scanningTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _scanning && _devicesList.isEmpty) {
        setState(() {
          _showStillScanningMessage = true;
        });
      }
    });

    FlutterBluePlus.scanResults.listen((results) {
      for (var r in results) {
        final advertisedUuids = r.advertisementData.serviceUuids
            .map((uuid) => uuid.toString().toLowerCase())
            .toList();

        if (advertisedUuids
            .any((uuid) => AllowedDevices.serviceUuids.contains(uuid))) {
          if (!_devicesList.any((d) => d.device.id == r.device.id)) {
            // Assign initial position
            _initializePosition(r.device.id.toString());

            if (mounted) {
              setState(() {
                _devicesList.add(r);
                _showStillScanningMessage = false;
              });
            }
          }
        }
      }
    }).onError((e) {
      CustomSnackbar.show(context, "Scan error: $e",
          backgroundColor: Colors.red);
      _stopScan();
    });

    FlutterBluePlus.isScanning.listen((scanning) {
      if (mounted) {
        setState(() => _scanning = scanning);
        if (!scanning) {
          _scanningTimer?.cancel();
        }
      }
    });
  }

  Future<void> _connectToDevice(ScanResult result) async {
    try {
      await _stopScan();

      final displayName = result.advertisementData.localName.isNotEmpty
          ? result.advertisementData.localName
          : (result.device.name.isNotEmpty
              ? result.device.name
              : "DePixel Device");

      await result.device.connect(timeout: const Duration(seconds: 10));

      CustomSnackbar.show(context, "Connected to $displayName",
          backgroundColor: Colors.green);

      if (mounted) {
        Navigator.pushReplacementNamed(
          context,
          '/home',
          arguments: result.device,
        );
      }
    } catch (e) {
      CustomSnackbar.show(context, "Connection failed: $e",
          backgroundColor: Colors.red);
    }
  }

  void _onBack() {
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  // Helper to convert internal positions for RadarAnimation blips
  List<RadarBlip> _getBlipsForRadar() {
    List<RadarBlip> blips = [];
    for (var device in _devicesList) {
      String id = device.device.id.toString();
      if (_devicePositions.containsKey(id)) {
        Vector2 pos = _devicePositions[id]!;
        // Convert to polar
        double angle = atan2(pos.y, pos.x);
        double dist = pos.length;
        // Normalize angle to 0..2PI
        if (angle < 0) angle += 2 * pi;

        blips.add(RadarBlip(
          angle: angle,
          distance: dist,
          color: Theme.of(context).colorScheme.primary,
        ));
      }
    }
    return blips;
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingProfile) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        body: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    final size = MediaQuery.of(context).size;

    // We base the radar coordinate system on the size of the radar image
    // The radar animation widget takes a size.
    // The image inside RadarAnimation is typically size.width * 0.85
    double radarSize = size.width * 0.9;
    double radarRadius = radarSize / 2;

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        _onBack();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(Icons.arrow_back,
                color: Theme.of(context).textTheme.titleLarge?.color),
            onPressed: _onBack,
          ),
          title: Text(
            "Connect Device",
            style: Theme.of(context).textTheme.titleLarge,
          ),
          centerTitle: false,
          backgroundColor: Theme.of(context).colorScheme.background,
          elevation: 0,
        ),
        body: Column(
          children: [
            if (_showStillScanningMessage && _devicesList.isEmpty)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, opacity, child) {
                  return Opacity(
                    opacity: opacity,
                    child: Transform.translate(
                      offset: Offset(0, -20 * (1 - opacity)),
                      child: child,
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          .withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "No devices found. Still scanning...",
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ✅ Radar + devices
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final center =
                    Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
                final radarSize =
                    min(constraints.maxWidth, constraints.maxHeight) * 0.8;
                final scanRadius = radarSize / 2;

                return Stack(
                  alignment: Alignment.center,
                  clipBehavior:
                      Clip.none, // Allow slight overflow for shadows/glows
                  children: [
                    RadarAnimation(
                      animate: _scanning,
                      size: radarSize,
                      blips: _devicesList.asMap().entries.map((entry) {
                        int index = entry.key;
                        // Distribute blips evenly
                        double angle = (2 *
                                    pi /
                                    (_devicesList.isEmpty
                                        ? 1
                                        : _devicesList.length)) *
                                index -
                            (pi / 2);
                        return RadarBlip(
                          angle: angle,
                          distance: 0.75, // Place at 75% of radius
                          color: Theme.of(context).colorScheme.primary,
                        );
                      }).toList(),
                      // Removed the static image as requested. Using a transparent placeholder
                      // or we could put a central "hub" icon if desired, but user said "clean".
                      child: Container(
                        width: radarSize,
                        height: radarSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          // Subtle gradient background for the radar area itself?
                          // Or just keep it completely transparent for "Antigravity" feel.
                          // Let's add a very subtle radial gradient to define the area without an "image"
                          gradient: RadialGradient(
                            colors: [
                              Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.05),
                              Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_devicesList.isNotEmpty)
                      ..._devicesList.asMap().entries.map((entry) {
                        int index = entry.key;
                        ScanResult result = entry.value;

                        final displayName =
                            result.advertisementData.localName.isNotEmpty
                                ? result.advertisementData.localName
                                : (result.device.name.isNotEmpty
                                    ? result.device.name
                                    : "DePixel Device");

                        // Angle: Start from top (-pi/2)
                        double angle =
                            (2 * pi / _devicesList.length) * index - (pi / 2);

                        // Radius: Place them at specific distance
                        double placementRadius = scanRadius * 0.75;

                        // Calculate position relative to Top-Left of Stack (0,0)
                        // Center of stack is (center.dx, center.dy)
                        // But Positioned works from left/top of the Stack.
                        // We need to center the *widget* at that point.
                        // Widget size is roughly 80x80 (icon + text). Let's assume 60px width for centering logic.

                        double x = center.dx + placementRadius * cos(angle);
                        double y = center.dy + placementRadius * sin(angle);

                        return Positioned(
                          left: x -
                              40, // Center horizontally (assuming width ~80)
                          top: y - 40, // Center vertically
                          child: TweenAnimationBuilder<double>(
                            duration: const Duration(milliseconds: 500),
                            tween: Tween(begin: 0.0, end: 1.0),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.scale(
                                  scale: value,
                                  child: child,
                                ),
                              );
                            },
                            child: GestureDetector(
                              onTap: () => _connectToDevice(result),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors
                                          .black, // High contrast bg for icon
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary
                                              .withOpacity(0.4),
                                          blurRadius: 15,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: Image.asset(
                                      "assets/images/ring_small.png",
                                      height: 32,
                                      width: 32,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    constraints:
                                        const BoxConstraints(maxWidth: 100),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.7),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.1))),
                                    child: Text(
                                      displayName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.5,
                                          ),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                );
              }),
            ),

            Padding(
              padding: const EdgeInsets.all(20.0),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, opacity, child) {
                  return Opacity(
                    opacity: opacity,
                    child: Transform.translate(
                      offset: Offset(0, 20 * (1 - opacity)),
                      child: child,
                    ),
                  );
                },
                child: SizedBox(
                  width: double.infinity,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: CustomButton(
                      key: ValueKey(_scanning),
                      text: _scanning ? "Stop Scan" : "Start Scan",
                      onPressed: _toggleScan,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
