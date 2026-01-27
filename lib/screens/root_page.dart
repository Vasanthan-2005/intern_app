import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'home_page.dart';
import 'heart_rate_page.dart';
import 'payments_page.dart';
import 'profile_page.dart';
import 'sleep_page.dart';
import 'activity_page.dart';
import '../services/auth_service.dart';

class RootPage extends StatefulWidget {
  final BluetoothDevice device;
  const RootPage({super.key, required this.device});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  int _currentIndex = 0;

  List<Widget> _pages = [];
  bool _profileChecked = false;
  bool _profileComplete = false;

  @override
  void initState() {
    super.initState();
    _checkProfileCompletion();
  }

  Future<void> _checkProfileCompletion() async {
    try {
      final isComplete = await AuthService.instance.isProfileComplete();
      if (!mounted) return;

      setState(() {
        _profileComplete = isComplete;
        _profileChecked = true;
      });

      if (!isComplete) {
        // Profile is not complete, redirect to Details page
        try {
          final userData = await AuthService.instance.me();
          if (!mounted) return;
          final userId = userData['user_id'] ?? userData['id'];
          final verificationToken = userData['verification_token'] ?? userData['token'];
          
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

      // Profile is complete, initialize pages
      if (mounted) {
        setState(() {
          _pages = [
            HomePage(
              device: widget.device,
              onHeartRateTap: () => setState(() => _currentIndex = 1),
              onSleepTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SleepPage(device: widget.device),
                  ),
                );
              },
              onActivityTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ActivityPage(isTab: false),
                  ),
                );
              },
            ),
            const HeartRatePage(),
            const PaymentsPage(),
            const ProfilePage(),
          ];
        });
      }
    } catch (_) {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  // Removed _navigateToSleep as it's now a tab

  @override
  Widget build(BuildContext context) {
    if (!_profileChecked || !_profileComplete || _pages.isEmpty) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        body: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      // ✅ Keeps all pages alive, only shows the selected one
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),

      // Minimal bottom navigation - medical-grade
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.transparent,
          selectedItemColor: Theme.of(context).colorScheme.primary,
          unselectedItemColor: Theme.of(context).hintColor.withOpacity(0.4),
          showSelectedLabels: false,
          showUnselectedLabels: false,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined, size: 26),
              activeIcon: Icon(Icons.home_rounded, size: 26),
              label: "Home",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.favorite_border_rounded, size: 26),
              activeIcon: Icon(Icons.favorite_rounded, size: 26),
              label: "Heart Rate",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.credit_card_outlined, size: 26),
              activeIcon: Icon(Icons.credit_card_rounded, size: 26),
              label: "Payments",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded, size: 26),
              activeIcon: Icon(Icons.person_rounded, size: 26),
              label: "Profile",
            ),
          ],
          onTap: (index) {
            setState(() => _currentIndex = index);
          },
        ),
      ),
    );
  }
}
