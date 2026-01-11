import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart'; // 👈 Added for persistence
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../utils/calorie_calculator.dart';

class RingService {
  RingService._privateConstructor();
  static final RingService instance = RingService._privateConstructor();

  BluetoothDevice? _device;
  StreamSubscription<List<int>>? _heartRateSub;
  StreamSubscription<List<int>>? _stepsSub;
  StreamSubscription<List<int>>? _sleepSub;
  StreamSubscription<List<int>>? _batterySub;

  final ValueNotifier<String> deviceName = ValueNotifier("Unknown Device");
  final ValueNotifier<int> heartRate = ValueNotifier(0);
  final ValueNotifier<int> steps = ValueNotifier(0);
  final ValueNotifier<double> calories =
      ValueNotifier(0.0); // 👈 Added calories
  final ValueNotifier<int> sleepScore = ValueNotifier(0);
  final ValueNotifier<int> battery = ValueNotifier(0);
  final ValueNotifier<String> statusMessage = ValueNotifier("Disconnected");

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

  Future<void> connectToDevice(BluetoothDevice device) async {
    _device = device;
    statusMessage.value = "Connecting...";

    try {
      await device.connect(autoConnect: false);
      statusMessage.value = "Connected ✅";

      final services = await device.discoverServices();
      for (var service in services) {
        // Device Info Service -> Device Name
        if (service.uuid.toString().toLowerCase().contains("180a")) {
          for (var c in service.characteristics) {
            if (c.uuid.toString().toLowerCase().contains("2a00")) {
              try {
                final nameBytes = await c.read();
                deviceName.value = String.fromCharCodes(nameBytes);
              } catch (e) {
                debugPrint("Device name read failed: $e");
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
                  int bpm = value[0]; // uint8
                  heartRate.value = bpm;
                  statusMessage.value = "Heart Rate: $bpm bpm";
                  debugPrint("❤️ Ring BPM: $bpm");
                }
              });
            }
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
                // Debug raw bytes so you can confirm encoding e.g. [232,3] for 1000
                debugPrint("👟 Steps raw bytes (dec): $value");
                final hex = value
                    .map((b) => b.toRadixString(16).padLeft(2, '0'))
                    .join(' ');
                debugPrint("👟 Steps raw bytes (hex): $hex");

                // Parse using little-endian helper
                int stepVal = _parseUintLittleEndian(value);
                steps.value = stepVal;

                // Calculate calories
                calories.value = CalorieCalculator.calculateCalories(
                  steps: stepVal,
                  weightKg: _userWeight,
                  heightCm: _userHeight,
                );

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
              // fallback to one-time read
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
    } catch (e) {
      statusMessage.value = "Error: $e";
      debugPrint("RingService connect error: $e");
    }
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
}
