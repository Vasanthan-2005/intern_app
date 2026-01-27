import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart'; // 👈 Added for persistence
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'step_detector.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/calorie_calculator.dart';
import 'device_service.dart';

class RingService {
  RingService._privateConstructor() {
    _stepDetector = StepDetector(onStep: () {
      // For in-app step detection (gyro), we just increment
      steps.value += 1;
      _saveLocalDailySteps(steps.value);
      debugPrint("👟 Step Detected! Total: ${steps.value}");
    });
    loadDailySteps(); // Load initial steps
  }
  static final RingService instance = RingService._privateConstructor();

  late final StepDetector _stepDetector;

  BluetoothDevice? _device;
  BluetoothDevice? get device => _device;

  StreamSubscription<List<int>>? _heartRateSub;
  StreamSubscription<List<int>>? _stepsSub;
  StreamSubscription<List<int>>? _sleepSub;
  StreamSubscription<List<int>>? _batterySub;
  StreamSubscription<List<int>>? _imuSub;

  final ValueNotifier<String> deviceName = ValueNotifier("Unknown Device");
  final ValueNotifier<int> heartRate = ValueNotifier(0);
  final ValueNotifier<int> steps = ValueNotifier(0);
  final ValueNotifier<double> calories =
      ValueNotifier(0.0); // 👈 Added calories
  final ValueNotifier<int> sleepScore = ValueNotifier(0);
  final ValueNotifier<int> battery = ValueNotifier(0);
  final ValueNotifier<String> statusMessage = ValueNotifier("Disconnected");
  final ValueNotifier<String> firmwareVersion = ValueNotifier("Unknown");

  // 👇 Added Step Goal
  final ValueNotifier<int> stepGoal = ValueNotifier(5000);

  // User stats for calorie calculation (defaults)
  int _userWeight = 70;
  int _userHeight = 170;

  void updateUserStats({required int weight, required int height}) {
    _userWeight = weight;
    _userHeight = height;
    // Recalculate if we have steps
    if (steps.value > 0) {
      calories.value = CalorieCalculator.calculateCalories(
        steps: steps.value,
        weightKg: _userWeight,
        heightCm: _userHeight,
      );
    }
  }

  /// Little-endian unsigned integer parser:
  /// - 1 byte -> uint8
  /// - 2 bytes -> uint16 (little-endian)
  /// - 4+ bytes -> uint32 (little-endian using first 4 bytes)
  int _parseUintLittleEndian(List<int> bytes) {
    if (bytes.isEmpty) return 0;
    if (bytes.length == 1) return bytes[0];
    if (bytes.length == 2) return bytes[0] | (bytes[1] << 8);
    // For 3 or more bytes, combine up to 4 bytes into uint32
    int val = 0;
    for (int i = 0; i < bytes.length && i < 4; i++) {
      val |= (bytes[i] << (8 * i));
    }
    return val;
  }

