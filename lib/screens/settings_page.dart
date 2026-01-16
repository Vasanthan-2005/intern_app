import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'dart:io';
import '../services/firmware_update_service.dart';
import '../services/ring_service.dart';
import '../services/theme_service.dart';

class SettingsPage extends StatefulWidget {
  final BluetoothDevice? device;
  const SettingsPage({super.key, this.device});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _appVersion = "Loading...";
  String _buildNumber = "";
  BluetoothDevice? _targetDevice;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _targetDevice = widget.device;
    // Attempt to get device from RingService if not passed
    if (_targetDevice == null) {
      _targetDevice = RingService.instance.device;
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
        } catch (e) {
             debugPrint("OTA Error in callback: $e");
             if (context.mounted) {
               ScaffoldMessenger.of(context).showSnackBar(
                 SnackBar(content: Text("Update Failed: $e")),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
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
            _sectionHeader("Firmware"),
            
            ValueListenableBuilder<bool>(
              valueListenable: FirmwareUpdateService.instance.isUpdating,
              builder: (context, isUpdating, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isUpdating)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.primary,
                            side: BorderSide(color: Theme.of(context).colorScheme.primary),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.system_update),
                          label: const Text("Update Firmware (OTA)"),
                          onPressed: _pickAndFlashFirmware,
                        ),
                      ),
                    
                    if (isUpdating) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(), 
                      // Real progress bar from service
                      const SizedBox(height: 8),
                      ValueListenableBuilder<double>(
                         valueListenable: FirmwareUpdateService.instance.progress,
                         builder: (ctx, prog, _) => LinearProgressIndicator(value: prog, minHeight: 6),
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<String>(
                        valueListenable: FirmwareUpdateService.instance.status,
                        builder: (ctx, status, _) => Text(
                          status,
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: FirmwareUpdateService.instance.cancel,
                        child: const Text("Cancel Update", style: TextStyle(color: Colors.red)),
                      )
                    ]
                  ],
                );
              },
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
