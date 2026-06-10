import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Service for Firebase Authentication
class FirebaseAuthService {
  static final FirebaseAuthService _instance = FirebaseAuthService._internal();
  factory FirebaseAuthService() => _instance;
  FirebaseAuthService._internal();

  FirebaseAuth? _auth;

  FirebaseAuth get _firebaseAuth {
    if (_auth != null) return _auth!;
    try {
      _auth = FirebaseAuth.instance;
      return _auth!;
    } catch (e) {
      throw Exception('Firebase not initialized. Please configure Firebase first.');
    }
  }

  /// Check if Firebase is available
  bool get isFirebaseAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Get current Firebase user
  User? get currentFirebaseUser {
    try {
      return _firebaseAuth.currentUser;
    } catch (e) {
      return null;
    }
  }

  /// Get current user ID
  String? get currentUserId {
    try {
      return _firebaseAuth.currentUser?.uid;
    } catch (e) {
      return null;
    }
  }

  /// Sign in with email and password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (!isFirebaseAvailable) {
      throw Exception('Firebase is not configured. Please set up Firebase first.');
    }
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception('Authentication failed: ${e.message}');
    } catch (e) {
      throw Exception('Sign in error: ${e.toString()}');
    }
  }

  /// Sign out
  Future<void> signOut() async {
    if (!isFirebaseAvailable) return;
    await _firebaseAuth.signOut();
  }

  /// Check if user is signed in
  bool get isSignedIn {
    try {
      return _firebaseAuth.currentUser != null;
    } catch (e) {
      return false;
    }
  }

  /// Stream of auth state changes
  Stream<User?> get authStateChanges {
    try {
      return _firebaseAuth.authStateChanges();
    } catch (e) {
      return const Stream.empty();
    }
  }
}
