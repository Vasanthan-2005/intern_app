import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

// Theme + Screens
import 'theme/app_theme.dart';
import 'screens/landing_page.dart';
import 'screens/login_page.dart';
import 'screens/signup_page.dart';
import 'screens/details_page.dart';
import 'screens/bluetooth_connect_page.dart';
import 'screens/root_page.dart';
import 'screens/sleep_page.dart';

import 'screens/forgot_password_page.dart';
import 'screens/activity_page.dart';
import 'screens/fitness_goals_page.dart';
import 'services/auth_service.dart'; // 👈 Added for token loading

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load saved tokens asynchronously (non-blocking) to reduce startup time
  AuthService.instance.loadTokens().catchError((_) {
    // Silently handle errors during token loading
  });

  runApp(const DePixelApp());
}

class DePixelApp extends StatelessWidget {
  const DePixelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DePixel',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      routes: {
        '/': (context) => const LandingPage(),
        '/login': (context) => const LoginPage(),
        '/forgot-password': (context) => const ForgotPasswordPage(),
        '/signup': (context) => const SignupPage(),
        '/activity': (context) => const ActivityPage(),
        '/fitness_goals': (context) => const FitnessGoalsPage(),
        '/bluetooth': (context) => const BluetoothConnectPage(),
        '/sleep': (context) {
          final device =
              ModalRoute.of(context)?.settings.arguments as BluetoothDevice?;
          return SleepPage(device: device);
        },

        // 👇 Updated to handle passed arguments safely
        '/details': (context) {
          final args = ModalRoute.of(context)?.settings.arguments
              as Map<String, dynamic>?;
          return DetailsPage(args: args);
        },
      },
      // 👇 Keeps dynamic Bluetooth connection route logic
      onGenerateRoute: (settings) {
        if (settings.name == '/home') {
          final device = settings.arguments as BluetoothDevice;
          return MaterialPageRoute(
            builder: (context) => RootPage(device: device),
          );
        }

        return null;
      },
    );
  }
}
