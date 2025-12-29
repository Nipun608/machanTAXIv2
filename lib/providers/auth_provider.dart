import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/user_model.dart';
// import 'package:firebase_auth/firebase_auth.dart'; // Removed
// import 'package:taxiapp/services/auth_service.dart'; // Removed

/// Provider for managing "mock" authentication state
class AuthProvider with ChangeNotifier {
  // Hardcoded ID to keep data consistent for the single user
  final String _staticUserId = 'taxi_admin';

  final bool _isLoading = false;
  String? _errorMessage;

  // Getters
  // We mock a User object or just return null/custom object if needed.
  // However, the app mainly needs `userId`.
  dynamic get user => null; // No Firebase User
  UserModel? get userModel => UserModel(
    uid: _staticUserId,
    email: 'admin@taxiapp.com',
    createdAt: DateTime.now(),
    lastLogin: DateTime.now(),
  ); // Mock model

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // ALWAYS True - No login needed
  bool get isAuthenticated => true;

  // Static ID
  String? get userId => _staticUserId;
  bool get rememberMe => true;

  AuthProvider() {
    // No listening to streams. We are always "ready".
  }

  // Mock methods to satisfy any remaining calls (though we removed most)
  Future<bool> signIn({String? email, String? password}) async {
    return true;
  }

  Future<bool> register({String? email, String? password}) async {
    return true;
  }

  Future<bool> signInAnonymously() async {
    return true;
  } // Just return success

  Future<bool> autoSignIn() async {
    return true;
  } // Always success

  Future<void> signOut() async {
    // duplicate logic implies "restarting" session but we are persistent.
    // Do nothing or clear state? User said "remove logout", so this shouldn't be called.
    notifyListeners();
  }
}
