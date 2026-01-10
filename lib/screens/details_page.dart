import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../services/auth_service.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';

class DetailsPage extends StatefulWidget {
  final Map<String, dynamic>? args;
  const DetailsPage({super.key, this.args});

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final heightController = TextEditingController();
  final weightController = TextEditingController();
  DateTime? dob;
  String gender = "Male";
  bool _loading = false;
  File? _selectedImageFile;
  bool _isUploadingImage = false;
  String? _profilePictureUrl;

  Future<void> _pickAndUploadImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() {
        _selectedImageFile = File(image.path);
        _isUploadingImage = true;
      });

      // For initial setup, we'll save the image URL after upload
      // Since we don't have auth token, we'll upload via a temporary method
      // For now, we'll store the file and upload it when submitting
      setState(() {
        _isUploadingImage = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
        CustomSnackbar.show(
          context,
          "Failed to pick image: ${e.toString()}",
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    }
  }

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate() || dob == null) {
      CustomSnackbar.show(
        context,
        "Please fill all fields properly.",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    final userId = widget.args?['user_id'];
    final verificationToken = widget.args?['verification_token'];

    if (userId == null || verificationToken == null) {
      CustomSnackbar.show(
        context,
        "Missing user information. Please register again.",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    setState(() => _loading = true);

    try {
      // Calculate age from date of birth
      final now = DateTime.now();
      int age = now.year - dob!.year;
      if (now.month < dob!.month ||
          (now.month == dob!.month && now.day < dob!.day)) {
        age--;
      }

      // Upload profile picture if selected (we'll need to handle this differently)
      // For now, we'll skip image upload in initial setup and let user add it later
      String? imageUrl = _profilePictureUrl;

      await AuthService.instance.setupProfile(
        userId: userId as int,
        verificationToken: verificationToken as String,
        gender: gender,
        age: age,
        height: int.parse(heightController.text.trim()),
        weight: int.parse(weightController.text.trim()),
        profilePictureUrl: imageUrl,
      );

      if (!mounted) return;
      CustomSnackbar.show(
        context,
        "Profile setup completed! Please verify your email and login.",
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (e) {
      if (!mounted) return;
      String errorMsg = e.toString().replaceFirst('AuthException: ', '');
      CustomSnackbar.show(
        context,
        errorMsg,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    heightController.dispose();
    weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.background,
        elevation: 0,
        title: Text(
          "Complete Profile",
          style: theme.textTheme.titleLarge,
        ),
      ),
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
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title
                    Text(
                      "Complete your profile",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "We'll use this information to personalize your experience.",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Profile Picture
                    Center(
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.onSurfaceVariant
                                    .withOpacity(0.15),
                                width: 1,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 40,
                              backgroundImage: _selectedImageFile != null
                                  ? FileImage(_selectedImageFile!)
                                      as ImageProvider
                                  : (_profilePictureUrl != null &&
                                          _profilePictureUrl!.isNotEmpty
                                      ? NetworkImage(_profilePictureUrl!)
                                          as ImageProvider
                                      : null),
                              backgroundColor: _selectedImageFile == null &&
                                      (_profilePictureUrl == null ||
                                          _profilePictureUrl!.isEmpty)
                                  ? theme.colorScheme.surfaceVariant
                                  : Colors.transparent,
                              child: _selectedImageFile == null &&
                                      (_profilePictureUrl == null ||
                                          _profilePictureUrl!.isEmpty)
                                  ? Icon(
                                      Icons.person,
                                      size: 40,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    )
                                  : null,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.colorScheme.surface,
                                  width: 2,
                                ),
                              ),
                              child: IconButton(
                                icon: _isUploadingImage
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  Colors.white),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                onPressed: _isUploadingImage
                                    ? null
                                    : _pickAndUploadImage,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Gender selection
                    DropdownButtonFormField<String>(
                      value: gender,
                      decoration: InputDecoration(
                        labelText: "Gender",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: "Male", child: Text("Male")),
                        DropdownMenuItem(
                            value: "Female", child: Text("Female")),
                        DropdownMenuItem(value: "Other", child: Text("Other")),
                        DropdownMenuItem(
                            value: "Prefer not to say",
                            child: Text("Prefer not to say")),
                      ],
                      onChanged: (v) => setState(() => gender = v!),
                    ),
                    const SizedBox(height: 20),

                    // Height input
                    CustomTextField(
                      hintText: "Height (cm)",
                      controller: heightController,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          v == null || v.isEmpty ? "Enter height" : null,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 20),

                    // Weight input
                    CustomTextField(
                      hintText: "Weight (kg)",
                      controller: weightController,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          v == null || v.isEmpty ? "Enter weight" : null,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 20),

                    // DOB Picker
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime(2000),
                          firstDate: DateTime(1950),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => dob = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceVariant,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: theme.colorScheme.onSurfaceVariant
                                .withOpacity(0.1),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dob == null
                                  ? "Select Date of Birth"
                                  : "DOB: ${dob!.toLocal().toString().split(' ')[0]}",
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: dob == null
                                    ? theme.colorScheme.onSurfaceVariant
                                        .withOpacity(0.6)
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Submit Button
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: CustomButton(
                        key: ValueKey(_loading),
                        text: _loading ? "Saving..." : "Save & Continue",
                        onPressed: _loading ? null : _onSubmit,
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
