import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../widgets/custom_button.dart';
import '../services/auth_service.dart';
import '../services/ring_service.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // 1. Wait for 2 seconds (requested launcher delay)
    await Future.delayed(const Duration(seconds: 2));

    // 2. Load Tokens
    await AuthService.instance.loadTokens();
    
    // 3. Check Auth Status
    if (AuthService.instance.isLoggedIn && mounted) {
      await _handleLoggedInNavigation();
      return;
    }
  }

  Future<void> _handleLoggedInNavigation() async {
    try {
      final isComplete = await AuthService.instance.isProfileComplete();
      if (!mounted) return;
      if (isComplete) {
         // Check for saved device to auto-connect
         final lastDeviceId = await RingService.instance.getLastDeviceId();
         if (lastDeviceId != null && lastDeviceId.isNotEmpty) {
           // Auto-connect flow
           final device = BluetoothDevice.fromId(lastDeviceId);
           if (mounted) {
             Navigator.pushReplacementNamed(context, '/home', arguments: device);
           }
         } else {
           // No saved device, go to scan
           Navigator.pushReplacementNamed(context, '/bluetooth');
         }
      } else {
         final userData = await AuthService.instance.me();
         if (!mounted) return;
         final userId = userData['user_id'] ?? userData['id'];
         final verificationToken = userData['verification_token'] ?? userData['token'];
         
         Navigator.pushNamedAndRemoveUntil(
            context, 
            '/details', 
            (_) => false,
            arguments: {
              'user_id': userId,
              'verification_token': verificationToken,
            }
         );
      }
    } catch (_) {
      // If checks fail, stay on landing page (user must login)
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Gradient Element (Subtle Ambient Glow)
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(flex: 2),
                  
                  // Animated Entrance for Text
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           // Brand Name - Text Based
                           Text(
                             "DePixel",
                             style: Theme.of(context).textTheme.displayLarge?.copyWith(
                               color: Colors.white,
                               fontSize: 56, 
                               fontWeight: FontWeight.w800,
                               letterSpacing: -1.5,
                               height: 1.0,
                             ),
                           ),
                           const SizedBox(height: 16),
                           // Tagline
                           Text(
                             "Your Health.\nDecoded.",
                             style: Theme.of(context).textTheme.displayMedium?.copyWith(
                               color: Colors.white.withOpacity(0.7),
                               fontSize: 32,
                               fontWeight: FontWeight.w300, // Thin/Light weight
                               height: 1.2,
                             ),
                           ),
                         ],
                      ),
                    ),
                  ),

                  const Spacer(flex: 3),
                  
                  // Bottom Actions
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Primary Action Button (Neon Cyan)
                        SizedBox(
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.black, // Dark text on bright button
                              shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.5),
                              elevation: 10,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              "Get Started",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        // Version info
                         Center(
                          child: Text(
                            "v1.0.0",
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.3),
                              fontSize: 12,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
