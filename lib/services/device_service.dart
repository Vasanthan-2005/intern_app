import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'auth_service.dart';

class DeviceService {
  DeviceService._();
  static final instance = DeviceService._();

  static String get baseUrl => dotenv.env['DEVICE_BASE_URL'] ?? "http://192.168.0.7:8082";

  Future<void> registerDevice({
    required String deviceId,
    required String name,
    required String type,
    String? firmwareVersion,
    String? deviceToken,
  }) async {
    final url = Uri.parse("$baseUrl/devices/register");
    final token = AuthService.instance.accessToken;

    if (token == null) {
      debugPrint("❌ Cannot register device: No access token");
      return;
    }

    try {
      final body = {
        "device_id": deviceId,
        "device_name": name,
        "device_type": type,
        "firmware_version": firmwareVersion ?? "1.0.0",
        "device_token": deviceToken ?? "",
      };

      debugPrint("📤 Registering device: $body");

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint("✅ Device registered successfully");
      } else {
        debugPrint("❌ Failed to register device: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("❌ Device registration error: $e");
    }
  }

  Future<Map<String, dynamic>?> checkForFirmwareUpdate(String deviceId) async {
    final url = Uri.parse("$baseUrl/devices/$deviceId/check-update");
    debugPrint("🔍 Checking for updates at: $url");
    final token = AuthService.instance.accessToken;

    if (token == null) {
      debugPrint("❌ No access token available for update check.");
      return null;
    }
    
    debugPrint("🔑 Using Access Token (first 10 chars): ${token.substring(0, token.length > 10 ? 10 : token.length)}...");

    try {
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );
      
      debugPrint("📡 Check Update Response Code: ${response.statusCode}");

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        debugPrint("❌ Check update failed: ${response.statusCode}");
        return null;
      }
    } catch (e) {
      debugPrint("❌ Check update error: $e");
      return null;
    }
  }

  Future<File?> downloadFirmware(String url, Function(double) onProgress) async {
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await http.Client().send(request);

      if (response.statusCode != 200) {
        debugPrint("❌ Download failed: ${response.statusCode}");
        return null;
      }

      final contentLength = response.contentLength ?? 0;
      final directory = await getTemporaryDirectory();
      // Extract filename from URL or use default
      String fileName = "firmware_update.bin";
      try {
         fileName = url.split('/').last;
      } catch (_) {}
      
      final file = File('${directory.path}/$fileName');
      final sink = file.openWrite();

      int receivedBytes = 0;
      await response.stream.listen(
        (chunk) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (contentLength > 0) {
            onProgress(receivedBytes / contentLength);
          }
        },
        onDone: () async {
          await sink.close();
        },
        onError: (e) {
          debugPrint("❌ Download stream error: $e");
          sink.close();
        },
        cancelOnError: true,
      ).asFuture();

      return file;
    } catch (e) {
      debugPrint("❌ Download firmware error: $e");
      return null;
    }
  }

  Future<String?> getStoredFirmwareVersion(String deviceId) async {
    final url = Uri.parse("$baseUrl/devices/$deviceId/firmware");
    final token = AuthService.instance.accessToken;
    if (token == null) return null;

    try {
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['firmware_version'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint("❌ Get Stored FW Error: $e");
      return null;
    }
  }
}
