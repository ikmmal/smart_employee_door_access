import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';

/// Service for biometric authentication.
class BiometricService {
  static final BiometricService _instance = BiometricService._internal();
  factory BiometricService() => _instance;
  BiometricService._internal();

  final LocalAuthentication _localAuth = LocalAuthentication();
  SharedPreferences? _prefs;

  /// Initialize biometric service
  Future<bool> initialize() async {
    _prefs ??= await SharedPreferences.getInstance();
    return true;
  }

  /// Check if biometric is available
  Future<bool> isBiometricAvailable() async {
    try {
      final isAvailable = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return isAvailable && isDeviceSupported;
    } catch (e) {
      return false;
    }
  }

  /// Check if user has already authenticated today
  Future<bool> isAuthenticatedToday() async {
    await initialize();
    final lastAuthDate = _prefs?.getString(AppConstants.lastBiometricAuthDateKey);
    if (lastAuthDate == null) {
      return false;
    }

    final storedDate = DateTime.parse(lastAuthDate);
    final now = DateTime.now();
    
    return storedDate.year == now.year &&
        storedDate.month == now.month &&
        storedDate.day == now.day;
  }

  /// Authenticate using biometrics.
  Future<bool> authenticate({
    String reason = 'Please authenticate to access the door',
    bool useErrorDialogs = true,
    bool stickyAuth = true,
    bool requireFreshAuth = true,
  }) async {
    await initialize();

    // For door access, enforce fresh biometric every attempt by default.
    if (!requireFreshAuth && await isAuthenticatedToday()) {
      return true;
    }

    try {
      final isAvailable = await isBiometricAvailable();
      if (!isAvailable) {
        throw Exception('Biometric authentication is not available');
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          useErrorDialogs: useErrorDialogs,
          stickyAuth: stickyAuth,
          biometricOnly: true,
        ),
      );

      if (authenticated) {
        // Save today's date
        await _prefs?.setString(
          AppConstants.lastBiometricAuthDateKey,
          DateTime.now().toIso8601String(),
        );
      }

      return authenticated;
    } catch (e) {
      throw Exception('Biometric authentication failed: ${e.toString()}');
    }
  }

  /// Clear biometric authentication (for testing)
  Future<void> clearBiometricAuth() async {
    await initialize();
    await _prefs?.remove(AppConstants.lastBiometricAuthDateKey);
  }
}
