import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Theme + Screens
import 'theme/app_theme.dart';
import 'screens/landing_page.dart';
import 'screens/login_page.dart';
import 'screens/signup_page.dart';
import 'screens/details_page.dart';
import 'screens/bluetooth_connect_page.dart';
import 'screens/root_page.dart';
import 'screens/sleep_page.dart';
import 'screens/sleep_page_with_nav.dart';

import 'screens/forgot_password_page.dart';
import 'screens/activity_page.dart';
import 'screens/fitness_goals_page.dart';
import 'screens/set_goals_page.dart';
import 'screens/settings_page.dart';
import 'screens/chatbot_page.dart';
import 'screens/crypto_wallet_page.dart';
import 'services/auth_service.dart'; // 👈 Added for token loading
import 'services/theme_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  // Load saved tokens asynchronously (await here if we want to block splash)
  await AuthService.instance.loadTokens();
  await ThemeService.instance.loadTheme();

  runApp(const DePixelApp());
}

class DePixelApp extends StatelessWidget {
  const DePixelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
        animation: ThemeService.instance,
        builder: (context, _) {
          return MaterialApp(
            title: 'DePixel',
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeService.instance.themeMode,
            debugShowCheckedModeBanner: false,
            initialRoute: '/',
            routes: {
              '/': (context) => const LandingPage(),
              '/login': (context) => const LoginPage(),
              '/signup': (context) => const SignupPage(),
              '/bluetooth': (context) => const BluetoothConnectPage(),
              '/sleep': (context) {
                final device = ModalRoute.of(context)?.settings.arguments
                    as BluetoothDevice?;
                return SleepPage(device: device);
              },

              // 👇 Updated to handle passed arguments safely
              '/details': (context) {
                final args = ModalRoute.of(context)?.settings.arguments
                    as Map<String, dynamic>?;
                return DetailsPage(args: args);
              },
              '/settings': (context) {
                final device = ModalRoute.of(context)?.settings.arguments
                    as BluetoothDevice?;
                return SettingsPage(device: device);
              },
              '/chatbot': (context) => const ChatbotPage(),
              '/activity': (context) => const ActivityPage(),
              '/fitness-goals': (context) => const FitnessGoalsPage(),
              '/set-goals': (context) => const SetGoalsPage(),
              '/cryptoWallet': (context) => const CryptoWalletPage(),
            },
            // 👇 Keeps dynamic Bluetooth connection route logic
            onGenerateRoute: (settings) {
              if (settings.name == '/home') {
                final device = settings.arguments as BluetoothDevice;
                return MaterialPageRoute(
                  builder: (context) => RootPage(device: device),
                );
              }
              if (settings.name == '/sleep-with-nav') {
                final device = settings.arguments as BluetoothDevice;
                return MaterialPageRoute(
                  builder: (context) => SleepPageWithNav(device: device),
                );
              }
              return null;
            },
          );
        });
  }
}