  int _parseInt16(List<int> bytes, int offset) {
    if (offset + 2 > bytes.length) return 0;
    // Little endian int16
    int val = bytes[offset] | (bytes[offset + 1] << 8);
    // Sign extension for 16-bit
    if ((val & 0x8000) != 0) {
      val = val - 0x10000;
    }
    return val;
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    _device = device;
    statusMessage.value = "Connecting...";

    try {
      await device.connect(autoConnect: false);
      statusMessage.value = "Connected ✅";
      await saveDeviceId(device.remoteId.toString());

      final services = await device.discoverServices();
      for (var service in services) {
        // Device Info Service -> Device Name
        if (service.uuid.toString().toLowerCase().contains("180a")) {
          for (var c in service.characteristics) {
            // Manufacturer Name
            if (c.uuid.toString().toLowerCase().contains("2a00")) {
              try {
                final nameBytes = await c.read();
                deviceName.value = String.fromCharCodes(nameBytes);
              } catch (e) {
                debugPrint("Device name read failed: $e");
              }
            }
            // Firmware Revision String (0x2A26)
            if (c.uuid.toString().toLowerCase().contains("2a26")) {
               try {
                 final fwBytes = await c.read();
                 firmwareVersion.value = String.fromCharCodes(fwBytes);
                 debugPrint("Firmware Version: ${firmwareVersion.value}");
               } catch (e) {
                 debugPrint("Firmware version read failed: $e");
               }
            }
          }
        }

        // ❤️ Heart Rate Service (unchanged)
        if (service.uuid.toString().toLowerCase().contains("180d")) {
          for (var c in service.characteristics) {
            if (c.uuid.toString().toLowerCase().contains("2a37")) {
              await c.setNotifyValue(true);
              _heartRateSub?.cancel();
              _heartRateSub = c.lastValueStream.listen((value) {
                if (value.isNotEmpty) {
                  int bpm = 0;
                  // Standard BLE Heart Rate (0x2A37):
                  // Byte 0: Flags
                  // Byte 1: BPM (if 8-bit flag is set)
                  if (value.length >= 2) {
                    bpm = value[1];
                  } else {
                    // Non-standard fallback: raw BPM
                    bpm = value[0];
                  }

                  heartRate.value = bpm;
                  statusMessage.value = "Heart Rate: $bpm bpm";
                  debugPrint("❤️ Ring BPM: $bpm");
                }
              });
            }
          }
        }

        // 🚀 IMU Service (Custom) - Raw Accelerometer Data
        // UUID: 121b4780... (from config/devices.dart)
        if (service.uuid.toString().toLowerCase().contains("121b4780")) {
          for (var c in service.characteristics) {
            // Assume we use a specific char for IMU data, or just the first one in this custom service
            await c.setNotifyValue(true);
            _imuSub?.cancel();
            _imuSub = c.lastValueStream.listen((value) {
              if (value.length >= 6) {
                // Expecting 3 x int16 (2 bytes each) = 6 bytes
                // Little-endian usually
                int xRaw = _parseInt16(value, 0);
                int yRaw = _parseInt16(value, 2);
                int zRaw = _parseInt16(value, 4);

                // Normalize to G (assuming +/- 4G range => 8192 counts/G)
                const double scale = 8192.0;

                double x = xRaw / scale;
                double y = yRaw / scale;
                double z = zRaw / scale;

                _stepDetector.onSensorChanged(x, y, z);
              }
            });
          }
        }

        // 👟 Steps Service — now supports multi-byte values (uint16/uint32 little-endian)
        for (var c in service.characteristics) {
          final charId = c.uuid.toString().toLowerCase();
          if (charId.contains("2acf") ||
              charId.contains("00002acf-0000-1000-8000-00805f9b34fb")) {
            await c.setNotifyValue(true);
            _stepsSub?.cancel();
            _stepsSub = c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                debugPrint("👟 Steps raw bytes (dec): $value");
                final hex = value
                    .map((b) => b.toRadixString(16).padLeft(2, '0'))
                    .join(' ');
                debugPrint("👟 Steps raw bytes (hex): $hex");

                // Parse using little-endian helper
                int stepVal = _parseUintLittleEndian(value);
                _handleRingSteps(stepVal);

                debugPrint("👟 Ring Steps: $stepVal");
              }
            });
          }
        }

