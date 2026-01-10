import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'home_page.dart';
import 'heart_rate_page.dart';
import 'payments_page.dart';
import 'profile_page.dart';
import 'sleep_page_with_nav.dart';

class RootPage extends StatefulWidget {
  final BluetoothDevice device;
  const RootPage({super.key, required this.device});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  int _currentIndex = 0;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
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
