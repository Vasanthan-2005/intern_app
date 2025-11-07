import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/auth_service.dart';
import '../widgets/custom_button.dart';
import '../services/ring_service.dart';

class HomePage extends StatefulWidget {
  final BluetoothDevice device;
  const HomePage({super.key, required this.device});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? user;

  @override
  void initState() {
    super.initState();
    _loadUser();
    // connect to ring (heart rate + steps + sleep + battery handled in RingService)
    RingService.instance.connectToDevice(widget.device);
  }

  Future<void> _loadUser() async {
    try {
      final u = await AuthService.instance.me();
      if (mounted) setState(() => user = u);
    } catch (_) {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  @override
  void dispose() {
    RingService.instance.disconnect();
    super.dispose();
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good morning";
    if (hour < 17) return "Good afternoon";
    return "Good evening";
  }

  Widget _infoCard(String title, String value,
      {String suffix = "", bool isLarge = false, Color? color}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 6),
          Text(
            "$value$suffix",
            style: TextStyle(
              fontSize: isLarge ? 22 : 18,
              fontWeight: FontWeight.bold,
              color: color ?? Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fullName = (user != null)
        ? "${user!['first_name'] ?? ''} ${user!['last_name'] ?? ''}"
        : "Fetching...";

    return Scaffold(
      backgroundColor: const Color(0xfff9f9f9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Image.asset("assets/images/ring_logo.png", height: 32),
            const SizedBox(width: 8),
            // Show device name from RingService (fallback to discovered device name or ID)
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.deviceName,
              builder: (context, name, _) {
                final bool nameIsValid =
                    name.isNotEmpty && name != "Unknown Device";
                String fallback = "";

                // Try common fallbacks from BluetoothDevice:
                // prefer `widget.device.name` if available, otherwise use device id string.
                try {
                  // Many flutter BLE libs expose .name or .id — attempt both safely.
                  final deviceNameFromDevice =
                  (widget.device.name != null && widget.device.name!.isNotEmpty)
                      ? widget.device.name!
                      : widget.device.id.toString();
                  fallback = deviceNameFromDevice;
                } catch (_) {
                  fallback = widget.device.id.toString();
                }

                final displayName = nameIsValid ? name : (fallback.isNotEmpty ? fallback : "Depixel Ring");

                return Text(
                  displayName,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            tooltip: "Logout",
            onPressed: _logout,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// Profile
            Row(
              children: [
                const CircleAvatar(
                  radius: 35,
                  backgroundImage: AssetImage("assets/images/profile.png"),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _getGreeting(),
                      style: const TextStyle(color: Colors.purple),
                    ),
                    if (user != null)
                      Text(
                        "Email: ${user!['email'] ?? '-'}",
                        style: const TextStyle(color: Colors.black54),
                      ),
                  ],
                )
              ],
            ),

            const SizedBox(height: 16),

            // Live status from RingService
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.statusMessage,
              builder: (_, status, __) => Text(
                "Status: ${status ?? 'Disconnected'}",
                style: const TextStyle(color: Colors.grey),
              ),
            ),

            const SizedBox(height: 24),

            /// Activity Section (Heart Rate + Steps)
            _sectionTitle("Activity"),
            Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: RingService.instance.heartRate,
                    builder: (_, bpm, __) => _infoCard(
                      "Heart Rate",
                      "$bpm",
                      suffix: " bpm",
                      isLarge: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: RingService.instance.steps,
                    builder: (_, s, __) => _infoCard(
                      "Steps",
                      "$s",
                      isLarge: true,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            /// Sleep Section
            _sectionTitle("Sleep"),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.sleepScore,
              builder: (_, score, __) => _infoCard(
                "Sleep Score",
                "$score",
                isLarge: true,
              ),
            ),

            const SizedBox(height: 24),

            /// Ring Section (Battery)
            _sectionTitle("Ring"),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.battery,
              builder: (_, batt, __) => _infoCard(
                "Battery",
                "$batt",
                suffix: "%",
                isLarge: true,
              ),
            ),

            const SizedBox(height: 32),

            /// View More Button
            CustomButton(
              text: "View More Insights",
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    try {
      await AuthService.instance.logout();
    } catch (_) {}
    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Logged out successfully"),
        backgroundColor: Colors.green,
      ),
    );
  }
}
