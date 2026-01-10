import 'dart:async'; // Added for Timer
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_snackbar.dart';
import '../services/bluetooth_helper.dart';
import '../config/devices.dart'; // ✅ import whitelist
import '../widgets/radar_animation.dart';
import '../services/auth_service.dart';

class BluetoothConnectPage extends StatefulWidget {
  const BluetoothConnectPage({super.key});

  @override
  State<BluetoothConnectPage> createState() => _BluetoothConnectPageState();
}

class _BluetoothConnectPageState extends State<BluetoothConnectPage> {
  bool _scanning = false;
  bool _showStillScanningMessage = false; // To show "Still scanning..."
  final List<ScanResult> _devicesList = [];
  bool _checkingProfile = true;
  bool _profileComplete = false;
  Timer? _scanningTimer; // Timer for the 10s check

  @override
  void initState() {
    super.initState();
    _checkProfileCompletion();
  }

  @override
  void dispose() {
    _scanningTimer?.cancel();
    // Stop scanning when leaving the page to prevent background resource usage
    if (_scanning) {
      FlutterBluePlus.stopScan();
    }
    super.dispose();
  }

  Future<void> _checkProfileCompletion() async {
    try {
      final isComplete = await AuthService.instance.isProfileComplete();
      if (mounted) {
        setState(() {
          _profileComplete = isComplete;
          _checkingProfile = false;
        });

        if (!isComplete) {
          // Profile is not complete, redirect to Details page
          try {
            final userData = await AuthService.instance.me();
            if (!mounted) return;
            final userId = userData['user_id'] ?? userData['id'];
            final verificationToken =
                userData['verification_token'] ?? userData['token'];

            Navigator.pushNamedAndRemoveUntil(
              context,
              '/details',
              (_) => false,
              arguments: userId != null && verificationToken != null
                  ? {
                      'user_id': userId,
                      'verification_token': verificationToken,
                    }
                  : null,
            );
          } catch (_) {
            if (mounted) {
              Navigator.pushNamedAndRemoveUntil(
                  context, '/login', (_) => false);
            }
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _checkingProfile = false;
          _profileComplete = false;
        });
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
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

  /// Start scanning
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
    });

    // Start scanning without timeout (continuous)
    // Note: Some Android devices might stop scanning after 30 mins, but for this use case
    // "indefinitely" usually means until user stops or a reasonable long time.
    // androidUsesFineLocation: true is default and required for newer Androids
    await FlutterBluePlus.startScan(
        timeout: null, androidUsesFineLocation: true);

    // Cancel previous timer if any
    _scanningTimer?.cancel();

    // Set timer for 10 seconds to show "Still scanning..." message if no devices found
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

        // ✅ Only allow devices that match our whitelist
        if (advertisedUuids
            .any((uuid) => AllowedDevices.serviceUuids.contains(uuid))) {
          // Deduplication logic
          if (!_devicesList.any((d) => d.device.id == r.device.id)) {
            if (mounted) {
              setState(() {
                _devicesList.add(r);
                // If we found a device, we can hide the "Still scanning" message if it was shown
                // or prevent it from showing if it hasn't popped up yet (though req says show if NO devices found)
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

  /// Connect to device and go to RootPage (with bottom nav)
  Future<void> _connectToDevice(ScanResult result) async {
    try {
      await _stopScan(); // Stop scanning before connecting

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
    double radarRadius = size.width * 0.35;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        leading: BackButton(
          color: Theme.of(context).textTheme.titleLarge?.color,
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
          // ✅ Message banner (No devices found / Still scanning)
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
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceVariant, // Changed to neutral/info color instead of error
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
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
            child: Stack(
              alignment: Alignment.center,
              children: [
                RadarAnimation(
                  animate: _scanning,
                  size: size.width * 0.85,
                  blips: _devicesList.asMap().entries.map((entry) {
                    int index = entry.key;
                    double angle = (2 * pi / _devicesList.length) * index;
                    // Distance from center (0.0 to 1.0) - place devices at ~75% of radius
                    return RadarBlip(
                      angle: angle,
                      distance: 0.75,
                      color: Theme.of(context).colorScheme.primary,
                    );
                  }).toList(),
                  child: Image.asset("assets/images/ring_center.png",
                      width: size.width * 0.85),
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

                    double angle = (2 * pi / _devicesList.length) * index;
                    double radius = radarRadius * 0.8;
                    double x = (size.width / 2) + radius * cos(angle) - 20;
                    double y = (size.height / 2.5) + radius * sin(angle) - 20;

                    return Positioned(
                      left: x,
                      top: y,
                      child: TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 500),
                        tween: Tween(begin: 0.0, end: 1.0),
                        builder: (context, value, child) {
                          return Opacity(
                            opacity: value,
                            child: child,
                          );
                        },
                        child: GestureDetector(
                          onTap: () => _connectToDevice(result),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withOpacity(0.3),
                                      blurRadius: 12,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                    "assets/images/ring_small.png",
                                    height: 36),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  displayName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w500,
                                      ),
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
            ),
          ),

          // ✅ Scan button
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
                    text: _scanning
                        ? "Stop Scan"
                        : "Start Scan", // Changed text logic
                    onPressed: _toggleScan, // Toggles now
                    // Optional: Change button style/color when scanning if desired
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
