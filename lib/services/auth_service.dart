import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => "AuthException: $message";
}

class AuthService {
  AuthService._();
  static final instance = AuthService._();

  // Base URL for your backend from .env
  static String get baseUrl =>
      dotenv.env['AUTH_BASE_URL'] ?? "http://192.168.86.4:8081";

  // Configurable timeout used for network calls (30s default)
  static const Duration defaultTimeout = Duration(seconds: 30);

  // Turn on for verbose console logs during development
  static const bool debug = true; // Set to true for debugging

  // Secure Storage
  final _storage = const FlutterSecureStorage();
  static const String _keyAccessToken = 'access_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keyProfileComplete = 'is_profile_complete'; // New key

  String? _accessToken;
  String? _refreshToken;
  bool _localProfileComplete = false; // Local memory cache

  String? get accessToken => _accessToken; // 👈 Expose getter

  // Notifier to let Home Page/others know profile changed
  final ValueNotifier<Map<String, dynamic>?> userProfileNotifier =
      ValueNotifier(null);

  // ----------------------
  // TEST CONNECTION (for debugging)
  // ----------------------
  Future<void> testBackendConnection() async {
    try {
      if (debug) print("🚀 Testing backend reachability...");
      final url = Uri.parse(baseUrl);
      final response = await http.get(url).timeout(defaultTimeout);
      if (debug) {
        print("✅ Backend reachable! Status: ${response.statusCode}");
        print("📦 Body: ${response.body}");
      }
    } catch (e) {
      if (debug) print("❌ Backend connection failed: $e");
      rethrow;
    }
  }

  // ----------------------
  // TOKEN MANAGEMENT
  // ----------------------

  bool get isLoggedIn => _accessToken != null && _accessToken!.isNotEmpty;

  Future<void> _saveTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;

    await _storage.write(key: _keyAccessToken, value: access);
    await _storage.write(key: _keyRefreshToken, value: refresh);

