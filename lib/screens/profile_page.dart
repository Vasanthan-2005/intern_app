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
    required VoidCallback onTap,
    String? unit,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceVariant,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color:
                Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value != null ? '$value${unit ?? ''}' : placeholder,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: value != null
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withOpacity(0.6),
                          fontSize: 14,
                        ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withOpacity(0.5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          onPressed: () {
                            // Profile page is part of RootPage, so back button should switch to home tab
                            if (widget.onNavigateToHome != null) {
                              widget.onNavigateToHome!();
                            } else if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          },
                        ),
                        Expanded(
                          child: Text(
                            "Profile",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.settings,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              '/settings',
                              arguments: null,
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Avatar - minimal, professional with upload option
                    Center(
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant
                                    .withOpacity(0.15),
                                width: 1,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 46,
                              backgroundImage: _selectedImageFile != null
                                  ? FileImage(_selectedImageFile!)
                                  : (_profilePictureUrl != null &&
                                              _profilePictureUrl!.isNotEmpty
                                          ? NetworkImage(_profilePictureUrl!)
                                          : const AssetImage(
                                              "assets/images/profile.png"))
                                      as ImageProvider,
                              backgroundColor: Colors.transparent,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.surface,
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
                    const SizedBox(height: 16),

                    // Name (from user data)
                    FutureBuilder<Map<String, dynamic>>(
                      future: AuthService.instance.me(),
                      builder: (context, snapshot) {
                        if (snapshot.hasData) {
                          final firstName = snapshot.data!['first_name'] ?? '';
                          final lastName = snapshot.data!['last_name'] ?? '';
                          return Center(
                            child: Text(
                              '$firstName $lastName',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    const SizedBox(height: 32),

                    // Error message - minimal, clinical
                    if (_errorMessage != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .error
                              .withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: Theme.of(context)
                                .colorScheme
                                .error
                                .withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 14,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.error,
                                      fontSize: 11,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Personal Information Card
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Personal Information",
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                if (_hasUnsavedChanges)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(3),
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withOpacity(0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      "Unsaved",
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            _buildFormField(
                              label: "Gender",
                              value: _gender,
                              placeholder: "Select gender",
                              onTap: _showGenderPicker,
                            ),
                            const SizedBox(height: 12),
                            _buildFormField(
                              label: "Age",
                              value: _age?.toString(),
                              placeholder: "Enter age",
                              unit: " years",
                              onTap: () => _showNumberPicker(
                                title: "Age",
                                initialValue: _age ?? 28,
                                min: 1,
                                max: 150,
                                unit: "years",
                                onChanged: (value) {
                                  setState(() {
                                    _age = value;
                                    _markAsChanged();
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildFormField(
                              label: "Height",
                              value: _height?.toString(),
                              placeholder: "Enter height",
                              unit: " cm",
                              onTap: () => _showNumberPicker(
                                title: "Height",
                                initialValue: _height ?? 165,
                                min: 50,
                                max: 250,
                                unit: "cm",
                                onChanged: (value) {
                                  setState(() {
                                    _height = value;
                                    _markAsChanged();
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildFormField(
                              label: "Weight",
                              value: _weight?.toString(),
                              placeholder: "Enter weight",
                              unit: " kg",
                              onTap: () => _showNumberPicker(
                                title: "Weight",
                                initialValue: _weight ?? 60,
                                min: 20,
                                max: 300,
                                unit: "kg",
                                onChanged: (value) {
                                  setState(() {
                                    _weight = value;
                                    _markAsChanged();
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              )
                            : const Text("Save Changes"),
                      ),
                    ),

                    const SizedBox(height: 24),

                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Health Goals",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 16),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                "Set Goals",
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant
                                    .withOpacity(0.5),
                              ),
                              onTap: () {
                                Navigator.pushNamed(context, '/fitness-goals');
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Data Sync Card
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Data Sync",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 16),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                "Apple Health",
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              onTap: () {
                                Navigator.pushNamed(context, "/applehealth");
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                "Google Fit",
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              onTap: () {
                                Navigator.pushNamed(context, "/googlefit");
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }
}
