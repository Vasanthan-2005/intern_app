import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../services/auth_service.dart';

class ProfilePage extends StatefulWidget {
  final VoidCallback? onNavigateToHome;
  const ProfilePage({super.key, this.onNavigateToHome});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? _gender;
  int? _age;
  int? _height; // in cm
  int? _weight; // in kg
  String? _profilePictureUrl;
  File? _selectedImageFile;
  bool _isUploadingImage = false;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  String? _errorMessage;

  final List<String> _genderOptions = [
    'Male',
    'Female',
    'Other',
    'Prefer not to say'
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      // Try to get user data from backend
      final userData = await AuthService.instance.me();

      // For now, set defaults if not available
      // In production, you'd fetch from a user profile endpoint
      setState(() {
        _gender = userData['gender'] ?? 'Female';
        _age = userData['age'] ?? 28;
        _height = userData['height']?.toInt() ?? 165;
        _weight = userData['weight']?.toInt() ?? 60;
        _profilePictureUrl = userData['profile_picture_url'];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load profile: ${e.toString()}';
        _gender = 'Female';
        _age = 28;
        _height = 165;
        _weight = 60;
        _isLoading = false;
      });
    }
  }

  void _markAsChanged() {
    if (!_hasUnsavedChanges) {
      setState(() {
        _hasUnsavedChanges = true;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (_gender == null || _age == null || _height == null || _weight == null) {
      setState(() {
        _errorMessage = 'Please fill in all fields';
      });
      return;
    }

    if (_age! < 1 || _age! > 150) {
      setState(() {
        _errorMessage = 'Age must be between 1 and 150';
      });
      return;
    }

    if (_height! < 50 || _height! > 250) {
      setState(() {
        _errorMessage = 'Height must be between 50 and 250 cm';
      });
      return;
    }

    if (_weight! < 20 || _weight! > 300) {
      setState(() {
        _errorMessage = 'Weight must be between 20 and 300 kg';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await AuthService.instance.updateProfile(
        gender: _gender!,
        age: _age!,
        height: _height!,
        weight: _weight!,
      );

      if (mounted) {
        setState(() {
          _isSaving = false;
          _hasUnsavedChanges = false;
          _errorMessage = null;
        });

        // Reload profile to get latest data (including profile picture URL)
        await _loadProfile();

        // Notify Home Page
        if (mounted) {
          AuthService.instance.userProfileNotifier.value =
              await AuthService.instance.me();
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = 'Failed to save profile';

        // Extract meaningful error message
        final errorString = e.toString();
        if (errorString.contains('AuthException:')) {
          errorMsg = errorString.replaceFirst('AuthException: ', '');
        } else if (errorString.contains('Invalid request body')) {
          errorMsg = 'Invalid data format. Please check your inputs.';
        } else if (errorString.contains('User not found')) {
          errorMsg = 'User not found. Please log in again.';
        } else if (errorString.contains('Failed to store') ||
            errorString.contains('Failed to update')) {
          errorMsg = 'Unable to save. Please check your inputs and try again.';
        } else if (errorString.contains('timed out')) {
          errorMsg = 'Request timed out. Please check your connection.';
        } else {
          errorMsg = errorString.replaceFirst('AuthException: ', '');
        }

        setState(() {
          _isSaving = false;
          _errorMessage = errorMsg;
        });
      }
    }
  }

  Future<void> _showGenderPicker() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Select Gender',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Divider(height: 1),
              ..._genderOptions.map((gender) {
                return ListTile(
                  title: Text(gender),
                  onTap: () {
                    Navigator.pop(context, gender);
                  },
                  selected: _gender == gender,
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (result != null && result != _gender) {
      setState(() {
        _gender = result;
        _markAsChanged();
      });
    }
  }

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
        _errorMessage = null;
      });

      // Upload to backend (which uploads to Cloudinary)
      final imageUrl =
          await AuthService.instance.uploadProfilePicture(_selectedImageFile!);

      if (mounted) {
        setState(() {
          _profilePictureUrl = imageUrl;
          _isUploadingImage = false;
          _hasUnsavedChanges = true; // Mark as changed so user can save
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture uploaded successfully'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
          _errorMessage =
              'Failed to upload image: ${e.toString().replaceFirst('AuthException: ', '')}';
          _selectedImageFile = null; // Clear selected file on error
        });
      }
    }
  }

  Future<void> _showNumberPicker({
    required String title,
    required int initialValue,
    required int min,
    required int max,
    required String unit,
    required Function(int) onChanged,
  }) async {
    int selectedValue = initialValue;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(title),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$selectedValue $unit',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: selectedValue > min
                              ? () {
                                  setDialogState(() {
                                    selectedValue--;
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(width: 32),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            controller: TextEditingController(
                              text: selectedValue.toString(),
                            ),
                            onChanged: (value) {
                              final intValue = int.tryParse(value);
                              if (intValue != null &&
                                  intValue >= min &&
                                  intValue <= max) {
                                setDialogState(() {
                                  selectedValue = intValue;
                                });
                              }
                            },
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(width: 32),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: selectedValue < max
                              ? () {
                                  setDialogState(() {
                                    selectedValue++;
                                  });
                                }
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    onChanged(selectedValue);
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildFormField({
    required String label,
    required String? value,
    required String placeholder,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
    String? unit,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceVariant.withOpacity(0.3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant.withOpacity(0.5),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value != null ? '$value${unit ?? ''}' : placeholder,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: value != null
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant.withOpacity(0.6),
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: colorScheme.onSurfaceVariant.withOpacity(0.5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Header with Gradient and Overlapping Avatar ---
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        height: 200,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colorScheme.primary,
                              colorScheme.primary.withOpacity(0.85),
                              colorScheme.secondary.withOpacity(0.9),
                            ],
                          ),
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(32),
                            bottomRight: Radius.circular(32),
                          ),
                        ),
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                                  onPressed: () {
                                    if (widget.onNavigateToHome != null) {
                                      widget.onNavigateToHome!();
                                    } else if (Navigator.canPop(context)) {
                                      Navigator.pop(context);
                                    }
                                  },
                                ),
                                const Spacer(),
                                Text(
                                  "Profile",
                                  style: textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.settings_outlined, color: Colors.black),
                                  onPressed: () => Navigator.pushNamed(context, '/settings', arguments: null),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -45,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: colorScheme.surface,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 15,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: CircleAvatar(
                                  radius: 50,
                                  backgroundImage: _selectedImageFile != null
                                      ? FileImage(_selectedImageFile!)
                                      : (_profilePictureUrl != null && _profilePictureUrl!.isNotEmpty
                                          ? NetworkImage(_profilePictureUrl!)
                                          : const AssetImage("assets/images/profile.png")) as ImageProvider,
                                  backgroundColor: colorScheme.surfaceVariant,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: _isUploadingImage ? null : _pickAndUploadImage,
                                  child: Container(
                                    height: 32,
                                    width: 32,
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: colorScheme.surface, width: 2),
                                    ),
                                    child: _isUploadingImage
                                        ? const Padding(
                                            padding: EdgeInsets.all(6.0),
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                        : const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 55),

                  // Name Display
                  FutureBuilder<Map<String, dynamic>>(
                    future: AuthService.instance.me(),
                    builder: (context, snapshot) {
                      final name = snapshot.hasData
                          ? "${snapshot.data!['first_name'] ?? ''} ${snapshot.data!['last_name'] ?? ''}"
                          : "User";
                      return Center(
                        child: Column(
                          children: [
                            Text(
                              name,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            if (_hasUnsavedChanges)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  "You have unsaved changes",
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  // Info Message (Error/Clinical)
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colorScheme.error.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: colorScheme.error, size: 18),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: textTheme.bodySmall?.copyWith(color: colorScheme.error, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // --- Personal Information Section ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Personal Information",
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        _buildFormField(
                          label: "Gender",
                          value: _gender,
                          placeholder: "Select Gender",
                          icon: Icons.person_outline_rounded,
                          iconColor: Colors.blue.shade600,
                          onTap: _showGenderPicker,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          label: "Age",
                          value: _age?.toString(),
                          placeholder: "Enter Age",
                          icon: Icons.cake_outlined,
                          iconColor: Colors.orange.shade600,
                          unit: " years",
                          onTap: () => _showNumberPicker(
                            title: "Age",
                            initialValue: _age ?? 28,
                            min: 1,
                            max: 150,
                            unit: "years",
                            onChanged: (v) => setState(() { _age = v; _markAsChanged(); }),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          label: "Height",
                          value: _height?.toString(),
                          placeholder: "Enter Height",
                          icon: Icons.height_rounded,
                          iconColor: Colors.green.shade600,
                          unit: " cm",
                          onTap: () => _showNumberPicker(
                            title: "Height",
                            initialValue: _height ?? 165,
                            min: 50,
                            max: 250,
                            unit: "cm",
                            onChanged: (v) => setState(() { _height = v; _markAsChanged(); }),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          label: "Weight",
                          value: _weight?.toString(),
                          placeholder: "Enter Weight",
                          icon: Icons.monitor_weight_outlined,
                          iconColor: Colors.purple.shade600,
                          unit: " kg",
                          onTap: () => _showNumberPicker(
                            title: "Weight",
                            initialValue: _weight ?? 60,
                            min: 20,
                            max: 300,
                            unit: "kg",
                            onChanged: (v) => setState(() { _weight = v; _markAsChanged(); }),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Save Changes Button
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colorScheme.primary.withOpacity(0.7),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(180, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                          side: BorderSide(color: colorScheme.primary.withOpacity(0.1)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text(
                                "Save Changes",
                                style: textTheme.labelLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // --- Additional Options ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Health & Tracking",
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        _buildMenuTile(
                          title: "Set Goals",
                          subtitle: "Daily steps, calories & distance",
                          icon: Icons.fitness_center_rounded,
                          onTap: () => Navigator.pushNamed(context, '/set-goals'),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          "Data Sync",
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        _buildMenuTile(
                          title: "Apple Health",
                          icon: Icons.favorite_rounded,
                          iconColor: Colors.red.shade400,
                          onTap: () => Navigator.pushNamed(context, "/applehealth"),
                        ),
                        const SizedBox(height: 1),
                        _buildMenuTile(
                          title: "Google Fit",
                          icon: Icons.fitbit_rounded,
                          iconColor: Colors.blue.shade400,
                          onTap: () => Navigator.pushNamed(context, "/googlefit"),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 48),
                ],
              ),
            ),
    );
  }

  Widget _buildMenuTile({
    required String title,
    String? subtitle,
    required IconData icon,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (iconColor ?? colorScheme.primary).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor ?? colorScheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle != null ? Text(subtitle, style: Theme.of(context).textTheme.bodySmall) : null,
      trailing: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant.withOpacity(0.5), size: 20),
    );
  }
}
