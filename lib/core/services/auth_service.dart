import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/auth_state_data.dart';
import '../models/user_profile.dart';
import 'profile_service.dart';

/// Abstract service managing user authentication and active session.
abstract class AuthService {
  /// Initializes the auth service and checks for existing session.
  Future<void> initialize();

  /// Stream of authentication state transitions.
  Stream<AuthStateData> get authStateStream;

  /// Current snapshot of auth state.
  AuthStateData get currentAuthState;

  /// Registers a new account with email, password, and player profile data.
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String avatarId = 'raja',
  });

  /// Authenticates with email and password.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  });

  /// Authenticates via Google OAuth.
  Future<AuthResult> signInWithGoogle();

  /// Authenticates via Facebook OAuth.
  Future<AuthResult> signInWithFacebook();

  /// Logs out of the current account.
  Future<void> signOut();

  /// Sends a password recovery email.
  Future<AuthResult> sendPasswordResetEmail(String email);

  /// Updates password for the authenticated user (e.g. from reset password link).
  Future<AuthResult> updatePassword(String newPassword);

  /// Refreshes the active profile from the backend.
  Future<void> refreshProfile();

  /// Cleans up any streams or listeners.
  void dispose();
}

/// Supabase implementation of [AuthService].
class SupabaseAuthService implements AuthService {
  SupabaseAuthService({
    SupabaseClient? client,
    ProfileService? profileService,
  })  : _client = client ?? SupabaseConfig.client,
        _profileService = profileService ??
            SupabaseProfileService(client: client ?? SupabaseConfig.client);

  final SupabaseClient? _client;
  final ProfileService _profileService;

  final _authStateController = StreamController<AuthStateData>.broadcast();
  StreamSubscription<AuthState>? _sub;
  AuthStateData _currentState = const AuthStateData(status: AuthStatus.initial);

  @override
  Stream<AuthStateData> get authStateStream => _authStateController.stream;

  @override
  AuthStateData get currentAuthState => _currentState;

  SupabaseClient? get client => _client ?? SupabaseConfig.client;

  Future<SupabaseClient?> _ensureClient() async {
    final existing = client;
    if (existing != null) return existing;
    if (SupabaseConfig.isConfigured && !SupabaseConfig.isInitialized) {
      await SupabaseConfig.initialize();
    }
    return client;
  }

  String _unavailableMessage() => SupabaseConfig.isConfigured
      ? 'Unable to connect to cloud authentication. Please check your internet connection and try again.'
      : 'Supabase is not configured. Please set SUPABASE_URL and SUPABASE_ANON_KEY.';

  void _emit(AuthStateData state) {
    _currentState = state;
    if (!_authStateController.isClosed) {
      _authStateController.add(state);
    }
  }

  @override
  Future<void> initialize() async {
    final c = await _ensureClient();
    if (c == null) {
      _emit(AuthStateData.unauthenticated);
      return;
    }

    try {
      final session = c.auth.currentSession;
      if (session != null) {
        await _loadProfileAndEmit(session.user.id, session.user.email);
      } else {
        _emit(AuthStateData.unauthenticated);
      }

      _sub = c.auth.onAuthStateChange.listen((data) async {
        final event = data.event;
        final user = data.session?.user;

        if (event == AuthChangeEvent.initialSession ||
            event == AuthChangeEvent.signedIn ||
            event == AuthChangeEvent.tokenRefreshed ||
            event == AuthChangeEvent.userUpdated) {
          if (user != null) {
            await _loadProfileAndEmit(user.id, user.email);
          }
        } else if (event == AuthChangeEvent.signedOut) {
          _emit(AuthStateData.unauthenticated);
        } else if (event == AuthChangeEvent.passwordRecovery) {
          if (user != null) {
            await _loadProfileAndEmit(user.id, user.email);
          }
        }
      });
    } catch (e, stack) {
      debugPrint('[SupabaseAuthService] initialize error: $e\n$stack');
      _emit(AuthStateData.unauthenticated);
    }
  }

