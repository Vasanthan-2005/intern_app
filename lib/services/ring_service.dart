import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart'; // 👈 Added for persistence
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'auth_service.dart';
import 'api_service.dart';
import 'step_detector.dart';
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
    
    _initializeDailyStats(); // Load or reset stats for the day
    loadGoals(); // Load initial goals
    
    // Auto-sync user health stats from profile
    AuthService.instance.userProfileNotifier.addListener(_syncFromProfile);
  }

  void _syncFromProfile() {
    final user = AuthService.instance.userProfileNotifier.value;
    if (user != null) {
      updateUserStats(
        weight: user['weight']?.toInt() ?? 70,
        height: user['height']?.toInt() ?? 170,
        age: user['age']?.toInt() ?? 25,
      );
    }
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
  final ValueNotifier<int> timeInBed = ValueNotifier(0); // minutes
  final ValueNotifier<int> wakeCount = ValueNotifier(0);
  final ValueNotifier<int> wakeDuration = ValueNotifier(0); // minutes
  final ValueNotifier<int> sleepLatency = ValueNotifier(0); // minutes
  final ValueNotifier<int> totalSleep = ValueNotifier(0); // minutes
  final ValueNotifier<int> battery = ValueNotifier(0);
  final ValueNotifier<String> statusMessage = ValueNotifier("Disconnected");
  final ValueNotifier<String> firmwareVersion = ValueNotifier("Unknown");
  final ValueNotifier<double> distance = ValueNotifier(0.0); // 👈 Added distance in km
  final ValueNotifier<int> duration = ValueNotifier<int>(0); // minutes

  // 👇 Added Fitness Goals
  final ValueNotifier<int> stepGoal = ValueNotifier(5000);
  final ValueNotifier<double> distanceGoal = ValueNotifier(5.0); // in km
  final ValueNotifier<int> calorieGoal = ValueNotifier(500); // in kcal
  final ValueNotifier<int> durationGoal = ValueNotifier(30); // in minutes

  // 👇 Workout Session Tracking
  final ValueNotifier<bool> isWorkoutActive = ValueNotifier(false);
  final ValueNotifier<int> currentWorkoutSeconds = ValueNotifier(0);
  final ValueNotifier<String?> currentWorkoutId = ValueNotifier(null);
  Timer? _workoutTimer;

  // User stats for calorie calculation (defaults)
  int _userWeight = 70;
  int _userHeight = 170;
  int _userAge = 25;

  void updateUserStats({required int weight, required int height, int? age}) {
    _userWeight = weight;
    _userHeight = height;
    if (age != null) _userAge = age;
    
    // Recalculate if we have steps
    if (steps.value > 0) {
      calories.value = CalorieCalculator.calculateCalories(
        steps: steps.value,
        weightKg: _userWeight,
        heightCm: _userHeight,
      );
      distance.value = _calculateDistance(steps.value, _userHeight);
    }
  }

  String getHeartRateZoneLabel(int hr) {
    if (hr <= 40) return "Resting";
    
    // MHR = 220 - Age (Standard formula)
    final int mhr = 220 - _userAge;
    final double intensity = hr / mhr;

    if (intensity < 0.5) return "Warm up";
    if (intensity < 0.6) return "Zone 1 (Very Light)";
    if (intensity < 0.7) return "Zone 2 (Light)";
    if (intensity < 0.8) return "Zone 3 (Moderate)";
    if (intensity < 0.9) return "Zone 4 (Hard)";
    return "Zone 5 (Maximum)";
  }

  double _calculateDistance(int steps, int heightCm) {
    // Basic stride length estimation: height * 0.414 for men, 0.413 for women
    // Using 0.4135 as a neutral average
    double strideLengthMeters = (heightCm / 100.0) * 0.4135;
    return (steps * strideLengthMeters) / 1000.0;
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

        // 👟 Steps Service
        for (var c in service.characteristics) {
          final charId = c.uuid.toString().toLowerCase();
          // Supporting both standard 0x2ACF and common variations
          if (charId.contains("2acf") || 
              charId.contains("00002acf") ||
              charId.contains("steps")) {
            debugPrint("👟 Found Steps Characteristic: $charId");
            await c.setNotifyValue(true);
            _stepsSub?.cancel();
            _stepsSub = c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                int stepVal = _parseUintLittleEndian(value);
                debugPrint("👟 Steps Data Received: $stepVal (Raw: $value)");
                _handleRingSteps(stepVal);
              }
            });
          }
        }

        // 💤 Sleep Service
        for (var c in service.characteristics) {
          final charId = c.uuid.toString().toLowerCase();
          
          // Time in Bed (2B43) - uint16 LE (minutes)
          if (charId.contains("2b43")) {
            await c.setNotifyValue(true);
            c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                timeInBed.value = _parseUintLittleEndian(value);
                _saveSleepData('time_in_bed', timeInBed.value);
                _updateTotalSleep();
                _calculateSleepScore();
                debugPrint("🛌 Time in Bed: ${timeInBed.value} mins");
              }
            });
          }

          // Wake Up Count (2B44) - uint8
          if (charId.contains("2b44")) {
            await c.setNotifyValue(true);
            c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                wakeCount.value = value[0];
                _saveSleepData('wake_count', wakeCount.value);
                _calculateSleepScore();
                debugPrint("🌅 Wake Count: ${wakeCount.value}");
              }
            });
          }

          // Wake Duration (2B47) - uint8 (minutes)
          if (charId.contains("2b47")) {
            await c.setNotifyValue(true);
            c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                wakeDuration.value = value[0];
                _saveSleepData('wake_duration', wakeDuration.value);
                _updateTotalSleep();
                _calculateSleepScore();
                debugPrint("⏰ Wake Duration: ${wakeDuration.value} mins");
              }
            });
          }

          // Sleep Latency (2B45) - uint8 (minutes)
          if (charId.contains("2b45")) {
            await c.setNotifyValue(true);
            c.lastValueStream.listen((value) {
              if (value.isNotEmpty) {
                sleepLatency.value = value[0];
                _saveSleepData('sleep_latency', sleepLatency.value);
                _updateTotalSleep();
                _calculateSleepScore();
                debugPrint("⌛ Sleep Latency: ${sleepLatency.value} mins");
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
  Future<void> loadGoals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      stepGoal.value = prefs.getInt('step_goal') ?? 5000;
      distanceGoal.value = prefs.getDouble('distance_goal') ?? 5.0;
      calorieGoal.value = prefs.getInt('calorie_goal') ?? 500;
      durationGoal.value = prefs.getInt('duration_goal') ?? 30;
      debugPrint("🎯 Goals loaded: Steps:${stepGoal.value}, Dist:${distanceGoal.value}, Cal:${calorieGoal.value}, Dur:${durationGoal.value}");
    } catch (e) {
      debugPrint("Error loading goals: $e");
    }
  }

  Future<void> updateStepGoal(int newGoal) async {
    stepGoal.value = newGoal;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('step_goal', newGoal);
    } catch (e) {
      debugPrint("Error saving step goal: $e");
    }
  }

  Future<void> updateDistanceGoal(double newGoal) async {
    distanceGoal.value = newGoal;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('distance_goal', newGoal);
    } catch (e) {
      debugPrint("Error saving distance goal: $e");
    }
  }

  Future<void> updateCalorieGoal(int newGoal) async {
    calorieGoal.value = newGoal;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('calorie_goal', newGoal);
    } catch (e) {
      debugPrint("Error saving calorie goal: $e");
    }
  }

  Future<void> updateDurationGoal(int newGoal) async {
    durationGoal.value = newGoal;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('duration_goal', newGoal);
    } catch (e) {
      debugPrint("Error saving duration goal: $e");
    }
  }

  // --- Daily Stats Logic ---

  Future<void> _initializeDailyStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().split('T')[0];
      final lastDate = prefs.getString('last_reset_date') ?? '';

      if (lastDate.isNotEmpty && lastDate != today) {
        debugPrint("📅 New day detected ($today). Resetting daily stats...");
        await _performDailyReset(lastDate);
      } else {
        if (lastDate.isEmpty) {
          await prefs.setString('last_reset_date', today);
        }
        // Load stored data for the current day
        steps.value = prefs.getInt('daily_steps_accumulated') ?? 0;
        duration.value = prefs.getInt('daily_duration_accumulated') ?? 0;
        sleepScore.value = prefs.getInt('sleep_score') ?? 0;
        timeInBed.value = prefs.getInt('time_in_bed') ?? 0;
        wakeCount.value = prefs.getInt('wake_count') ?? 0;
        wakeDuration.value = prefs.getInt('wake_duration') ?? 0;
        sleepLatency.value = prefs.getInt('sleep_latency') ?? 0;
        totalSleep.value = prefs.getInt('total_sleep') ?? 0;
        
        // Recalculate derived metrics
        calories.value = CalorieCalculator.calculateCalories(
          steps: steps.value,
          weightKg: _userWeight,
          heightCm: _userHeight,
        );
        distance.value = _calculateDistance(steps.value, _userHeight);
        
        debugPrint("📊 Daily stats restored: Steps:${steps.value}, Dur:${duration.value}, Cal:${calories.value.toStringAsFixed(1)}");
      }
    } catch (e) {
      debugPrint("Error initializing daily stats: $e");
    }
  }

  Future<void> _saveSleepData(String key, int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(key, value);
  }

  void _updateTotalSleep() {
    // Total Sleep = Time in Bed - Sleep Latency - Wake Duration
    // Ensuring it doesn't go negative
    totalSleep.value =
        (timeInBed.value - sleepLatency.value - wakeDuration.value)
            .clamp(0, 1440);
    _saveSleepData('total_sleep', totalSleep.value);
    debugPrint("🧮 Calculated Total Sleep: ${totalSleep.value} mins");
  }

  void _calculateSleepScore() {
    // Weighted Sleep Score Calculation (0-100)
    // 40% Sleep Efficiency + 30% Duration + 15% Latency + 15% Wake Count
    
    if (timeInBed.value == 0) {
      sleepScore.value = 0;
      _saveSleepData('sleep_score', 0);
      return;
    }

    // 1. Sleep Efficiency Score (40 points max)
    final efficiency = (totalSleep.value / timeInBed.value) * 100;
    final efficiencyScore = (efficiency.clamp(0, 100) * 0.4).round();

    // 2. Duration Score (30 points max)
    // Optimal: 420-540 mins (7-9 hours)
    double durationScore;
    if (totalSleep.value >= 420 && totalSleep.value <= 540) {
      durationScore = 30.0; // Perfect range
    } else if (totalSleep.value < 420) {
      // Penalize short sleep
      durationScore = (totalSleep.value / 420 * 30).clamp(0, 30);
    } else {
      // Penalize oversleeping (diminishing returns after 9h)
      final excess = totalSleep.value - 540;
      durationScore = (30 - (excess / 60 * 5)).clamp(0, 30);
    }

    // 3. Latency Score (15 points max)
    // Ideal: < 15 mins, Acceptable: < 30 mins
    double latencyScore;
    if (sleepLatency.value <= 15) {
      latencyScore = 15.0;
    } else if (sleepLatency.value <= 30) {
      latencyScore = 15 - ((sleepLatency.value - 15) / 15 * 7.5);
    } else {
      latencyScore = (15 - (sleepLatency.value - 30) / 10).clamp(0, 7.5);
    }

    // 4. Wake Score (15 points max)
    // Ideal: 0-2 wakes, Acceptable: 3-5 wakes
    double wakeScore;
    if (wakeCount.value <= 2) {
      wakeScore = 15.0;
    } else if (wakeCount.value <= 5) {
      wakeScore = 15 - ((wakeCount.value - 2) * 3.0);
    } else {
      wakeScore = (15 - (wakeCount.value - 5) * 2.0).clamp(0, 6);
    }

    // Final Score
    final finalScore = (efficiencyScore + durationScore + latencyScore + wakeScore)
        .round()
        .clamp(0, 100);
    
    sleepScore.value = finalScore;
    _saveSleepData('sleep_score', finalScore);
    debugPrint("⭐ Calculated Sleep Score: $finalScore (Eff:$efficiencyScore, Dur:${durationScore.round()}, Lat:${latencyScore.round()}, Wake:${wakeScore.round()})");
  }

  Future<void> _handleRingSteps(int ringValue) async {
    if (ringValue == 0) return; // Ignore zero values if sent as heartbeat

    // Purely additive logic: total = prev + current
    steps.value += ringValue;
    debugPrint("👟 Cumulative Steps: ${steps.value} (Added +$ringValue)");

    await _saveLocalDailySteps(steps.value);

    // Update calories and distance
    calories.value = CalorieCalculator.calculateCalories(
      steps: steps.value,
      weightKg: _userWeight,
      heightCm: _userHeight,
    );
    distance.value = _calculateDistance(steps.value, _userHeight);
  }

  Future<void> _saveLocalDailySteps(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_steps_accumulated', count);
    // Also check reset here in case app stays open across midnight
    _checkDailyReset();
  }

  // --- Daily Reset & History Logic ---

  Future<void> _checkDailyReset() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    final lastReset = prefs.getString('last_reset_date') ?? '';

    if (lastReset.isNotEmpty && lastReset != today) {
      debugPrint("📅 New day detected ($today). Performing daily reset...");
      await _performDailyReset(lastReset);
    } else if (lastReset.isEmpty) {
      await prefs.setString('last_reset_date', today);
    }
  }

  Future<void> _performDailyReset(String lastDate) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // 1. Collect final stats for the finished day
      final dailySummary = {
        'date': lastDate,
        'steps': steps.value,
        'calories': calories.value,
        'distance': distance.value,
        'duration': duration.value,
        'sleep_score': sleepScore.value,
        'total_sleep': totalSleep.value,
      };

      // 2. Save to local history list
      List<String> history = prefs.getStringList('history_logs') ?? [];
      history.add(jsonEncode(dailySummary));
      await prefs.setStringList('history_logs', history);

      // 3. Sync to backend via ApiService
      try {
        await ApiService.instance.syncActivity([dailySummary]);
        debugPrint("☁️ Daily stats synced to backend for $lastDate");
      } catch (e) {
        debugPrint("⚠️ Backend sync failed during reset: $e. Data saved locally.");
      }

      // 4. Reset live metrics
      steps.value = 0;
      calories.value = 0.0;
      distance.value = 0.0;
      duration.value = 0;
      // Sleep metrics reset
      sleepScore.value = 0;
      totalSleep.value = 0;
      timeInBed.value = 0;
      wakeCount.value = 0;
      wakeDuration.value = 0;
      sleepLatency.value = 0;

      // 5. Clear accumulated values in prefs
      await prefs.setInt('daily_steps_accumulated', 0);
      await prefs.setInt('daily_duration_accumulated', 0);
      await prefs.setInt('sleep_score', 0);
      await prefs.setInt('total_sleep', 0);
      await prefs.setInt('time_in_bed', 0);
      await prefs.setInt('wake_count', 0);
      await prefs.setInt('wake_duration', 0);
      await prefs.setInt('sleep_latency', 0);
      
      // 6. Update last reset date to today
      final today = DateTime.now().toIso8601String().split('T')[0];
      await prefs.setString('last_reset_date', today);
      
      debugPrint("✅ Daily reset complete for $today");
    } catch (e) {
      debugPrint("❌ Error during daily reset: $e");
    }
  }

  Future<List<Map<String, dynamic>>> getHistoryLogs() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('history_logs') ?? [];
    return logs.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
  }

  Future<List<Map<String, dynamic>>> getActivityGraphData(String period) async {
    final history = await getHistoryLogs();
    
    // Add today's live data
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    final todayData = {
      'date': todayStr,
      'steps': steps.value,
      'calories': calories.value,
      'distance': distance.value,
    };
    
    final fullList = [...history, todayData];
    
    if (period == 'week') {
      // Return last 7 entries
      int start = fullList.length > 7 ? fullList.length - 7 : 0;
      final subList = fullList.sublist(start);
      
      // Map to graph format
      return subList.map((e) {
        final date = DateTime.parse(e['date'] as String);
        final dayName = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][date.weekday - 1];
        return {
          'label': dayName,
          'steps': e['steps'],
          'value': e['steps'], // For compatibility
        };
      }).toList();
    } else {
      // Month: group by week or show last 30 days?
      // For now, let's show last 30 days or all available up to 30
      int start = fullList.length > 30 ? fullList.length - 30 : 0;
      final subList = fullList.sublist(start);
      
      return subList.map((e) {
        final date = DateTime.parse(e['date'] as String);
        return {
          'label': "${date.day}/${date.month}",
          'steps': e['steps'],
          'value': e['steps'],
        };
      }).toList();
    }
  }

  // --- Workout Control ---

  void startWorkout() {
    if (isWorkoutActive.value) return;

    isWorkoutActive.value = true;
    currentWorkoutSeconds.value = 0;
    // currentWorkoutId.value = const Uuid().v4(); // Re-add if Uuid is in pubspec
    currentWorkoutId.value = DateTime.now().millisecondsSinceEpoch.toString(); 

    _workoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      currentWorkoutSeconds.value++;
      
      // Every minute, increment the total daily duration
      if (currentWorkoutSeconds.value % 60 == 0) {
        duration.value++;
        _saveDurationToPrefs();
      }
    });

    debugPrint("🏃 Workout Started: ${currentWorkoutId.value}");
  }

  void stopWorkout() {
    if (!isWorkoutActive.value) return;

    _workoutTimer?.cancel();
    _workoutTimer = null;
    isWorkoutActive.value = false;
    
    debugPrint("🛑 Workout Stopped. Final session time: ${currentWorkoutSeconds.value}s");
    
    // Reset session timer for next time
    currentWorkoutSeconds.value = 0;
    currentWorkoutId.value = null;
  }

  Future<void> _saveDurationToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_duration_accumulated', duration.value);
  }
}
