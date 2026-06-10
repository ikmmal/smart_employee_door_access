import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge for Android Host-based Card Emulation (HCE).
///
/// Android side is responsible for:
/// - Serving APDU responses via HostApduService
/// - Tracking active/expired token state
/// - Emitting events when ACR122U requests token data
class HceCardEmulationService {
  HceCardEmulationService._();
  static final HceCardEmulationService _instance = HceCardEmulationService._();
  factory HceCardEmulationService() => _instance;

  static const MethodChannel _methodChannel = MethodChannel(
    'vertex_hce/methods',
  );
  static const EventChannel _eventChannel = EventChannel('vertex_hce/events');

  Stream<Map<String, dynamic>>? _eventStream;

  Stream<Map<String, dynamic>> get events {
    _eventStream ??= _eventChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return event.map(
          (key, value) => MapEntry(key.toString(), value),
        );
      }
      return <String, dynamic>{'type': 'unknown', 'raw': event};
    });
    return _eventStream!;
  }

  Future<bool> isSupported() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('isSupported');
      return result ?? false;
    } catch (e) {
      debugPrint('HCE isSupported error: $e');
      return false;
    }
  }

  Future<void> activateToken({
    required String userId,
    required String token,
    required DateTime expiresAt,
    String? sessionId,
    String? payload,
  }) async {
    await _methodChannel.invokeMethod<void>('activateToken', {
      'userId': userId,
      'token': token,
      'expiresAtMs': expiresAt.millisecondsSinceEpoch,
      'sessionId': sessionId,
      'payload': payload,
      'active': true,
    });
  }

  Future<void> setMessagePayload(String payload) async {
    await _methodChannel.invokeMethod<void>('setMessagePayload', {
      'payload': payload,
    });
  }

  Future<void> deactivateToken({String reason = 'manual'}) async {
    await _methodChannel.invokeMethod<void>('deactivateToken', {
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> getTokenState() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>('getTokenState');
      if (result is Map) {
        return result.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (e) {
      debugPrint('HCE getTokenState error: $e');
    }
    return const <String, dynamic>{'active': false, 'hadApdu': false};
  }
}