  Future<void> _loadProfileAndEmit(String userId, String? email) async {
    try {
      var profile = await _profileService.fetchProfile(userId);
      if (profile == null) {
        // Fallback or wait momentarily for database trigger
        final user = client?.auth.currentUser;
        final rawUsername = (user?.userMetadata?['username'] as String?)?.trim();
        final resolvedUsername = (rawUsername != null && rawUsername.isNotEmpty)
            ? rawUsername
            : 'player_${userId.replaceAll('-', '').substring(0, 8)}';

        final metaDisplayName = (user?.userMetadata?['display_name'] as String?)?.trim() ??
            (user?.userMetadata?['full_name'] as String?)?.trim() ??
            (user?.userMetadata?['name'] as String?)?.trim();
        final resolvedDisplayName =
            (metaDisplayName != null && metaDisplayName.isNotEmpty)
                ? (metaDisplayName.length > 32
                    ? metaDisplayName.substring(0, 32)
                    : metaDisplayName)
                : 'Royal Player';

        final rawAvatar = user?.userMetadata?['avatar_id'] as String? ?? 'raja';

        final newProfile = UserProfile(
          id: userId,
          username: resolvedUsername,
          displayName: resolvedDisplayName,
          email: email,
          avatarId: rawAvatar,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        try {
          profile = await _profileService.createProfile(newProfile);
        } catch (_) {
          profile = newProfile;
        }
      } else if (email != null && profile.email != email) {
        profile = profile.copyWith(email: email);
      }

      _emit(
        AuthStateData(
          status: AuthStatus.authenticated,
          profile: profile,
          email: email,
          isLoading: false,
        ),
      );
    } catch (e, stack) {
      debugPrint('[SupabaseAuthService] _loadProfileAndEmit error: $e\n$stack');
      _emit(
        AuthStateData(
          status: AuthStatus.authenticated,
          profile: UserProfile(
            id: userId,
            username: 'player_${userId.substring(0, userId.length > 8 ? 8 : userId.length)}',
            displayName: 'Royal Player',
            email: email,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          email: email,
          isLoading: false,
        ),
      );
    }
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String avatarId = 'raja',
  }) async {
    final c = await _ensureClient();
    if (c == null) {
      return AuthResult.failure(_unavailableMessage());
    }

    try {
      _emit(_currentState.copyWith(isLoading: true));

      // 1. Check if username is already taken in profiles table
      final isAvailable = await _profileService.isUsernameAvailable(username);
      if (!isAvailable) {
        _emit(_currentState.copyWith(isLoading: false));
        return AuthResult.failure('Username "$username" is already taken. Please choose another.');
      }

      // 2. Perform Supabase Sign Up
      final authResponse = await c.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'username': username.trim(),
          'display_name': displayName.trim(),
          'avatar_id': avatarId,
        },
      );

      final user = authResponse.user;
      if (user == null) {
        _emit(_currentState.copyWith(isLoading: false));
        return AuthResult.failure('Failed to create account. Please try again.');
      }

      // If email confirmation is enabled, session may be null
      final session = authResponse.session;
      final profile = UserProfile(
        id: user.id,
        username: username.trim(),
        displayName: displayName.trim(),
        email: email.trim(),
        avatarId: avatarId,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (session != null) {
        // Create or ensure profile row
        try {
          await _profileService.createProfile(profile);
        } catch (_) {}

        _emit(
          AuthStateData(
            status: AuthStatus.authenticated,
            profile: profile,
            email: email.trim(),
            isLoading: false,
          ),
        );
        return AuthResult.success(profile: profile);
      } else {
        _emit(
          AuthStateData(
            status: AuthStatus.unauthenticated,
            isLoading: false,
          ),
        );
        return AuthResult.success(
          profile: profile,
          requiresEmailVerification: true,
        );
      }
    } on AuthException catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure(_mapAuthError(e));
    } on PostgrestException catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      if (e.code == '42501') {
        return AuthResult.failure(
          'Database permission error on profiles table. Please run the GRANT SQL in Supabase SQL Editor.',
        );
      }
      return AuthResult.failure('Database error: ${e.message}');
    } catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('Registration failed: ${_formatGenericError(e)}');
    }
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final c = await _ensureClient();
    if (c == null) {
      return AuthResult.failure(_unavailableMessage());
    }

    try {
      _emit(_currentState.copyWith(isLoading: true));

      final response = await c.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        _emit(_currentState.copyWith(isLoading: false));
        return AuthResult.failure('Sign in failed. Please check your credentials.');
      }

      await _loadProfileAndEmit(user.id, user.email);
      return AuthResult.success(profile: _currentState.profile);
    } on AuthException catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure(_mapAuthError(e));
    } catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('Unable to sign in: ${_formatGenericError(e)}');
    }
  }

  @override
  Future<AuthResult> signInWithGoogle() =>
      _signInWithOAuthProvider(OAuthProvider.google, 'Google');

  @override
  Future<AuthResult> signInWithFacebook() =>
      _signInWithOAuthProvider(OAuthProvider.facebook, 'Facebook');

  Future<AuthResult> _signInWithOAuthProvider(
    OAuthProvider provider,
    String providerLabel,
  ) async {
    final c = await _ensureClient();
    if (c == null) {
      return AuthResult.failure(_unavailableMessage());
    }

    try {
      _emit(_currentState.copyWith(isLoading: true));
      final launched = await c.auth.signInWithOAuth(
        provider,
        redirectTo: kIsWeb
    ? Uri.base.origin
    : 'io.supabase.flutter://login-callback/',
      );
      _emit(_currentState.copyWith(isLoading: false));
      if (!launched) {
        return AuthResult.failure(
          'Unable to open $providerLabel sign-in. Please try again.',
        );
      }
      return AuthResult.success(profile: _currentState.profile);
    } on AuthException catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure(_mapAuthError(e));
    } catch (e) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('$providerLabel sign-in error: ${_formatGenericError(e)}');
    }
  }

  @override
  Future<void> signOut() async {
    final c = client;
    try {
      _emit(_currentState.copyWith(isLoading: true));
      if (c != null) {
        await c.auth.signOut();
      }
    } catch (e) {
      debugPrint('[SupabaseAuthService] signOut error: $e');
    } finally {
      _emit(AuthStateData.unauthenticated);
    }
  }

  @override
  Future<AuthResult> sendPasswordResetEmail(String email) async {
    final c = await _ensureClient();
    if (c == null) {
      return AuthResult.failure(_unavailableMessage());
    }

    try {
      await c.auth.resetPasswordForEmail(email.trim());
      return AuthResult.success();
    } on AuthException catch (e) {
      return AuthResult.failure(_mapAuthError(e));
    } catch (e) {
      return AuthResult.failure('Could not send reset email: ${_formatGenericError(e)}');
    }
  }

  @override
  Future<AuthResult> updatePassword(String newPassword) async {
    final c = await _ensureClient();
    if (c == null) {
      return AuthResult.failure(_unavailableMessage());
    }

    try {
      await c.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      return AuthResult.success();
    } on AuthException catch (e) {
      return AuthResult.failure(_mapAuthError(e));
    } catch (e) {
      return AuthResult.failure('Could not update password: ${_formatGenericError(e)}');
    }
  }

  @override
  Future<void> refreshProfile() async {
    final c = await _ensureClient();
    final user = c?.auth.currentUser;
    if (user != null) {
      await _loadProfileAndEmit(user.id, user.email);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _authStateController.close();
  }

  String _mapAuthError(AuthException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid credentials') ||
        msg.contains('email not confirmed')) {
      return 'Invalid email or password. Please verify your credentials.';
    }
    if (msg.contains('user already registered') || msg.contains('already registered')) {
      return 'An account with this email address already exists.';
    }
    if (msg.contains('password should be at least')) {
      return 'Password must be at least 6 characters long.';
    }
    if (msg.contains('rate limit')) {
      return 'Too many attempts. Please wait a few moments and try again.';
    }
    return e.message;
  }

  String _formatGenericError(Object e) {
    final s = e.toString();
    if (s.toLowerCase().contains('socketexception') ||
        s.toLowerCase().contains('failed host lookup') ||
        s.toLowerCase().contains('clientexception')) {
      return 'Network connection unavailable. Please check your internet connection.';
    }
    return 'An unexpected error occurred. Please try again.';
  }
}

