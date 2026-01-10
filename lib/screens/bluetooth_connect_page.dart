import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_snackbar.dart';
import '../services/bluetooth_helper.dart';
import '../config/devices.dart'; // ✅ import whitelist
import '../widgets/ripple_animation.dart';

class BluetoothConnectPage extends StatefulWidget {
  const BluetoothConnectPage({super.key});

  @override
  State<BluetoothConnectPage> createState() => _BluetoothConnectPageState();
}

class _BluetoothConnectPageState extends State<BluetoothConnectPage> {
  bool _scanning = false;
  bool _scanCompleted = false; // ✅ track scan cycle
  final List<ScanResult> _devicesList = [];

  /// Start scanning
  Future<void> _startScan() async {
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
      _scanCompleted = false; // reset when starting new scan
      _devicesList.clear();
    });

    FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));

    // ✅ Wait 5 seconds before deciding to show "No devices found"
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _scanCompleted = true; // Now we can show the message if list is empty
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
          if (!_devicesList.any((d) => d.device.id == r.device.id)) {
            setState(() => _devicesList.add(r));
          }
        }
      }
    }).onError((e) {
      CustomSnackbar.show(context, "Scan error: $e",
          backgroundColor: Colors.red);
    });

    FlutterBluePlus.isScanning.listen((scanning) {
      if (mounted) {
        setState(() => _scanning = scanning);
      }
    });
  }

  /// Connect to device and go to RootPage (with bottom nav)
  Future<void> _connectToDevice(ScanResult result) async {
    try {
      FlutterBluePlus.stopScan();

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
    final size = MediaQuery.of(context).size;
    double radarRadius = size.width * 0.35;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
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
          // ✅ Empty message banner at the top
          if (_devicesList.isEmpty && _scanCompleted)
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
                  color: Theme.of(context).colorScheme.error.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.error.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Theme.of(context).colorScheme.error,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "No DePixel devices found. Make sure your ring is nearby and Bluetooth is enabled.",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.error,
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
                RippleAnimation(
                  animate: _scanning,
                  size: size.width * 0.85,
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
                    text: _scanning ? "Scanning..." : "Scan Now",
                    onPressed: _scanning ? null : _startScan,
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
