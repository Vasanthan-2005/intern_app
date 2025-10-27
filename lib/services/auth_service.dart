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

  static const String baseUrl = "https://ringapp-backend-go.onrender.com";

  String? _accessToken;
  String? _refreshToken;

  // ----------------------
  // TOKEN MANAGEMENT
  // ----------------------
  Future<void> _saveTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;

    // TODO: Save tokens securely later using flutter_secure_storage
    // Example:
    // final storage = FlutterSecureStorage();
    // await storage.write(key: "access_token", value: access);
    // await storage.write(key: "refresh_token", value: refresh);
  }

  Future<void> loadTokens() async {
    // TODO: Implement reading from secure storage if needed
  }

  // ----------------------
  // REGISTER
  // ----------------------
  Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String countryCode,
    required String phoneNumber,
  }) async {
    final url = Uri.parse("$baseUrl/auth/register");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "first_name": firstName,
        "last_name": lastName,
        "email": email,
        "password": password,
        "country_code": countryCode,
        "phone_number": phoneNumber,
      }),
    );

    final data = _parse(response);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return data;
    }

    throw _handleError(response, data, fallback: "Failed to register");
  }

  // ----------------------
  // LOGIN
  // ----------------------
  Future<String> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse("$baseUrl/auth/login");

    print("🌐 Sending login request to: $url");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": email,
        "password": password,
      }),
    );

    print("📡 Status: ${response.statusCode}");
    print("📦 Response Body: ${response.body}");

    final data = _parse(response);

    if (response.statusCode == 200) {
      final access = data["access_token"] ?? data["token"];
      final refresh = data["refresh_token"] ?? data["refreshToken"];

      if (access == null || access.isEmpty) {
        throw AuthException("Missing access token in response");
      }

      await _saveTokens(access, refresh ?? "");
      print("✅ Tokens saved successfully");

      return data["message"] ?? "Login successful";
    }

    // ❗ Always throw after handling errors
    throw _handleError(response, data, fallback: "Login failed");
  }

  // ----------------------
  // STORE USER DETAILS
  // ----------------------
  Future<String> storeUserData(Map<String, dynamic> data) async {
    final url = Uri.parse("$baseUrl/auth/store-user-data");

    final response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        if (_accessToken != null) "Authorization": "Bearer $_accessToken",
      },
      body: jsonEncode(data),
    );

    final resData = _parse(response);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return resData["message"] ?? "User details saved successfully.";
    }

    throw _handleError(response, resData, fallback: "Failed to save details");
  }

  // ----------------------
  // GET USER INFO
  // ----------------------
  Future<Map<String, dynamic>> me() async {
    if (_accessToken == null) throw AuthException("Not logged in");

    final url = Uri.parse("$baseUrl/auth/me");

    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $_accessToken",
      },
    );

    final data = _parse(response);

    if (response.statusCode == 200) {
      return data;
    }

    throw _handleError(response, data, fallback: "Failed to fetch user");
  }

  // ----------------------
  // VERIFY EMAIL
  // ----------------------
  Future<String> verifyEmail(String token) async {
    final url = Uri.parse("$baseUrl/auth/verify-email?token=$token");

    final response = await http.get(url);
    final data = _parse(response);

    if (response.statusCode == 200) {
      return data["message"] ?? "Email verified successfully.";
    }

    throw _handleError(response, data, fallback: "Email verification failed");
  }

  // ----------------------
  // RESEND VERIFICATION
  // ----------------------
  Future<String> resendVerification(String email) async {
    final url = Uri.parse("$baseUrl/auth/resend-verification");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"email": email}),
    );

    final data = _parse(response);

    if (response.statusCode == 200) {
      return data["message"] ?? "Verification email resent";
    }

    throw _handleError(response, data, fallback: "Failed to resend verification");
  }

  // ----------------------
  // LOGOUT
  // ----------------------
  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    // TODO: Also clear from secure storage if implemented
  }

  // ----------------------
  // HELPERS
  // ----------------------
  Map<String, dynamic> _parse(http.Response response) {
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      print("❌ JSON parse error: ${response.body}");
      throw AuthException("Invalid server response");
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

    throw AuthException(msg);
  }
}
