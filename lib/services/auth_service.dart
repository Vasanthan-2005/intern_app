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
  // TEST CONNECTION (for debugging)
  // ----------------------
  Future<void> testBackendConnection() async {
    try {
      print("🚀 Testing backend reachability...");
      final url = Uri.parse(baseUrl);
      final response =
          await http.get(url).timeout(const Duration(seconds: 15));
      print("✅ Backend reachable! Status: ${response.statusCode}");
      print("📦 Body: ${response.body}");
    } catch (e) {
      print("❌ Backend connection failed: $e");
    }
  }

  // ----------------------
  // TOKEN MANAGEMENT
  // ----------------------
  Future<void> _saveTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;

    // TODO: Save tokens securely using flutter_secure_storage
  }

  Future<void> loadTokens() async {
    // TODO: Implement reading from secure storage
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

    final response = await http
        .post(
          url,
          headers: {
            "Content-Type": "application/json",
            "Accept": "application/json"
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
        .timeout(const Duration(seconds: 20));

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
    print("📤 Request body: ${jsonEncode({"email": email, "password": password})}");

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
          .timeout(const Duration(seconds: 20));

      print("📡 Status: ${response.statusCode}");
      print("📦 Response headers: ${response.headers}");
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

      throw _handleError(response, data, fallback: "Login failed");
    } catch (e) {
      print("❌ Login request error: $e");
      throw AuthException("Network or server error: $e");
    }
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
        "Accept": "application/json",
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
        "Accept": "application/json",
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
  // LOGOUT
  // ----------------------
  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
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
      print("❌ JSON parse error: ${response.body}");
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
    throw AuthException(msg);
  }
}
