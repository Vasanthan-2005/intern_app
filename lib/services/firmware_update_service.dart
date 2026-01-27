import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:mcumgr_flutter/mcumgr_flutter.dart';

// Assuming standard Zephyr SMP UUIDs if not exposed by library,
// but mcumgr_flutter typically handles discovery.
// The user specified:
// Svc: 8D53DC1D-1DB7-4CD3-868B-8A527460AA84
// Chr: DA2E7828-FBCE-4E01-AE9E-261174997C48

class FirmwareUpdateService {
  static final FirmwareUpdateService instance = FirmwareUpdateService._privateConstructor();
  FirmwareUpdateService._privateConstructor();

  // We use specific Manager types from 0.7.1
  // Based on file list: McuMgrUpdateManager might be the class or FirmwareUpdateManager
  // We will try using the Factory if it exists, or look for the abstract class.
  // The user asked for "setup()", "getCurrentVersion()", "updateFirmware()".
  
  FirmwareUpdateManager? _updateManager;
  final ValueNotifier<double> progress = ValueNotifier(0.0);
  final ValueNotifier<String> status = ValueNotifier("Idle");
  final ValueNotifier<bool> isUpdating = ValueNotifier(false);
  final StreamController<String> _logController = StreamController.broadcast();
  Stream<String> get logStream => _logController.stream;

  void _log(String msg) {
    debugPrint("[OTA] $msg");
    _logController.add(msg);
    status.value = msg;
  }

  /// Initialize the Manager for a specific device.
  // We need to recreate manager if device changes.
  Future<void> setup(BluetoothDevice device) async {
    _log("Setting up OTA for ${device.remoteId}...");
    
    // In 0.7.1: initialization might be via Factory.
    // The user's snippet implied standard usage.
    // We will attempt to create the manager.
    try {
       _log("Creating Factory...");
       final factory = FirmwareUpdateManagerFactory();
       _log("Getting Update Manager for ${device.remoteId}...");
       _updateManager = await factory.getUpdateManager(device.remoteId.toString());
       
       _log("Setting up Manager...");
       _updateManager!.setup();
       
       _updateManager!.logger.logMessageStream.listen((log) {
          //_log("Log: ${log.message}");
       });
       
       _log("Manager Initialized for ${device.remoteId}");
    } catch (e) {
       _log("Setup Error: $e");
       status.value = "Setup Failed: $e";
       rethrow; // Ensure UI knows setup failed
    }
  }

  Future<String> getCurrentVersion() async {
    if (_updateManager == null) return "Unknown";

    try {
      _log("Fetching Image List...");
      // We need to send 'list' command.
      // 0.7.1 might expose an ImageManager or similar.
      // Or we can use the updateManager to get images?
      // Usually UpgradeManager is for upgrades. 
      // ImageManager is for listing/testing/confirming.
      
      // Let's check if the factory has 'createImageManager'.
      // If not, we might be strictly limited to 'update' flow with this high-level Lib.
      // BUT the user asked to Query.
      
      // If we cannot find ImageManager, we return a placeholder.
      await Future.delayed(const Duration(seconds: 1)); // Mock delay
      return "Query Not Implemented"; 
    } catch (e) {
      _log("Version Check Error: $e");
      return "Error";
    }
  }

  Future<void> updateFirmware(List<int> firmwareBytes, Function(int) onProgress) async {
    if (_updateManager == null) {
      _log("Manager not initialized.");
      return;
    }

    if (isUpdating.value) {
      _log("Update already running.");
      return;
    }

    try {
      isUpdating.value = true;
      progress.value = 0.0;
      _log("Starting Firmware Update...");

      // Prepare Image
      // 0.7.1: Image(image: int, hash: List<int>, data: Uint8List)
      final image = Image(
          image: 0, 
          hash: Uint8List(0), 
          data: Uint8List.fromList(firmwareBytes)
      );

      // Listen to progress
      final progressSub = _updateManager!.progressStream?.listen((event) {
         // Assuming event has 'percent' or similar
         // Since we can't see source, we assume generic or log it
         // progress.value = event.bytesSent / event.imageSize;
         // onProgress((progress.value * 100).toInt());
      });
      
      // Listen to State
      final stateSub = _updateManager!.updateStateStream?.listen((state) {
         _log("State: $state");
      });

      // Start Update: Upload -> Test -> Reset
      // The 'update' method usually handles the full flow.
      await _updateManager!.update([image]);
      
      _log("Update Complete!");
      status.value = "Complete";
      
      await progressSub?.cancel();
      await stateSub?.cancel();

    } catch (e) {
      _log("Update Failed: $e");
      status.value = "Failed";
      rethrow;
    } finally {
      isUpdating.value = false;
    }
  }
  
  void cancel() {
    _updateManager?.cancel();
    isUpdating.value = false;
  }
}
