import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'sleep_page.dart';

/// Sleep page wrapper that includes bottom navigation bar
class SleepPageWithNav extends StatelessWidget {
  final BluetoothDevice device;
  const SleepPageWithNav({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: SleepPage(device: device),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: 3, // Sleep is not in nav, but we show other tabs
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
          // Pop sleep page first
          Navigator.pop(context);
          // Then navigate to home with the selected tab index
          // We'll need to pass the index somehow, but for now just go to home
          Navigator.pushNamed(
            context,
            '/home',
            arguments: device,
          );
        },
      ),
    );
  }
}

