import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final instance = ApiService._();

  String get baseUrl => AuthService.baseUrl;

  // Sync Activity Logs
  Future<void> syncActivity(List<Map<String, dynamic>> logs) async {
    final token = AuthService.instance.accessToken;
    if (token == null) throw ApiException("Not logged in");

    final url = Uri.parse("$baseUrl/auth/activity/sync");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              "Authorization": "Bearer $token",
            },
            body: jsonEncode(logs),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException("Sync failed: ${response.body}");
      }
    } catch (e) {
      throw ApiException("Sync error: $e");
    }
  }

  // Get Stats
  Future<List<dynamic>> getActivityStats({
    required String period, // day, week, month
    required DateTime date,
  }) async {
    final token = AuthService.instance.accessToken;
    if (token == null) throw ApiException("Not logged in");

    // Format date YYYY-MM-DD
    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    final url =
        Uri.parse("$baseUrl/auth/activity/stats?period=$period&date=$dateStr");

    try {
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as List<dynamic>;
      } else {
        throw ApiException("Fetch stats failed: ${response.body}");
      }
    } catch (e) {
      throw ApiException("Fetch stats error: $e");
    }
  }
}
