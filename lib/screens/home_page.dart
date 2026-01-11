import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/auth_service.dart';
import '../services/ring_service.dart';

class HomePage extends StatefulWidget {
  final BluetoothDevice device;
  final VoidCallback? onHeartRateTap;
  final VoidCallback? onSleepTap;

  const HomePage(
      {super.key, required this.device, this.onHeartRateTap, this.onSleepTap});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? user;

  @override
  void initState() {
    super.initState();
    _checkProfileAndLoad();
  }

  Future<void> _checkProfileAndLoad() async {
    try {
      // First check if profile is complete
      final isComplete = await AuthService.instance.isProfileComplete();
      if (!mounted) return;

      if (!isComplete) {
        // Profile is not complete, redirect to Details page
        try {
          final u = await AuthService.instance.me();
          if (!mounted) return;
          final userId = u['user_id'] ?? u['id'];
          final verificationToken = u['verification_token'] ?? u['token'];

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
            Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
          }
        }
        return;
      }

      // Profile is complete, load user and connect to device
      final u = await AuthService.instance.me();
      if (mounted) {
        setState(() => user = u);
        // connect to ring (heart rate + steps + sleep + battery handled in RingService)
        RingService.instance.connectToDevice(widget.device);
      }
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
      {String suffix = "",
      bool isLarge = false,
      Color? color,
      IconData? icon}) {
    // Subtle fade-in only, no transform
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
      child: Card(
        key: ValueKey('$title$value'),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (icon != null)
                    Icon(
                      icon,
                      color: color ?? Theme.of(context).colorScheme.primary,
                      size: 18,
                    )
                  else
                    const SizedBox.shrink(),
                  if (icon != null) const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w400,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                "$value$suffix",
                style: TextStyle(
                  fontSize: isLarge ? 24 : 20,
                  fontWeight: FontWeight.w600,
                  color: color ?? Theme.of(context).colorScheme.primary,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w500,
              letterSpacing: 0,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fullName = (user != null)
        ? "${user!['first_name'] ?? ''} ${user!['last_name'] ?? ''}"
        : "Fetching...";

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(35),
              ),
              child: Image.asset("assets/images/ring_logo.png", height: 34),
            ),
            const SizedBox(width: 12),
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
                  final deviceName = widget.device.name;
                  final deviceNameFromDevice = deviceName.isNotEmpty
                      ? deviceName
                      : widget.device.id.toString();
                  fallback = deviceNameFromDevice;
                } catch (_) {
                  fallback = widget.device.id.toString();
                }

                final displayName = nameIsValid
                    ? name
                    : (fallback.isNotEmpty ? fallback : "Depixel Ring");

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    displayName,
                    key: ValueKey(displayName),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.bluetooth_connected,
              color: Theme.of(context).colorScheme.primary,
            ),
            tooltip: "Disconnect Ring",
            onPressed: _disconnectDevice,
          ),
          IconButton(
            icon: Icon(
              Icons.logout,
              color: Theme.of(context).colorScheme.error,
            ),
            tooltip: "Logout",
            onPressed: _logout,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// Profile
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withOpacity(0.15),
                      width: 1,
                    ),
                  ),
                  child: ClipOval(
                    child: (user != null &&
                            user!['profile_picture_url'] != null &&
                            user!['profile_picture_url'].toString().isNotEmpty)
                        ? Image.network(
                            user!['profile_picture_url'],
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceVariant,
                                child: const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Image.asset(
                                "assets/images/profile.png",
                                fit: BoxFit.cover,
                              );
                            },
                          )
                        : Image.asset(
                            "assets/images/profile.png",
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _getGreeting(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      if (user != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            user!['email'] ?? '-',
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Live status from RingService
            ValueListenableBuilder<String>(
              valueListenable: RingService.instance.statusMessage,
              builder: (_, status, __) {
                final isConnected = status.toLowerCase().contains('connected');
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isConnected
                        ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
                        : Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: isConnected
                          ? Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.2)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isConnected
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          status,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: isConnected
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                    fontWeight: FontWeight.w400,
                                  ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 32),

            /// Activity Section (Heart Rate + Steps)
            _sectionTitle("Activity"),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onHeartRateTap,
                    child: ValueListenableBuilder<int>(
                      valueListenable: RingService.instance.heartRate,
                      builder: (_, bpm, __) => _infoCard(
                        "Heart Rate",
                        "$bpm",
                        suffix: " bpm",
                        isLarge: true,
                        color:
                            Theme.of(context).colorScheme.error, // Medical red
                        icon: Icons.favorite,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/activity'),
                    child: ValueListenableBuilder<int>(
                      valueListenable: RingService.instance.steps,
                      builder: (_, s, __) => _infoCard(
                        "Steps",
                        "$s",
                        isLarge: true,
                        color: Theme.of(context).colorScheme.primary,
                        icon: Icons.directions_walk,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            /// Sleep Section
            _sectionTitle("Sleep"),
            GestureDetector(
              onTap: widget.onSleepTap ??
                  () {
                    // Fallback: navigate to sleep route if callback not provided
                    Navigator.pushNamed(
                      context,
                      '/sleep',
                      arguments: widget.device,
                    );
                  },
              child: ValueListenableBuilder<int>(
                valueListenable: RingService.instance.sleepScore,
                builder: (_, score, __) => _infoCard(
                  "Sleep Score",
                  "$score",
                  isLarge: true,
                  color: Theme.of(context).colorScheme.primary,
                  icon: Icons.bedtime,
                ),
              ),
            ),

            const SizedBox(height: 24),

            /// Ring Section (Battery)
            _sectionTitle("Ring"),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.battery,
              builder: (_, batt, __) {
                final batteryColor = batt > 50
                    ? Theme.of(context).colorScheme.primary
                    : batt > 20
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Theme.of(context).colorScheme.error;
                return _infoCard(
                  "Battery",
                  "$batt",
                  suffix: "%",
                  isLarge: true,
                  color: batteryColor,
                  icon: Icons.battery_charging_full,
                );
              },
            ),

            const SizedBox(height: 24),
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

  Future<void> _disconnectDevice() async {
    await RingService.instance.disconnect();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/bluetooth', (_) => false);
  }
}
