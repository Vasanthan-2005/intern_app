import 'package:flutter/material.dart';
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

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  String selectedCountryCode = "+91";
  bool _loading = false;

  Future<void> _onSignup() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final msg = await AuthService.instance.register(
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
        "$msg. Please check your inbox and verify your email before logging in.",
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (e) {
      if (!mounted) return;
      CustomSnackbar.show(
        context,
        e.toString(),
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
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
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.disabled,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo
                    Center(
                      child: Image.asset(
                        'assets/images/signup.png',
                        height: size.height * 0.20,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Title
                    Text(
                      "Create Account",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Sign up to get started with DePixel",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // First name + Last name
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

                    // Country code + phone
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceVariant,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: theme.colorScheme.onSurfaceVariant
                                    .withOpacity(0.1),
                                width: 1,
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: selectedCountryCode,
                              underline: const SizedBox(),
                              isExpanded: true,
                              dropdownColor: theme.colorScheme.surface,
                              style: theme.textTheme.bodyMedium,
                              items: const [
                                DropdownMenuItem(
                                  value: "+91",
                                  child: Text("+91 (IN)"),
                                ),
                                DropdownMenuItem(
                                  value: "+1",
                                  child: Text("+1 (US)"),
                                ),
                                DropdownMenuItem(
                                  value: "+44",
                                  child: Text("+44 (UK)"),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => selectedCountryCode = v);
                                }
                              },
                            ),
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
                      onFieldSubmitted: (_) => !_loading ? _onSignup() : null,
                    ),
                    const SizedBox(height: 32),

                    // Signup Button
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: CustomButton(
                        key: ValueKey(_loading),
                        text: _loading ? "Creating account..." : "Sign Up",
                        onPressed: _loading ? null : _onSignup,
                      ),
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
    );
  }
}
