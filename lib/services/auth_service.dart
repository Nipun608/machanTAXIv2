import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/user_model.dart';
import 'package:taxiapp/services/storage_service.dart';

/// Service for handling Firebase Authentication
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final StorageService _storageService = StorageService();

  /// Get current user
  User? get currentUser => _auth.currentUser;

  /// Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  /// Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sign in anonymously or fallback to default user
  Future<UserCredential> signInAnonymously() async {
    try {
      // 1. Try Anonymous Sign In
      final userCredential = await _auth.signInAnonymously();
      await _createUserDocument(userCredential.user!);
      await _storageService.setLoggedIn(true);
      return userCredential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'operation-not-allowed' ||
          e.code == 'admin-restricted-operation') {
        // 2. Fallback: Create/Login as a default "Ghost" User
        // This handles cases where Anon Auth is disabled in console
        const ghostEmail = 'admin@machantaxi.com';
        const ghostPass = 'MachanTaxiDefault1!';

        try {
          // Try Login
          final userCredential = await _auth.signInWithEmailAndPassword(
            email: ghostEmail,
            password: ghostPass,
          );
          await _updateLastLogin(userCredential.user!.uid);
          await _storageService.setLoggedIn(true);
          return userCredential;
        } on FirebaseAuthException catch (loginError) {
          if (loginError.code == 'user-not-found') {
            // Try Register
            final userCredential = await _auth.createUserWithEmailAndPassword(
              email: ghostEmail,
              password: ghostPass,
            );
            await _createUserDocument(userCredential.user!);
            await _storageService.setLoggedIn(true);
            return userCredential;
          }
          throw _handleAuthException(loginError);
        }
      }
      throw _handleAuthException(e);
    }
  }

  /// Sign in with email and password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    try {
      // Sign in with Firebase
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Update last login in Firestore
      await _updateLastLogin(userCredential.user!.uid);

      // Save credentials if Remember Me is enabled
      if (rememberMe) {
        await _storageService.saveLoginCredentials(email, password);
      } else {
        await _storageService.clearLoginCredentials();
      }

      // Mark as logged in
      await _storageService.setLoggedIn(true);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Register new user with email and password
  Future<UserCredential> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      // Create user in Firebase Auth
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Create user document in Firestore
      await _createUserDocument(userCredential.user!);

      // Mark as logged in
      await _storageService.setLoggedIn(true);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Auto sign in using saved credentials
  Future<UserCredential?> autoSignIn() async {
    try {
      final rememberMe = await _storageService.isRememberMeEnabled();

      if (!rememberMe) {
        return null;
      }

      final email = await _storageService.getSavedEmail();
      final password = await _storageService.getSavedPassword();

      if (email == null || password == null) {
        return null;
      }

      return await signInWithEmailAndPassword(
        email: email,
        password: password,
        rememberMe: true,
      );
    } catch (e) {
      // Clear credentials if auto sign-in fails
      await _storageService.clearLoginCredentials();
      return null;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    await _auth.signOut();
    await _storageService.clearLoginCredentials();
    await _storageService.setLoggedIn(false);
  }

  /// Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Update user password
  Future<void> updatePassword(String newPassword) async {
    try {
      await _auth.currentUser?.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Delete user account
  Future<void> deleteAccount() async {
    try {
      final uid = currentUserId;
      if (uid != null) {
        // Delete user document from Firestore
        await _firestore.collection('users').doc(uid).delete();

        // Delete user from Firebase Auth
        await _auth.currentUser?.delete();

        // Clear local storage
        await _storageService.clearAll();
      }
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Get user document from Firestore
  Future<UserModel?> getUserDocument(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return UserModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user document: $e');
    }
  }

  /// Create user document in Firestore
  Future<void> _createUserDocument(User user) async {
    final userModel = UserModel(
      uid: user.uid,
      email: user.email ?? '',
      createdAt: DateTime.now(),
      lastLogin: DateTime.now(),
    );

    await _firestore
        .collection('users')
        .doc(user.uid)
        .set(userModel.toFirestore());
  }

  /// Update last login timestamp
  Future<void> _updateLastLogin(String uid) async {
    await _firestore.collection('users').doc(uid).update({
      'lastLogin': Timestamp.now(),
    });
  }

  /// Handle Firebase Auth exceptions
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No user found with this email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      default:
        return 'Authentication error: ${e.message}';
    }
  }
}