    if (debug) print("🔐 Tokens saved to secure storage.");
  }

  Future<void> setProfileComplete(bool complete) async {
    _localProfileComplete = complete;
    await _storage.write(key: _keyProfileComplete, value: complete.toString());
    if (debug) print("✅ Profile completion saved locally: $complete");
  }

  Future<void> loadTokens() async {
    try {
      if (debug) print("💾 Loading tokens from storage...");
      _accessToken = await _storage.read(key: _keyAccessToken);
      _refreshToken = await _storage.read(key: _keyRefreshToken);

      final profileStr = await _storage.read(key: _keyProfileComplete);
      _localProfileComplete = profileStr == 'true';

      if (_accessToken != null) {
        if (debug)
          print(
              "✅ Tokens loaded successfully. Profile complete? $_localProfileComplete");
      } else {
        if (debug) print("ℹ️ No tokens found in storage.");
      }
    } catch (e) {
      if (debug) print("❌ Error loading tokens: $e");
      // On error (e.g. storage corruption), clear everything
      await logout();
    }
  }

  // ----------------------
  // REGISTER
  // ----------------------
  /// Returns the decoded response map from the backend.
  Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String countryCode,
    required String phoneNumber,
  }) async {
    final url = Uri.parse("$baseUrl/auth/register");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode({
              "first_name": firstName,
              "last_name": lastName,
              "email": email,
              "password": password,
              "country_code": countryCode,
              "phone_number": phoneNumber,
            }),
          )
          .timeout(defaultTimeout);

      final data = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return data;
      }

      // Check for duplicate email/phone errors (HTTP 409 Conflict)
      if (response.statusCode == 409) {
        final msg = data["error"]?.toString().toLowerCase() ??
            data["message"]?.toString().toLowerCase() ??
            "";

        // Check if it's specifically about email or phone being in use
        if (msg.contains("email") && msg.contains("use")) {
          throw AuthException(
              "This email is already registered. Please use a different email or try logging in.");
        }

        if (msg.contains("phone") && msg.contains("use")) {
          throw AuthException(
              "This phone number is already registered. Please use a different number or try logging in.");
        }

        // Generic duplicate error
        throw AuthException(
            "An account with this email or phone number already exists.");
      }

      throw _handleError(response, data, fallback: "Failed to register");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } on AuthException {
      rethrow;
    } catch (e) {
      if (debug) print("❌ Register error: $e");
      throw AuthException("Something went wrong. Please try again.");
    }
  }

  // ----------------------
  // LOGIN
  // ----------------------
  /// Returns decoded response map from backend (so callers can read message, tokens, user_id, etc.)
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse("$baseUrl/auth/login");

    if (debug) {
      print("🌐 Sending login request to: $url");
      print("📤 Request body: ${jsonEncode({
            "email": email,
            "password": "[REDACTED]"
          })}");
    }

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode({
              "email": email,
              "password": password,
            }),
          )
          .timeout(defaultTimeout);

      if (debug) {
        print("📡 Status: ${response.statusCode}");
        print("📦 Response headers: ${response.headers}");
        print("📦 Response Body: ${response.body}");
      }

      final data = _parse(response);

      if (response.statusCode == 200) {
        // Extract tokens (support common keys)
        final dynamic access = data["access_token"] ?? data["token"];
        final dynamic refresh =
            data["refresh_token"] ?? data["refreshToken"] ?? "";

        if (access == null || (access is String && access.isEmpty)) {
          throw AuthException("Missing access token in response");
        }

        await _saveTokens(access.toString(), refresh.toString());
        if (debug) print("✅ Tokens saved successfully");

        // Return full decoded map so UI can pick message/user_id/etc.
        return data;
      }

      if (response.statusCode == 404) {
        throw AuthException("Email not registered");
      }

      if (response.statusCode == 401) {
        throw AuthException("Incorrect password. Please try again.");
      }

      // 🔍 Intercept backend messages
      final msg = data["message"]?.toString().toLowerCase() ??
          data["error"]?.toString().toLowerCase() ??
          "";

      if (msg.contains("user not found")) {
        throw AuthException("Email not registered");
      }

      if (msg.contains("invalid credentials") || msg.contains("password")) {
        throw AuthException("Incorrect password. Please try again.");
      }

      throw _handleError(response, data, fallback: "Login failed");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } on AuthException {
      rethrow;
    } catch (e) {
      if (debug) print("❌ Login request error: $e");
      throw AuthException("Network or server error: ${e.toString()}");
    }
  }

  // ----------------------
  // SETUP PROFILE (Initial setup after registration, no auth required)
  // ----------------------
  Future<Map<String, dynamic>> setupProfile({
    required int userId,
    required String verificationToken,
    required String gender,
    required int age,
    required int height,
    required int weight,
    String? profilePictureUrl,
  }) async {
    final url = Uri.parse("$baseUrl/auth/setup-profile");

    try {
      // Calculate date of birth from age
      final now = DateTime.now();
      final dateOfBirth = DateTime(now.year - age, 1, 1);
      String dateString = dateOfBirth.toUtc().toIso8601String();
      if (dateString.contains('.')) {
        dateString = dateString.split('.')[0] + 'Z';
      } else if (!dateString.endsWith('Z') && !dateString.contains('+')) {
        dateString = dateString + 'Z';
      }

      final requestBody = {
        "user_id": userId,
        "verification_token": verificationToken,
        "gender": gender,
        "height": height.toDouble(),
        "weight": weight.toDouble(),
        "date_of_birth": dateString,
        if (profilePictureUrl != null && profilePictureUrl.isNotEmpty)
          "profile_picture_url": profilePictureUrl,
      };

      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode(requestBody),
          )
          .timeout(defaultTimeout);

      final data = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        await setProfileComplete(true);
        return data;
      }

      throw _handleError(response, data, fallback: "Failed to setup profile");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } catch (e) {
      if (debug) print("❌ setupProfile error: $e");
      throw AuthException("Network or server error: ${e.toString()}");
    }
  }

  // ----------------------
  // STORE USER DETAILS
  // ----------------------
  Future<Map<String, dynamic>> storeUserData(Map<String, dynamic> data) async {
    final url = Uri.parse("$baseUrl/auth/store-user-data");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
              if (_accessToken != null) "Authorization": "Bearer $_accessToken",
            },
            body: jsonEncode(data),
          )
          .timeout(defaultTimeout);

      final resData = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return resData;
      }

      throw _handleError(response, resData, fallback: "Failed to save details");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } catch (e) {
      if (debug) print("❌ storeUserData error: $e");
      throw AuthException("Network or server error: ${e.toString()}");
    }
  }

  // ----------------------
  // GET USER INFO
  // ----------------------
  Future<Map<String, dynamic>> me() async {
    if (_accessToken == null) throw AuthException("Not logged in");

    final url = Uri.parse("$baseUrl/auth/me");

    try {
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Authorization": "Bearer $_accessToken",
        },
      ).timeout(defaultTimeout);

      final data = _parse(response);

      if (response.statusCode == 200) {
        return data;
      }

      throw _handleError(response, data, fallback: "Failed to fetch user");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } catch (e) {
      if (debug) print("❌ me() error: $e");
      throw AuthException("Network or server error: ${e.toString()}");
    }
  }

  // ----------------------
  // UPDATE USER PROFILE
  // ----------------------
  /// Updates user profile data (gender, age, height, weight)
  /// Returns the updated user data
  Future<Map<String, dynamic>> updateProfile({
    required String gender,
    required int age,
    required int height,
    required int weight,
  }) async {
    if (_accessToken == null) throw AuthException("Not logged in");

    // Get user ID first
    final userData = await me();
    final userId = userData['user_id'] ?? userData['id'];

    if (userId == null) {
      throw AuthException("User ID not found. Please log in again.");
    }

    final url = Uri.parse("$baseUrl/auth/store-user-data");

    try {
      // Calculate date of birth from age (use January 1st for consistency)
      final now = DateTime.now();
      final dateOfBirth = DateTime(now.year - age, 1, 1);

      // Format date as RFC3339 (ISO8601) which Go's time.Time expects
      // Go's JSON unmarshaling expects: "2006-01-02T15:04:05Z" format
      String dateString = dateOfBirth.toUtc().toIso8601String();
      // Remove milliseconds if present and ensure Z suffix for UTC
      if (dateString.contains('.')) {
        dateString = dateString.split('.')[0] + 'Z';
      } else if (!dateString.endsWith('Z') && !dateString.contains('+')) {
        dateString = dateString + 'Z';
      }

      if (debug) {
        print("📤 Updating profile for user_id: $userId");
        print(
            "📤 Request body: gender=$gender, age=$age, height=$height, weight=$weight, dob=$dateString");
      }

      final requestBody = {
        "user_id": userId,
        "gender": gender,
        "height": height.toDouble(),
        "weight": weight.toDouble(),
        "date_of_birth": dateString,
      };

      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
              "Authorization": "Bearer $_accessToken",
            },
            body: jsonEncode(requestBody),
          )
          .timeout(defaultTimeout);

      if (debug) {
        print("📡 Update profile response status: ${response.statusCode}");
        print("📦 Update profile response body: ${response.body}");
      }

      final data = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        await setProfileComplete(true);
        return data;
      }

      // Provide more specific error messages
      final errorMsg = data["error"] ?? data["message"] ?? "Unknown error";
      throw AuthException(errorMsg.toString());
    } on TimeoutException {
      throw AuthException(
          "Request timed out. Please check your connection and try again.");
    } on AuthException {
      rethrow;
    } catch (e) {
      if (debug) print("❌ updateProfile error: $e");
      throw AuthException("Failed to update profile: ${e.toString()}");
    }
  }

  // ----------------------
  // FORGOT PASSWORD
  // ----------------------
  Future<void> forgotPassword(String email) async {
    final url = Uri.parse("$baseUrl/auth/forgot-password");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode({"email": email}),
          )
          .timeout(defaultTimeout);

      final data = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return;
      }

      throw _handleError(response, data, fallback: "Failed to send reset link");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } catch (e) {
      if (debug) print("❌ forgotPassword error: $e");
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  // ----------------------
  // RESET PASSWORD
  // ----------------------
  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final url = Uri.parse("$baseUrl/auth/reset-password");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode({
              "token": token,
              "new_password": newPassword,
            }),
          )
          .timeout(defaultTimeout);

      final data = _parse(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return;
      }

      throw _handleError(response, data, fallback: "Failed to reset password");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } catch (e) {
      if (debug) print("❌ resetPassword error: $e");
      if (e is AuthException) rethrow;
      throw AuthException(e.toString());
    }
  }

  // ----------------------
  // UPLOAD PROFILE PICTURE
  // ----------------------
  /// Uploads a profile picture file to the backend (which uploads to Cloudinary)
  /// Returns the Cloudinary URL of the uploaded image
  Future<String> uploadProfilePicture(File imageFile) async {
    if (_accessToken == null) throw AuthException("Not logged in");

    final url = Uri.parse("$baseUrl/auth/upload-profile-picture");

    try {
      var request = http.MultipartRequest('POST', url);
      request.headers.addAll({
        "Authorization": "Bearer $_accessToken",
        "Accept": "application/json",
      });

      // Add image file
      final fileExtension = imageFile.path.split('.').last.toLowerCase();
      final contentType = fileExtension == 'jpg' || fileExtension == 'jpeg'
          ? 'image/jpeg'
          : fileExtension == 'png'
              ? 'image/png'
              : fileExtension == 'webp'
                  ? 'image/webp'
                  : 'image/jpeg'; // default

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          filename:
              'profile_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
          contentType: MediaType.parse(contentType),
        ),
      );

      if (debug) {
        print("📤 Uploading profile picture: ${imageFile.path}");
      }

      final streamedResponse = await request.send().timeout(defaultTimeout);
      final response = await http.Response.fromStream(streamedResponse);

      if (debug) {
        print("📡 Upload response status: ${response.statusCode}");
        print("📦 Upload response body: ${response.body}");
      }

      final data = _parse(response);

      if (response.statusCode == 200) {
        // Try multiple possible response formats
        final imageUrl = data['url'] ??
            data['secure_url'] ??
            data['data']?['profile_picture_url'] ??
            data['data']?['url'];
        if (imageUrl != null && imageUrl.toString().isNotEmpty) {
          return imageUrl.toString();
        }
        throw AuthException(
            "No image URL returned from server. Response: ${data.toString()}");
      }

      // Better error extraction for Cloudinary errors
      String errorMsg = "Failed to upload profile picture";
      if (data.containsKey('error')) {
        final error = data['error'];
        if (error is Map) {
          errorMsg = error['message']?.toString() ?? error.toString();
        } else {
          errorMsg = error.toString();
        }
      } else if (data.containsKey('message')) {
        errorMsg = data['message'].toString();
      }

      throw _handleError(response, data, fallback: errorMsg);
    } on TimeoutException {
      throw AuthException("Upload timed out. Please check your connection.");
    } on AuthException {
      rethrow;
    } catch (e) {
      if (debug) print("❌ uploadProfilePicture error: $e");
      throw AuthException("Failed to upload profile picture: ${e.toString()}");
    }
  }

  // ----------------------
  // CHECK PROFILE COMPLETION
  // ----------------------
  /// Checks if user profile is complete (has all required fields: age, height, weight, gender)
  Future<bool> isProfileComplete() async {
    try {
      final userData = await me();
      // Check for age OR date_of_birth
      // Backend might return date_of_birth instead of pre-calculated age
      final hasAge = (userData['age'] != null) ||
          (userData['date_of_birth'] != null &&
              userData['date_of_birth'].toString().isNotEmpty);

      final height = userData['height'];
      final weight = userData['weight'];
      final gender = userData['gender'];

      if (debug) {
        print("🔍 Checking profile completion. Full User Data: $userData");
        print(
            "🔍 Fields: Age/DOB=$hasAge, Height=$height, Weight=$weight, Gender=$gender");
        print("🔍 Local Cache: $_localProfileComplete");
      }

      // Profile is complete if all required fields are present and valid
      bool isDataComplete = hasAge &&
          height != null &&
          weight != null &&
          gender != null &&
          gender.toString().isNotEmpty;

      if (isDataComplete) {
        // Sync local cache if backend confirms it
        if (!_localProfileComplete) setProfileComplete(true);
        return true;
      }

      // Fallback: If backend is missing data (e.g. /auth/me doesn't return profile fields)
      // but we know we completed it locally, return true.
      if (_localProfileComplete) {
        if (debug)
          print("⚠️ Backend missing fields, but trusting local cache.");
        return true;
      }

      return false;
    } catch (e) {
      // If we can't fetch user data, profile is not complete
      return false;
    }
  }

  // ----------------------
  // LOGOUT
  // ----------------------
  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.deleteAll();
    if (debug) print("🔐 Tokens cleared from storage.");
  }

  // ----------------------
  // HELPERS
  // ----------------------
  Map<String, dynamic> _parse(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {"message": decoded.toString()};
    } catch (e) {
      if (debug) print("❌ JSON parse error: ${response.body}");
      // fallback for plain-text or unexpected responses
      return {
        "message": response.body.isEmpty ? "Empty response" : response.body
      };
    }
  }

  Never _handleError(
    http.Response response,
    Map<String, dynamic> data, {
    String fallback = "Something went wrong",
  }) {
    final msg = data["error"] ??
        data["message"] ??
        "HTTP ${response.statusCode}: $fallback";
    throw AuthException(msg.toString());
  }
}
