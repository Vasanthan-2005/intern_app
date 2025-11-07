import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => "AuthException: $message";
}

class AuthService {
  AuthService._();
  static final instance = AuthService._();

  // Base URL for your backend
  static const String baseUrl = "http://192.168.86.7:8081";

  // Configurable timeout used for network calls (30s default)
  static const Duration defaultTimeout = Duration(seconds: 30);

  // Turn on for verbose console logs during development
  static const bool debug = false;

  String? _accessToken;
  String? _refreshToken;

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
  Future<void> _saveTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;

    // TODO: Save tokens securely using flutter_secure_storage
    if (debug) print("🔐 Tokens cached (in-memory). Save to secure storage in production.");
  }

  Future<void> loadTokens() async {
    // TODO: Implement reading from secure storage and populate _accessToken/_refreshToken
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

      throw _handleError(response, data, fallback: "Failed to register");
    } on TimeoutException {
      throw AuthException("Request timed out. Please try again.");
    } on AuthException {
      rethrow;
    } catch (e) {
      if (debug) print("❌ Register error: $e");
      throw AuthException("Network or server error: ${e.toString()}");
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
      print("📤 Request body: ${jsonEncode({"email": email, "password": "[REDACTED]"})}");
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
        final dynamic refresh = data["refresh_token"] ?? data["refreshToken"] ?? "";

        if (access == null || (access is String && access.isEmpty)) {
          throw AuthException("Missing access token in response");
        }

        await _saveTokens(access.toString(), refresh.toString());
        if (debug) print("✅ Tokens saved successfully");

        // Return full decoded map so UI can pick message/user_id/etc.
        return data;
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
  // STORE USER DETAILS
  // ----------------------
  Future<Map<String, dynamic>> storeUserData(Map<String, dynamic> data) async {
    final url = Uri.parse("$baseUrl/auth/store-user-data");

    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          if (_accessToken != null) "Authorization": "Bearer $_accessToken",
        },
        body: jsonEncode(data),
      ).timeout(defaultTimeout);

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
  // LOGOUT
  // ----------------------
  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    // TODO: Remove tokens from secure storage as well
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
      return {"message": response.body.isEmpty ? "Empty response" : response.body};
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
