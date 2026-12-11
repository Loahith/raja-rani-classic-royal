import 'user_profile.dart';

/// Status of the account authentication system.
enum AuthStatus {
  /// App is starting or checking stored session.
  initial,

  /// User is signed in with a valid authenticated profile.
  authenticated,

  /// User is not logged in (operating in guest mode).
  unauthenticated,

  /// An error occurred during auth operations.
  error,
}

/// Central state model for authentication and active player profile.
class AuthStateData {
  const AuthStateData({
    this.status = AuthStatus.initial,
    this.profile,
    this.email,
    this.errorMessage,
    this.isLoading = false,
  });

  final AuthStatus status;
  final UserProfile? profile;
  final String? email;
  final String? errorMessage;
  final bool isLoading;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && profile != null;

  bool get isGuest => !isAuthenticated;

  AuthStateData copyWith({
    AuthStatus? status,
    UserProfile? Function()? profile,
    String? Function()? email,
    String? Function()? errorMessage,
    bool? isLoading,
  }) {
    return AuthStateData(
      status: status ?? this.status,
      profile: profile != null ? profile() : this.profile,
      email: email != null ? email() : this.email,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  static const AuthStateData unauthenticated = AuthStateData(
    status: AuthStatus.unauthenticated,
    profile: null,
    email: null,
    errorMessage: null,
    isLoading: false,
  );
}

/// Return object for authentication and account transactions.
class AuthResult {
  const AuthResult({
    required this.isSuccess,
    this.errorMessage,
    this.profile,
    this.requiresEmailVerification = false,
  });

  final bool isSuccess;
  final String? errorMessage;
  final UserProfile? profile;
  final bool requiresEmailVerification;

  factory AuthResult.success({
    UserProfile? profile,
    bool requiresEmailVerification = false,
  }) {
    return AuthResult(
      isSuccess: true,
      profile: profile,
      requiresEmailVerification: requiresEmailVerification,
    );
  }

  factory AuthResult.failure(String errorMessage) {
    return AuthResult(
      isSuccess: false,
      errorMessage: errorMessage,
    );
  }
}
