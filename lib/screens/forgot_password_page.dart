import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';
import '../widgets/custom_password_field.dart';
import '../widgets/custom_snackbar.dart';
import '../utils/validators.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  int _step = 1; // 1: Email, 2: Token + Password

  Future<void> _sendResetLink() async {
    if (!_emailFormKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await AuthService.instance.forgotPassword(_emailController.text.trim());
      if (mounted) {
        CustomSnackbar.show(
          context,
          "Reset code sent to ${_emailController.text}",
          backgroundColor: Colors.green,
        );
        setState(() => _step = 2);
      }
    } catch (e) {
      if (mounted) {
        CustomSnackbar.show(
          context,
          e is AuthException ? e.message : "Failed to send reset link",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (!_resetFormKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await AuthService.instance.resetPassword(
        token: _tokenController.text.trim(),
        newPassword: _passwordController.text.trim(),
      );
      if (mounted) {
        CustomSnackbar.show(
          context,
          "Password reset successful. Please login.",
          backgroundColor: Colors.green,
        );
        // Navigate back to login
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        CustomSnackbar.show(
          context,
          e is AuthException ? e.message : "Failed to reset password",
          backgroundColor: Colors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        title: const Text("Reset Password"),
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        leading: BackButton(
          color: Theme.of(context).textTheme.titleLarge?.color,
          onPressed: () {
            if (_step == 2) {
              setState(() => _step = 1);
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              if (_step == 1) ...[
                // Step 1: Email
                Form(
                  key: _emailFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        "Forgot Password?",
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Enter your email address and we'll send you a code to reset your password.", // Changed "link" to "code" for clarity
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      CustomTextField(
                        controller: _emailController,
                        hintText: "Email Address",
                        keyboardType: TextInputType.emailAddress,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 24),
                      CustomButton(
                        text: _loading ? "Sending..." : "Send Reset Code",
                        onPressed: _loading ? null : _sendResetLink,
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Step 2: Token + Password
                Form(
                  key: _resetFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        "Set New Password",
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Enter the code sent to your email and your new password.",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      CustomTextField(
                        controller: _tokenController,
                        hintText: "Reset Code (from email)",
                        // basic validation for not empty
                        validator: (val) => val == null || val.isEmpty
                            ? "Code is required"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      CustomPasswordField(
                        controller: _passwordController,
                        validator: Validators.password,
                      ),
                      const SizedBox(height: 24),
                      CustomButton(
                        text: _loading ? "Resetting..." : "Reset Password",
                        onPressed: _loading ? null : _resetPassword,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
