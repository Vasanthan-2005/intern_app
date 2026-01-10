import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/validators.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';
import '../widgets/custom_password_field.dart';
import '../widgets/custom_snackbar.dart';
import '../services/auth_service.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  String selectedCountryCode = "+91";
  bool _loading = false;

  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _scale = Tween(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  Future<void> _onSignup() async {
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.lightImpact();
    setState(() => _loading = true);

    try {
      await AuthService.instance.register(
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text,
        countryCode: selectedCountryCode,
        phoneNumber: phoneController.text.trim(),
      );

      if (!mounted) return;

      CustomSnackbar.show(
        context,
        "Registration successful. Please verify your email to login.",
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } on AuthException catch (e) {
      if (!mounted) return;

      // Check for duplicate email/phone errors
      final errorMsg = e.message.toLowerCase();
      String userFriendlyMsg;

      if (errorMsg.contains("already exists") ||
          (errorMsg.contains("email") &&
              (errorMsg.contains("already") ||
                  errorMsg.contains("exists") ||
                  errorMsg.contains("duplicate"))) ||
          (errorMsg.contains("phone") &&
              (errorMsg.contains("already") ||
                  errorMsg.contains("exists") ||
                  errorMsg.contains("duplicate")))) {
        userFriendlyMsg =
            "An account with this email or phone number already exists.";
      } else {
        // For unknown or unhandled errors, show generic message
        userFriendlyMsg = "Something went wrong. Please try again.";
      }

      CustomSnackbar.show(
        context,
        userFriendlyMsg,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } catch (e) {
      if (!mounted) return;
      CustomSnackbar.show(
        context,
        "Something went wrong. Please try again.",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: theme.colorScheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            physics: const ClampingScrollPhysics(),
            child: ScaleTransition(
              scale: _scale,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Logo
                      Center(
                        child: Image.asset(
                          'assets/images/signup.png',
                          height: 140, // FIXED HEIGHT → NO LAG
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Title
                      Text(
                        "Create Account",
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Sign up to get started with DePixel",
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 32),

                      // First + Last name
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              hintText: "First name",
                              controller: firstNameController,
                              validator: (v) => v == null || v.isEmpty
                                  ? "Enter first name"
                                  : null,
                              textInputAction: TextInputAction.next,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomTextField(
                              hintText: "Last name",
                              controller: lastNameController,
                              validator: (v) => v == null || v.isEmpty
                                  ? "Enter last name"
                                  : null,
                              textInputAction: TextInputAction.next,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Email
                      CustomTextField(
                        hintText: "Email address",
                        controller: emailController,
                        validator: Validators.email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 20),

                      // Country code + phone (OVERFLOW FIXED)
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: selectedCountryCode,
                              isExpanded: true, // 🔥 FIX
                              decoration: const InputDecoration(
                                hintText: "Code",
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: "+91",
                                  child: Text(
                                    "+91 (IN)",
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: "+1",
                                  child: Text(
                                    "+1 (US)",
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: "+44",
                                  child: Text(
                                    "+44 (UK)",
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => selectedCountryCode = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 4,
                            child: CustomTextField(
                              hintText: "Phone number",
                              controller: phoneController,
                              validator: Validators.phone,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Password
                      CustomPasswordField(
                        controller: passwordController,
                        validator: Validators.password,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _loading ? null : _onSignup(),
                      ),
                      const SizedBox(height: 32),

                      // Signup button
                      CustomButton(
                        text: _loading ? "Creating account..." : "Sign Up",
                        onPressed: _loading ? null : _onSignup,
                      ),
                      const SizedBox(height: 16),

                      // Go to Login
                      TextButton(
                        onPressed: () => Navigator.pushNamed(context, '/login'),
                        child: const Text(
                          "Already have an account? Login",
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