/// In-memory mock implementation of [AuthService] for automated testing and offline development.
class InMemoryAuthService implements AuthService {
  InMemoryAuthService({
    ProfileService? profileService,
    AuthStateData? initialAuthState,
  })  : _profileService = profileService ?? InMemoryProfileService(),
        _currentState = initialAuthState ?? AuthStateData.unauthenticated;

  final ProfileService _profileService;
  final _authStateController = StreamController<AuthStateData>.broadcast();
  AuthStateData _currentState;

  final Map<String, String> _passwords = {}; // email -> password
  final Map<String, String> _emailToId = {}; // email -> userId

  @override
  Stream<AuthStateData> get authStateStream => _authStateController.stream;

  @override
  AuthStateData get currentAuthState => _currentState;

  void _emit(AuthStateData state) {
    _currentState = state;
    if (!_authStateController.isClosed) {
      _authStateController.add(state);
    }
  }

  @override
  Future<void> initialize() async {
    _emit(_currentState);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
    String avatarId = 'raja',
  }) async {
    _emit(_currentState.copyWith(isLoading: true));

    final normalizedEmail = email.trim().toLowerCase();
    if (_passwords.containsKey(normalizedEmail)) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('An account with this email address already exists.');
    }

    final available = await _profileService.isUsernameAvailable(username);
    if (!available) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('Username "$username" is already taken.');
    }

    final userId = 'mock_user_${DateTime.now().millisecondsSinceEpoch}';
    final profile = UserProfile(
      id: userId,
      username: username.trim(),
      displayName: displayName.trim(),
      email: normalizedEmail,
      avatarId: avatarId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await _profileService.createProfile(profile);
    _passwords[normalizedEmail] = password;
    _emailToId[normalizedEmail] = userId;

    final newState = AuthStateData(
      status: AuthStatus.authenticated,
      profile: profile,
      email: normalizedEmail,
      isLoading: false,
    );
    _emit(newState);
    return AuthResult.success(profile: profile);
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    _emit(_currentState.copyWith(isLoading: true));

    final normalizedEmail = email.trim().toLowerCase();
    final storedPass = _passwords[normalizedEmail];
    if (storedPass == null || storedPass != password) {
      _emit(_currentState.copyWith(isLoading: false));
      return AuthResult.failure('Invalid email or password. Please try again.');
    }

    final userId = _emailToId[normalizedEmail]!;
    final profile = await _profileService.fetchProfile(userId);

    final newState = AuthStateData(
      status: AuthStatus.authenticated,
      profile: profile,
      email: normalizedEmail,
      isLoading: false,
    );
    _emit(newState);
    return AuthResult.success(profile: profile);
  }

  @override
  Future<AuthResult> signInWithGoogle() async {
    _emit(_currentState.copyWith(isLoading: true));
    const userId = 'mock_google_user';
    const email = 'royal_google_player@gmail.com';
    var profile = await _profileService.fetchProfile(userId);
    if (profile == null) {
      profile = UserProfile(
        id: userId,
        username: 'royal_google_noble',
        displayName: 'Google Knight',
        email: email,
        avatarId: 'rajkumar',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _profileService.createProfile(profile);
    }
    final newState = AuthStateData(
      status: AuthStatus.authenticated,
      profile: profile,
      email: email,
      isLoading: false,
    );
    _emit(newState);
    return AuthResult.success(profile: profile);
  }

  @override
  Future<AuthResult> signInWithFacebook() async {
    _emit(_currentState.copyWith(isLoading: true));
    const userId = 'mock_fb_user';
    const email = 'royal_fb_player@facebook.com';
    var profile = await _profileService.fetchProfile(userId);
    if (profile == null) {
      profile = UserProfile(
        id: userId,
        username: 'royal_fb_champion',
        displayName: 'Facebook Champion',
        email: email,
        avatarId: 'senapati',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _profileService.createProfile(profile);
    }
    final newState = AuthStateData(
      status: AuthStatus.authenticated,
      profile: profile,
      email: email,
      isLoading: false,
    );
    _emit(newState);
    return AuthResult.success(profile: profile);
  }

  @override
  Future<void> signOut() async {
    _emit(AuthStateData.unauthenticated);
  }

  @override
  Future<AuthResult> sendPasswordResetEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!_passwords.containsKey(normalized)) {
      // In production, often doesn't reveal if email exists, but return success
      return AuthResult.success();
    }
    return AuthResult.success();
  }

  @override
  Future<AuthResult> updatePassword(String newPassword) async {
    if (!_currentState.isAuthenticated || _currentState.email == null) {
      return AuthResult.failure('Not authenticated.');
    }
    _passwords[_currentState.email!] = newPassword;
    return AuthResult.success();
  }

  @override
  Future<void> refreshProfile() async {
    if (_currentState.profile != null) {
      final updated = await _profileService.fetchProfile(_currentState.profile!.id);
      if (updated != null) {
        _emit(_currentState.copyWith(profile: () => updated));
      }
    }
  }

  @override
  void dispose() {
    _authStateController.close();
  }
}
