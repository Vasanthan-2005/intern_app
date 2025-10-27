import 'package:flutter/material.dart';
import '../utils/validators.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';
import '../widgets/custom_password_field.dart';
import '../services/auth_service.dart';
import '../widgets/custom_snackbar.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool _loading = false;

  @override
  void initState() {
    super.initState();

    // 🔥 Warm up the backend silently when the page loads
    Future.microtask(() async {
      print("🌞 Warming up backend...");
      await AuthService.instance.testBackendConnection();
      print("🌞 Backend warm-up complete ✅");
    });
  }

  Future<void> _onLogin() async {
    print("🟢 _onLogin() called");

    if (!_formKey.currentState!.validate()) {
      print("❌ Form invalid");
      return;
    }

    setState(() => _loading = true);

    try {
      print("🕐 Attempting login...");
      final msg = await AuthService.instance.login(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      print("✅ Login success: $msg");

      if (!mounted) return;
      CustomSnackbar.show(
        context,
        msg,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      Navigator.pushNamedAndRemoveUntil(context, '/bluetooth', (_) => false);
    } on AuthException catch (e) {
      print("❌ AuthException: ${e.message}");
      if (!mounted) return;
      CustomSnackbar.show(
        context,
        e.message,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } catch (e, stack) {
      print("❌ Unexpected error: $e");
      print("📜 Stack trace: $stack");
      if (!mounted) return;
      CustomSnackbar.show(
        context,
        "Unexpected error: $e",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
      print("🏁 Login flow complete");
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 40),

                // 🖼️ Logo / Image
                Center(
                  child: Image.asset(
                    'assets/images/login.png',
                    height: MediaQuery.of(context).size.height * 0.4,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 32),

                // 🧩 Title
                const Text(
                  "Login",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),

                // 📧 Email field
                CustomTextField(
                  hintText: "Enter your email",
                  controller: emailController,
                  validator: Validators.email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),

                // 🔒 Password field
                CustomPasswordField(
                  controller: passwordController,
                  validator: Validators.password,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) =>
                      !_loading ? _onLogin() : null,
                ),
                const SizedBox(height: 24),

                // 🚀 Login button
                CustomButton(
                  text: _loading ? "Logging in..." : "Login",
                  onPressed: _loading ? null : _onLogin,
                ),
                const SizedBox(height: 16),

                // 📝 Signup button
                CustomButton(
                  text: "Signup",
                  backgroundColor: Colors.grey[300],
                  textColor: Colors.black,
                  onPressed: () =>
                      Navigator.pushNamed(context, '/signup'),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