        // 💤 Sleep Service — unchanged (single-byte assumed)
        for (var c in service.characteristics) {
          final charId = c.uuid.toString().toLowerCase();
          if (charId.contains("2b42") ||
              charId.contains("00002b42-0000-1000-8000-00805f9b34fb")) {
            await c.setNotifyValue(true);
            _sleepSub?.cancel();
            _sleepSub = c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                int sleepVal = value[0]; // uint8 (score)
                sleepScore.value = sleepVal;
                debugPrint("😴 Ring Sleep Score: $sleepVal");
              }
            });
          }
        }

        // 🔋 Battery Service — unchanged (single-byte percentage)
        for (var c in service.characteristics) {
          final charId = c.uuid.toString().toLowerCase();
          if (charId.contains("2a19") ||
              charId.contains("00002a19-0000-1000-8000-00805f9b34fb")) {
            try {
              await c.setNotifyValue(true);
              await _batterySub?.cancel();
              _batterySub = c.lastValueStream.listen((value) {
                if (value.isNotEmpty) {
                  int batt = value[0];
                  battery.value = batt;
                  debugPrint("🔋 Ring Battery: $batt%");
                }
              });
            } catch (e) {
              debugPrint("Battery notify failed: $e");
              try {
                final val = await c.read();
                if (val.isNotEmpty) battery.value = val[0];
              } catch (e2) {
                debugPrint("Battery read fallback failed: $e2");
              }
            }
          }
        }
      }

      // Attempt to register device after connection setup
      // We assume if we reached here, connection is stable enough.
      
      final currentFw = firmwareVersion.value == "Unknown" ? "1.0.0" : firmwareVersion.value;
      
      debugPrint("Attempting to register device: ${device.remoteId} with FW: $currentFw");

      // Fire and forget registration
      DeviceService.instance.registerDevice(
        deviceId: device.remoteId.toString(),
        name: deviceName.value.isEmpty ? device.platformName : deviceName.value,
        type: "smart_ring", 
        firmwareVersion: currentFw,
        deviceToken: "", 
      );

    } catch (e) {
      statusMessage.value = "Error: $e";
      debugPrint("RingService connect error: $e");
    }
  }

  Future<void> refreshFirmwareVersion() async {
    if (_device == null) return;
    try {
      // Ensure services are discovered
      List<BluetoothService> services = await _device!.discoverServices();
      for (var service in services) {
        if (service.uuid.toString().toLowerCase().contains("180a")) { // Device Info Service
          for (var c in service.characteristics) {
             if (c.uuid.toString().toLowerCase().contains("2a26")) { // Firmware Revision
               try {
                 final fwBytes = await c.read();
                 firmwareVersion.value = String.fromCharCodes(fwBytes);
                 debugPrint("Refreshed Firmware Version: ${firmwareVersion.value}");
               } catch (e) {
                 debugPrint("Firmware version refresh failed: $e");
               }
             }
          }
        }
      }
    } catch (e) {
      debugPrint("Error refreshing firmware version: $e");
    }
  }

  Future<void> saveDeviceId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_device_id', id);
  }

  Future<String?> getLastDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('last_device_id');
  }

  Future<void> disconnect() async {
    try {
      await _heartRateSub?.cancel();
      _heartRateSub = null;

      await _stepsSub?.cancel();
      _stepsSub = null;

      await _sleepSub?.cancel();
      _sleepSub = null;

      await _batterySub?.cancel();
      _batterySub = null;

      await _imuSub?.cancel();
      _imuSub = null;

      if (_device != null) {
        await _device!.disconnect();
      }

      statusMessage.value = "Disconnected";
    } catch (e) {
      debugPrint("RingService disconnect error: $e");
    }
  }

  // 👇 Goal Management
  Future<void> loadGoal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedGoal = prefs.getInt('step_goal') ?? 5000;
      stepGoal.value = savedGoal;
    } catch (e) {
      debugPrint("Error loading goal: $e");
    }
  }

  Future<void> updateGoal(int newGoal) async {
    stepGoal.value = newGoal;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('step_goal', newGoal);
    } catch (e) {
      debugPrint("Error saving goal: $e");
    }
  }

  // --- Daily Steps Logic ---

  Future<void> loadDailySteps() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    final lastDate = prefs.getString('last_step_date') ?? '';

    if (today != lastDate) {
      steps.value = 0;
      await prefs.setString('last_step_date', today);
      await prefs.setInt('daily_steps_accumulated', 0);
    } else {
      steps.value = prefs.getInt('daily_steps_accumulated') ?? 0;
    }
  }

  Future<void> _handleRingSteps(int ringTotalSteps) async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    final lastDate = prefs.getString('last_step_date') ?? '';
    int baseline = prefs.getInt('step_baseline') ?? ringTotalSteps;

    if (today != lastDate) {
      baseline = ringTotalSteps;
      await prefs.setString('last_step_date', today);
      await prefs.setInt('step_baseline', baseline);
    }

    // If ring reset (e.g. at midnight)
    if (ringTotalSteps < baseline) {
      baseline = 0;
      await prefs.setInt('step_baseline', 0);
    }

    int dailyCount = ringTotalSteps - baseline;
    steps.value = dailyCount;
    await prefs.setInt('daily_steps_accumulated', dailyCount);

    // Calculate calories
    calories.value = CalorieCalculator.calculateCalories(
      steps: dailyCount,
      weightKg: _userWeight,
      heightCm: _userHeight,
    );
  }

  Future<void> _saveLocalDailySteps(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_steps_accumulated', count);
  }
}
