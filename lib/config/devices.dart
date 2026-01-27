// lib/config/devices.dart

/// Whitelisted DePixel devices (identified by Service UUIDs)
class AllowedDevices {
  static const List<String> serviceUuids = [
    "454c96f8-1754-45fb-ab8a-98a105c0a191", // your nRF Connect advertiser UUID
    "121b4780-8f48-4a74-a333-1e70edd5ea2b",
    "b9715337-70c4-492a-8f8a-9f4d8dbbece9",
    "34124b58-c912-4ff6-8822-770e998bca34"
  ];
}
