import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/firebase_init_service.dart';
import 'screens/login_screen.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  
  // Initialize Firebase - wait for it to complete
  await FirebaseInitService.initialize();
  
  runApp(const SmartNfcAttendanceApp());
}

class SmartNfcAttendanceApp extends StatelessWidget {
  const SmartNfcAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart NFC Attendance',
      theme: AppTheme.lightTheme,
      home: const LoginScreen(),
    );
  }
}
