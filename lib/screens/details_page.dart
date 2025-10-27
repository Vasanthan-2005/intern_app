import 'package:flutter/material.dart';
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
  String gender = "male";
  bool _loading = false;

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate() || dob == null) {
      CustomSnackbar.show(
        context,
        "Please fill all fields properly.",
        backgroundColor: Colors.red,
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final data = {
        "user_id": widget.args?['user_id'], // ✅ include user ID from signup
        "gender": gender,
        "height": double.parse(heightController.text.trim()),
        "weight": double.parse(weightController.text.trim()),
        "date_of_birth": dob!.toIso8601String(),
      };

      // ✅ Send data to backend
      await AuthService.instance.storeUserData(data);

      if (!mounted) return;
      CustomSnackbar.show(
        context,
        "Details saved successfully!",
        backgroundColor: Colors.green,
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
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Your Details"),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Complete your profile",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  "We’ll use this info to personalize your experience.",
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 30),

                // Gender selection
                DropdownButtonFormField<String>(
                  initialValue: gender,
                  decoration: const InputDecoration(
                    labelText: "Gender",
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: "male", child: Text("Male")),
                    DropdownMenuItem(value: "female", child: Text("Female")),
                    DropdownMenuItem(value: "other", child: Text("Other")),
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
                ),
                const SizedBox(height: 20),

                // Weight input
                CustomTextField(
                  hintText: "Weight (kg)",
                  controller: weightController,
                  keyboardType: TextInputType.number,
                  validator: (v) =>
                      v == null || v.isEmpty ? "Enter weight" : null,
                ),
                const SizedBox(height: 20),

                // DOB Picker
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      dob == null
                          ? "Select Date of Birth"
                          : "DOB: ${dob!.toLocal().toString().split(' ')[0]}",
                      style: const TextStyle(fontSize: 16),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime(2000),
                          firstDate: DateTime(1950),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => dob = picked);
                      },
                      child: const Text("Pick"),
                    ),
                  ],
                ),

                const SizedBox(height: 40),

                // Submit Button
                CustomButton(
                  text: _loading ? "Saving..." : "Save & Continue",
                  onPressed: _loading ? null : _onSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
