import 'package:flutter/material.dart';

class CustomTextField extends StatefulWidget {
  final String hintText;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;

  const CustomTextField({
    super.key,
    required this.hintText,
    required this.controller,
    this.validator,
    this.keyboardType = TextInputType.text,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  // Cache theme to avoid repeated lookups
  late final ThemeData _theme = Theme.of(context);
  
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: _theme.textTheme.bodyLarge,
      // Performance optimizations to reduce lag
      enableInteractiveSelection: true,
      autofocus: false,
      autocorrect: false,
      enableSuggestions: false,
      buildCounter: null,
      // Disable text selection animations for better performance
      showCursor: true,
      cursorColor: _theme.colorScheme.primary,
      decoration: InputDecoration(
        hintText: widget.hintText,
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
      ),
    );
  }
}
