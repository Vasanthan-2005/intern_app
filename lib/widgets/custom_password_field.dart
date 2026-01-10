import 'package:flutter/material.dart';

class CustomPasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;

  const CustomPasswordField({
    super.key,
    required this.controller,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  @override
  State<CustomPasswordField> createState() => _CustomPasswordFieldState();
}

class _CustomPasswordFieldState extends State<CustomPasswordField> {
  bool _obscure = true;
  // Cache theme to avoid repeated lookups
  late final ThemeData _theme = Theme.of(context);

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: _theme.textTheme.bodyLarge,
      // Performance optimizations to reduce lag
      enableInteractiveSelection: true,
      autofocus: false,
      autocorrect: false,
      enableSuggestions: false,
      buildCounter: null,
      showCursor: true,
      cursorColor: _theme.colorScheme.primary,
      decoration: InputDecoration(
        hintText: "Enter your password",
        hintStyle: _theme.textTheme.bodyMedium?.copyWith(
          color: _theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
        ),
        // Simplified borders for better performance
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(
            color: _theme.colorScheme.onSurfaceVariant.withOpacity(0.1),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(
            color: _theme.colorScheme.onSurfaceVariant.withOpacity(0.1),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(
            color: _theme.colorScheme.primary,
            width: 2,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        filled: true,
        fillColor: _theme.colorScheme.surface,
        suffixIcon: IconButton(
          icon: Icon(
            _obscure ? Icons.visibility_off : Icons.visibility,
            color: _theme.colorScheme.onSurfaceVariant,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}
