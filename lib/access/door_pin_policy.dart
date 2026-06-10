import '../services/door_pin_service.dart';

/// Door access PIN verification (Firestore-backed).
final class DoorPinPolicy {
  DoorPinPolicy._();

  static Future<bool> verify(String? role, String pin) =>
      DoorPinService.instance.verify(role, pin);
}
