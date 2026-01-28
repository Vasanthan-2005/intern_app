import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import '../services/firmware_update_service.dart';
import '../services/ring_service.dart';
import '../services/theme_service.dart';
import '../services/device_service.dart';

class SettingsPage extends StatefulWidget {
  final BluetoothDevice? device;
  final bool isTab;
  const SettingsPage({super.key, this.device, this.isTab = false});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _appVersion = "Loading...";
  String _buildNumber = "";
  BluetoothDevice? _targetDevice;

  // Firmware Update State
  bool _isCheckingUpdate = false;
  bool _updateAvailable = false;
  Map<String, dynamic>? _latestFirmwareInfo;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  File? _downloadedFirmwareFile;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _targetDevice = widget.device;
    // Attempt to get device from RingService if not passed
    if (_targetDevice == null) {
      _targetDevice = RingService.instance.device;
    }
    
    // Refresh firmware version if it's unknown and we are connected/have a device reference via RingService
    if (RingService.instance.firmwareVersion.value == "Unknown") {
       RingService.instance.refreshFirmwareVersion();
    }
    
    // Also fetch stored version from backend as fallback
    _fetchStoredFirmwareVersion();
  }

  Future<void> _fetchStoredFirmwareVersion() async {
    if (_targetDevice == null) return;
    final storedVer = await DeviceService.instance.getStoredFirmwareVersion(_targetDevice!.remoteId.toString());
    if (storedVer != null && RingService.instance.firmwareVersion.value == "Unknown") {
       // Update the RingService value temporarily (or just local state? RingService is singleton)
       // Better to update RingService so it reflects globally
       RingService.instance.firmwareVersion.value = storedVer;
    }
  }

  Future<void> _loadAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    setState(() {
      _appVersion = info.version;
      _buildNumber = info.buildNumber;
    });
  }

  Future<void> _pickAndFlashFirmware() async {
    // If no device passed, try to use RingService's current connection if possible,
    // but the API doesn't expose it publically yet. We might need to passed it from ProfilePage.
    if (_targetDevice == null) {
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(content: Text("No device connected for update")),
       );
       return;
    }

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['bin', 'img', 'zip'],
      );

      if (result != null) {
        File file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        
        // Start Update
        // Initialize Manager and Start Update
        debugPrint("Starting OTA for ${_targetDevice!.remoteId}");
        try {
          await FirmwareUpdateService.instance.setup(_targetDevice!);
          await FirmwareUpdateService.instance.updateFirmware(
            bytes,
            (prog) {
              debugPrint("OTA Progress: $prog%");
            },
          );
          
          if (context.mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
               const SnackBar(
                 content: Text("Firmware Update Successful"),
                 backgroundColor: Colors.green,
               ),
             );
          }
        } catch (e) {
             debugPrint("OTA Error in callback: $e");
             if (context.mounted) {
               ScaffoldMessenger.of(context).showSnackBar(
                 SnackBar(
                   content: Text("Update Failed: $e"),
                   backgroundColor: Colors.red,
                 ),
               );
             }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("File pick error: $e")),
      );
    }
  }

  Future<void> _checkForUpdate() async {
    if (_targetDevice == null) return;
    
    setState(() {
      _isCheckingUpdate = true;
      _updateAvailable = false;
      _latestFirmwareInfo = null;
    });

    // Use current device ID from RingService or device
    final deviceId = _targetDevice!.remoteId.toString();
    final result = await DeviceService.instance.checkForFirmwareUpdate(deviceId);

    if (mounted) {
      setState(() {
        _isCheckingUpdate = false;
        if (result != null) {
          _updateAvailable = result['update_available'] == true;
          _latestFirmwareInfo = result;
          if (!_updateAvailable) {
             ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Firmware is up to date")));
          }
        } else {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to check for updates")));
        }
      });
    }
  }

  Future<void> _downloadUpdate() async {
    if (_latestFirmwareInfo == null || _latestFirmwareInfo!['download_url'] == null) return;

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });

    final url = _latestFirmwareInfo!['download_url'];
    final file = await DeviceService.instance.downloadFirmware(url, (progress) {
      if (mounted) setState(() => _downloadProgress = progress);
    });

    if (mounted) {
      setState(() {
        _isDownloading = false;
        if (file != null) {
          _downloadedFirmwareFile = file;
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Download Complete. Ready to Install.")));
        } else {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Download Failed")));
        }
      });
    }
  }

  Future<void> _startOTAWithDownloadedFile() async {
    if (_downloadedFirmwareFile == null || _targetDevice == null) return;
    
    List<int> bytes = [];

    // Check if zip
    if (_downloadedFirmwareFile!.path.toLowerCase().endsWith('.zip')) {
        debugPrint("📦 Unzipping firmware: ${_downloadedFirmwareFile!.path}");
        try {
           final rawBytes = await _downloadedFirmwareFile!.readAsBytes();
           final archive = ZipDecoder().decodeBytes(rawBytes);
           
           // Find first .bin file
           final binFile = archive.files.firstWhere(
             (file) => file.name.toLowerCase().endsWith('.bin'),
             orElse: () => throw Exception("No .bin file found in zip"),
           );
           
           if (binFile.isFile) {
             bytes = binFile.content as List<int>;
             debugPrint("📄 Found binary: ${binFile.name} (${bytes.length} bytes)");
           } else {
             throw Exception("Found .bin entry is not a file");
           }
        } catch (e) {
           ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Unzip failed: $e")));
           return;
        }
    } else {
       bytes = await _downloadedFirmwareFile!.readAsBytes();
    }
    
    try {
      await FirmwareUpdateService.instance.setup(_targetDevice!);
      await FirmwareUpdateService.instance.updateFirmware(
        bytes,
        (prog) {
          debugPrint("OTA Progress: $prog%");
        },
      );
      
      if (context.mounted) {
         ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(
             content: Text("Firmware Update Successful"),
             backgroundColor: Colors.green,
           ),
         );
         // Reset state after success
         setState(() {
           _downloadedFirmwareFile = null;
           _updateAvailable = false;
           _latestFirmwareInfo = null;
         });
         
         // Sync new version to backend
         if (_targetDevice != null && _latestFirmwareInfo != null) {
              final newVer = _latestFirmwareInfo!['latest_version'] ?? "Unknown";
              debugPrint("🚀 Syncing new version to backend: $newVer");
              
              DeviceService.instance.registerDevice(
                deviceId: _targetDevice!.remoteId.toString(),
                name: _targetDevice!.platformName, 
                type: "smart_ring",
                firmwareVersion: newVer,
              );
              
              // Update local state in RingService
              RingService.instance.firmwareVersion.value = newVer;
         }
      }
    } catch (e) {
         debugPrint("OTA Error: $e");
         if (context.mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(
               content: Text("Update Failed: $e"),
               backgroundColor: Colors.red,
             ),
           );
         }
    }
  }

  bool _vibrationEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.onBackground),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          "Device",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Connection Status Section
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.battery,
              builder: (context, battery, _) {
                return _buildSimpleRow("Battery", "$battery%");
              },
            ),
            const SizedBox(height: 20),
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.statusMessage,
              builder: (context, status, _) {
                bool isConnected = status.contains("Connected") || status.contains("Heart Rate");
                return _buildSimpleRow("Bluetooth", isConnected ? "Connected" : "Disconnected", 
                  valueColor: isConnected ? null : Colors.red);
              },
            ),
            
            const SizedBox(height: 32),
            _sectionHeader("Settings"),
            const SizedBox(height: 16),
            
            // Firmware Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Firmware update", style: Theme.of(context).textTheme.bodyLarge),
                ElevatedButton(
                  onPressed: _isCheckingUpdate || _isDownloading ? null : _checkForUpdate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  child: Text(_isCheckingUpdate ? "..." : "Update"),
                ),
              ],
            ),
            
            // Update Progress / State (keep existing logic but minimal UI)
            if (_isDownloading || _updateAvailable || _downloadedFirmwareFile != null)
              _buildUpdateUI(),

            const SizedBox(height: 12),
            
            // Vibration Switch
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Vibration", style: Theme.of(context).textTheme.bodyLarge),
                Switch(
                  value: _vibrationEnabled,
                  onChanged: (val) {
                    setState(() => _vibrationEnabled = val);
                  },
                  activeColor: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),

            const SizedBox(height: 32),
            _sectionHeader("Device info"),
            const SizedBox(height: 16),
            
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.deviceName,
              builder: (context, name, _) => _buildSimpleRow("Device name", name),
            ),
            const SizedBox(height: 24),
            _buildSimpleRow("Serial number", "1234567890"),
            const SizedBox(height: 24),
            _buildSimpleRow("Model", "Vital"),
            const SizedBox(height: 24),
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.firmwareVersion,
              builder: (context, version, _) => _buildSimpleRow("Software version", version),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleRow(String title, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                color: valueColor ?? Theme.of(context).colorScheme.onBackground,
              ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
    );
  }

  Widget _buildUpdateUI() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
           if (_isDownloading)
              Column(
                children: [
                  LinearProgressIndicator(value: _downloadProgress),
                  const SizedBox(height: 8),
                  Text("Downloading... ${(_downloadProgress * 100).toInt()}%"),
                ],
              )
           else if (_downloadedFirmwareFile != null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _startOTAWithDownloadedFile,
                  child: const Text("Install Update"),
                ),
              )
           else if (_updateAvailable)
              Text("New version ${_latestFirmwareInfo?['latest_version']} available!", 
                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
