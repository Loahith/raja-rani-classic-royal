import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/auth_state_data.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';

/// Central controller for authentication, session restoration, and profile operations.
class AccountController extends ChangeNotifier {
  AccountController({
    AuthService? authService,
    ProfileService? profileService,
  })  : _authService = authService ?? SupabaseAuthService(),
        _profileService = profileService ?? SupabaseProfileService() {
    _authSubscription = _authService.authStateStream.listen((newState) {
      _state = newState;
      notifyListeners();
    });
  }

  final AuthService _authService;
  final ProfileService _profileService;
  StreamSubscription<AuthStateData>? _authSubscription;

  AuthStateData _state = const AuthStateData(status: AuthStatus.initial);
  AuthStateData get state => _state;

  bool get isAuthenticated => _state.isAuthenticated;
  bool get isGuest => _state.isGuest;
  bool get isLoading => _state.isLoading;
  UserProfile? get profile => _state.profile;
  String? get errorMessage => _state.errorMessage;

  /// Initializes auth service and restores any persisted session.
  Future<void> initialize() async {
    await _authService.initialize();
    _state = _authService.currentAuthState;
    notifyListeners();
  }

  // ===========================================================================
  // VALIDATION HELPERS
  // ===========================================================================

  /// Validates standard email address format.
  String? validateEmail(String? email) {
    if (email == null || email.trim().isEmpty) {
      return 'Email address is required.';
    }
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(email.trim())) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  /// Validates password strength (minimum 6 characters).
  String? validatePassword(String? password) {
    if (password == null || password.isEmpty) {
      return 'Password is required.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  /// Validates that password and confirm password match.
  String? validateConfirmPassword(String? password, String? confirmPassword) {
    if (confirmPassword == null || confirmPassword.isEmpty) {
      return 'Please confirm your password.';
    }
    if (password != confirmPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  /// Validates username format (3-24 characters, alphanumeric & underscore).
  String? validateUsername(String? username) {
    if (username == null || username.trim().isEmpty) {
      return 'Username is required.';
    }
    final trimmed = username.trim();
    if (trimmed.length < 3) {
      return 'Username must be at least 3 characters.';
    }
    if (trimmed.length > 24) {
      return 'Username must be at most 24 characters.';
    }
    final regex = RegExp(r'^[a-zA-Z0-9_]+$');
    if (!regex.hasMatch(trimmed)) {
      return 'Only letters, numbers, and underscores are allowed.';
    }
    return null;
  }

  /// Validates player display name.
  String? validateDisplayName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return 'Display name is required.';
    }
    final trimmed = name.trim();
    if (trimmed.length > 32) {
      return 'Display name must be at most 32 characters.';
    }
    return null;
  }

  // ===========================================================================
  // AUTHENTICATION OPERATIONS
  // ===========================================================================

  /// Registers a new player account.
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String avatarId = 'raja',
  }) async {
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    final passErr = validatePassword(password);
    if (passErr != null) return AuthResult.failure(passErr);

    final userErr = validateUsername(username);
    if (userErr != null) return AuthResult.failure(userErr);

    final nameErr = validateDisplayName(displayName);
    if (nameErr != null) return AuthResult.failure(nameErr);

    final result = await _authService.signUp(
      email: email,
      password: password,
      username: username,
      displayName: displayName,
      avatarId: avatarId,
    );
    _state = _authService.currentAuthState;
    notifyListeners();

    return result;
  }

  /// Authenticates player with email and password.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    if (password.isEmpty) {
      return AuthResult.failure('Please enter your password.');
    }

    final result = await _authService.signIn(
      email: email,
      password: password,
    );
    _state = _authService.currentAuthState;
    notifyListeners();

    return result;
  }

  /// Authenticates using Google OAuth.
  Future<AuthResult> signInWithGoogle() async {
    final result = await _authService.signInWithGoogle();
    _state = _authService.currentAuthState;
    notifyListeners();
    return result;
  }

  /// Authenticates using Facebook OAuth.
  Future<AuthResult> signInWithFacebook() async {
    final result = await _authService.signInWithFacebook();
    _state = _authService.currentAuthState;
    notifyListeners();
    return result;
  }

  /// Enters local guest mode without an account.
  void continueAsGuest() {
    _state = AuthStateData.unauthenticated;
    notifyListeners();
  }

  /// Logs out of the current account and returns to guest mode.
  Future<void> signOut() async {
    await _authService.signOut();
    _state = _authService.currentAuthState;
    notifyListeners();
  }

  /// Sends a password reset email via Supabase.
  Future<AuthResult> sendPasswordResetEmail(String email) async {
    final emailErr = validateEmail(email);
    if (emailErr != null) return AuthResult.failure(emailErr);

    return await _authService.sendPasswordResetEmail(email);
  }

  /// Updates the password for the current user.
  Future<AuthResult> updatePassword(String newPassword) async {
    final passErr = validatePassword(newPassword);
    if (passErr != null) return AuthResult.failure(passErr);

    return await _authService.updatePassword(newPassword);
  }

  // ===========================================================================
  // PROFILE OPERATIONS
  // ===========================================================================

  /// Updates profile information (display name, username, avatar).
  Future<AuthResult> updateProfile({
    String? displayName,
    String? username,
    String? avatarId,
  }) async {
    final current = _state.profile;
    if (current == null) {
      return AuthResult.failure('Not authenticated.');
    }

    if (displayName != null) {
      final nameErr = validateDisplayName(displayName);
      if (nameErr != null) return AuthResult.failure(nameErr);
    }

    if (username != null && username != current.username) {
      final userErr = validateUsername(username);
      if (userErr != null) return AuthResult.failure(userErr);

      final isAvailable = await _profileService.isUsernameAvailable(
        username,
        excludeUserId: current.id,
      );
      if (!isAvailable) {
        return AuthResult.failure('Username "$username" is already taken.');
      }
    }

    try {
      _state = _state.copyWith(isLoading: true);
      notifyListeners();

      final updatedProfile = await _profileService.updateProfile(
        userId: current.id,
        displayName: displayName,
        username: username,
        avatarId: avatarId,
      );

      _state = _state.copyWith(
        profile: () => updatedProfile,
        isLoading: false,
        errorMessage: () => null,
      );
      notifyListeners();
      return AuthResult.success(profile: updatedProfile);
    } catch (e) {
      _state = _state.copyWith(isLoading: false);
      notifyListeners();
      return AuthResult.failure('Failed to update profile: $e');
    }
  }

  /// Quickly updates the selected profile avatar.
  Future<AuthResult> changeAvatar(String avatarId) async {
    return updateProfile(avatarId: avatarId);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authService.dispose();
    super.dispose();
  }
}
