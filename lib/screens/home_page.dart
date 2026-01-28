import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/auth_service.dart';
import '../services/ring_service.dart';

class HomePage extends StatefulWidget {
  final BluetoothDevice device;
  final VoidCallback? onHeartRateTap;
  final VoidCallback? onSleepTap;
  final VoidCallback? onActivityTap;

  const HomePage(
      {super.key,
      required this.device,
      this.onHeartRateTap,
      this.onSleepTap,
      this.onActivityTap});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? user;

  @override
  void initState() {
    super.initState();
    _checkProfileAndLoad();

    // Listen for profile updates
    AuthService.instance.userProfileNotifier.addListener(_onProfileUpdated);
  }

  void _onProfileUpdated() {
    if (mounted) {
      setState(() {
        user = AuthService.instance.userProfileNotifier.value;
      });
    }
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
    AuthService.instance.userProfileNotifier.removeListener(_onProfileUpdated);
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
    final primaryColor = color ?? Theme.of(context).colorScheme.primary;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Container(
        key: ValueKey('$title$value'),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: primaryColor.withOpacity(0.2),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: Theme.of(context).hintColor,
                  ),
                ),
                if (icon != null)
                  Icon(
                    icon,
                    color: primaryColor,
                    size: 20,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: isLarge ? 36 : 28,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.displayLarge?.color,
                      fontFamily:
                          Theme.of(context).textTheme.bodyLarge?.fontFamily,
                      letterSpacing: -1.0,
                    ),
                  ),
                  if (suffix.isNotEmpty)
                    TextSpan(
                      text: suffix,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.color
                            ?.withOpacity(0.5),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 0, 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).textTheme.titleLarge?.color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Hide Status Bar for immersion (optional, but requested "professional")
    // SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    final fullName = (user != null)
        ? "${user!['first_name'] ?? ''} ${user!['last_name'] ?? ''}"
        : "Welcome";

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
                        _getGreeting(),
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        fullName,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color:
                              Theme.of(context).textTheme.displayMedium?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // Connection Status Pill
            Center(
              child: ValueListenableBuilder<String>(
                valueListenable: RingService.instance.statusMessage,
                builder: (_, status, __) {
                  final isConnected =
                      status.toLowerCase().contains('connected');
                  final color = isConnected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.redAccent;

                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                            isConnected
                                ? Icons.bluetooth_connected
                                : Icons.bluetooth_disabled,
                            color: color,
                            size: 16),
                        const SizedBox(width: 8),
                        Text(
                          status.toUpperCase(),
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 30),

            /// Activity Section (Heart Rate + Steps)
            _sectionTitle("Overview"),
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
                        color: const Color(0xFFFF4081), // Neon Pink
                        icon: Icons.monitor_heart_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onActivityTap ??
                        () => Navigator.pushNamed(context, '/activity'),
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

            /// Sleep & Battery Row
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onSleepTap ??
                        () => Navigator.pushNamed(context, '/sleep',
                            arguments: widget.device),
                    child: ValueListenableBuilder<int>(
                      valueListenable: RingService.instance.sleepScore,
                      builder: (_, score, __) => _infoCard(
                        "Sleep Score",
                        "$score",
                        color: const Color(0xFF7C4DFF), // Deep Purple
                        icon: Icons.bedtime_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: RingService.instance.battery,
                    builder: (_, batt, __) => _infoCard(
                      "Battery",
                      "$batt",
                      suffix: "%",
                      color: const Color(0xFF00E676), // Neon Green
                      icon: Icons.battery_charging_full,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Fitness Track Entry Card
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/fitness-goals'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.fitness_center_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Fitness Track",
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Monitor goals and real-time activity",
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.4),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // AI Health Assistant Button
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/chatbot'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF00E676), // Neon Green
                      Theme.of(context).colorScheme.primary,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E676).withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.health_and_safety,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'AI Doct',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 100), // Bottom padding
          ],
        ),
      ), // SingleChildScrollView
    ); // Scaffold
  }

  // Helper methods like _disconnectDevice and _logout can stay but are not used in UI directly
  // or can be removed if specific buttons are gone.
  // We keep them in case we re-add them elsewhere/profile.

  Future<void> _logout() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // 1. Disconnect BLE device
      await RingService.instance.disconnect();

      // 2. Clear authentication tokens and storage
      await AuthService.instance.logout();

      // 3. Clear user profile notifier
      AuthService.instance.userProfileNotifier.value = null;

      // Close loading dialog
      if (mounted) Navigator.pop(context);

      // 4. Navigate to login page (clear navigation stack)
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/login',
          (route) => false,
        );
      }

      debugPrint("✅ Logout successful");
    } catch (e) {
      // Close loading dialog if still showing
      if (mounted) Navigator.pop(context);

      debugPrint("❌ Logout error: $e");

      // Still navigate to login even if there's an error
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/login',
          (route) => false,
        );
      }
    }
  }

  Future<void> _disconnectDevice() async {
    // Check if device is connected
    if (RingService.instance.device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("No device connected"),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Disconnect Device"),
        content: const Text(
          "Are you sure you want to disconnect from your ring? "
          "You'll need to reconnect to view real-time data.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text("Disconnect"),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      // Disconnect from BLE device
      await RingService.instance.disconnect();

      debugPrint("✅ Device disconnected successfully");

      // Navigate to BLE connect page
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/bluetooth',
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint("❌ Disconnect error: $e");

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to disconnect: $e"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}
