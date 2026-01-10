import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'home_page.dart';
import 'heart_rate_page.dart';
import 'payments_page.dart';
import 'profile_page.dart';
import 'sleep_page_with_nav.dart';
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
              onSleepTap: _navigateToSleep,
            ),
            HeartRatePage(
              onNavigateToHome: () => setState(() => _currentIndex = 0),
            ),
            const PaymentsPage(),
            ProfilePage(
              onNavigateToHome: () => setState(() => _currentIndex = 0),
            ),
          ];
        });
      }
    } catch (_) {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  void _navigateToSleep() {
    // Navigate to sleep page as a separate route with nav bar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SleepPageWithNav(device: widget.device),
        ),
      );
    });
  }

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
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Theme.of(context).colorScheme.surface,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Theme.of(context).colorScheme.onSurfaceVariant,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
        ),
        elevation: 0,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined, size: 22),
            activeIcon: Icon(Icons.home, size: 22),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border, size: 22),
            activeIcon: Icon(Icons.favorite, size: 22),
            label: "Heart",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.credit_card_outlined, size: 22),
            activeIcon: Icon(Icons.credit_card, size: 22),
            label: "Payments",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline, size: 22),
            activeIcon: Icon(Icons.person, size: 22),
            label: "Profile",
          ),
        ],
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}
