/// Application-wide constants
class AppConstants {
  AppConstants._();

  // NFC Messages
  static const String nfcNotAvailable = 'NFC is not available on this device';
  static const String nfcNotEnabled = 'Please enable NFC in settings';
  static const String nfcScanError = 'Failed to scan NFC tag';
  static const String nfcScanSuccess = 'NFC tag scanned successfully';

  // Attendance Messages
  static const String attendanceRecorded = 'Attendance recorded successfully';
  static const String attendanceError = 'Failed to record attendance';

  // Authentication Messages
  static const String loginSuccess = 'Login successful';
  static const String loginError = 'Login failed. Please check your credentials';
  static const String logoutSuccess = 'Logged out successfully';

  // Biometric Messages
  static const String biometricNotAvailable = 'Biometric authentication is not available';
  static const String biometricNotEnrolled = 'No biometrics enrolled on this device';
  static const String biometricAuthSuccess = 'Biometric authentication successful';
  static const String biometricAuthError = 'Biometric authentication failed';

  // Storage Keys
  static const String lastBiometricAuthDateKey = 'last_biometric_auth_date';
  static const String userIdKey = 'user_id';
  static const String tokenKey = 'token';
  static const String loginStatusKey = 'login_status';
}
