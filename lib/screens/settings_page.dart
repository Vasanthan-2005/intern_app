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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        title: const Text("Settings"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // App Info Section
            _sectionHeader("App Information"),
            _infoTile("App Version", "$_appVersion ($_buildNumber)"),
            
            // Firmware Version
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.firmwareVersion,
              builder: (context, fwVer, _) {
                 if (fwVer == "Unknown" && _targetDevice == null) {
                    return const SizedBox.shrink(); // Don't show if disconnected
                 }
                 return Padding(
                   padding: const EdgeInsets.only(top: 16),
                   child: _infoTile("Firmware Version", fwVer),
                 );
              },
            ),
            
            const SizedBox(height: 32),

            // Theme Section
            _sectionHeader("Appearance"),

            AnimatedBuilder(
              animation: ThemeService.instance,
              builder: (context, _) {
                final isDark = ThemeService.instance.isDarkMode;
                return Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  child: SwitchListTile(
                    title: const Text("Dark Mode"),
                    secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode),
                    value: isDark,
                    onChanged: (val) {
                      ThemeService.instance.toggleTheme();
                    },
                  ),
                );
              }
            ),

            const SizedBox(height: 32),

            // Firmware Update Section
            // Firmware Update Section
            _sectionHeader("Firmware"),
            
            // Check For Update / Download / Install UI
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   // 1. Status Text
                   if (_isCheckingUpdate)
                      const Row(children: [CircularProgressIndicator.adaptive(), SizedBox(width: 16), Text("Checking for updates...")])
                   else if (_isDownloading)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Downloading Update...", style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: _downloadProgress),
                          const SizedBox(height: 4),
                          Text("${(_downloadProgress * 100).toInt()}%"),
                        ],
                      )
                   else if (_downloadedFirmwareFile != null)
                      Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Ready to Install: ${_latestFirmwareInfo?['latest_version']}", style: const TextStyle(fontWeight: FontWeight.bold)),
                                if (_latestFirmwareInfo?['mandatory'] == true)
                                  const Text("Mandatory Update", style: TextStyle(color: Colors.red, fontSize: 10)),
                              ],
                            ),
                          ),
                        ],
                      )
                   else if (_updateAvailable)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("New Version Available: ${_latestFirmwareInfo?['latest_version']}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                          if (_latestFirmwareInfo?['release_notes'] != null)
                             Padding(
                               padding: const EdgeInsets.only(top: 4, bottom: 8),
                               child: Text(_latestFirmwareInfo!['release_notes'], style: const TextStyle(fontSize: 12)),
                             ),
                        ],
                      )
                   else 
                      const Text("Firmware is up to date"),

                   const SizedBox(height: 16),

                   // 2. Action Buttons
                   ValueListenableBuilder<bool>(
                      valueListenable: FirmwareUpdateService.instance.isUpdating,
                      builder: (context, isUpdating, _) {
                         if (isUpdating) {
                           return Column(
                              children: [
                                const LinearProgressIndicator(),
                                const SizedBox(height: 8),
                                ValueListenableBuilder<double>(
                                   valueListenable: FirmwareUpdateService.instance.progress,
                                   builder: (ctx, prog, _) => LinearProgressIndicator(value: prog, minHeight: 6),
                                ),
                                const SizedBox(height: 8),
                                ValueListenableBuilder<String>(
                                  valueListenable: FirmwareUpdateService.instance.status,
                                  builder: (ctx, status, _) => Text(status, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                ),
                                TextButton(
                                  onPressed: FirmwareUpdateService.instance.cancel,
                                  child: const Text("Cancel Update", style: TextStyle(color: Colors.red)),
                                )
                              ],
                           );
                         }

                         if (_isCheckingUpdate || _isDownloading) return const SizedBox.shrink();

                         if (_downloadedFirmwareFile != null) {
                            return SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                                icon: const Icon(Icons.system_update),
                                label: const Text("Update Firmware Now"),
                                onPressed: _startOTAWithDownloadedFile,
                              ),
                            );
                         }

                         if (_updateAvailable) {
                            return SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.download),
                                label: const Text("Download Update"),
                                onPressed: _downloadUpdate,
                              ),
                            );
                         }

                         return SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: _checkForUpdate, 
                              child: const Text("Check for Updates")
                            ),
                         );
                      }
                   ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _infoTile(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color, // Dynamic card color
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          Text(
            value, 
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).textTheme.titleMedium?.color
            ),
          ),
        ],
      ),
    );
  }
}
