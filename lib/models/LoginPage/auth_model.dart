/// Represents the possible results of an authentication attempt.
enum AuthenticationResult {
  success,
  failure,
  error,
  unavailable,
}

/// Represents the authentication state of the user.
///
/// Used to manage login status, local authentication preference,
/// and the result of the most recent authentication attempt.
class AuthModel {
  /// Whether the user currently holds a valid logged-in session.
  final bool isLoggedIn;
  /// Whether the user opted in to device biometric/PIN unlock on app start.
  final bool useLocalAuth;
  /// Outcome of the most recent local authentication attempt, or `null` if none ran yet.
  final AuthenticationResult? authResult;

  /// Creates an [AuthModel] instance.
  ///
  /// Defaults:
  /// - [isLoggedIn] = false
  /// - [useLocalAuth] = false
  /// - [authResult] = null
  AuthModel({
    this.isLoggedIn = false,
    this.useLocalAuth = false,
    this.authResult,
  });

  /// Returns a copy of this [AuthModel] with updated values.
  ///
  /// Only the provided parameters will be replaced.
  /// Other values will retain their current state.
  AuthModel copyWith({
    bool? isLoggedIn,
    bool? useLocalAuth,
    AuthenticationResult? authResult,
  }) {
    return AuthModel(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      useLocalAuth: useLocalAuth ?? this.useLocalAuth,
      authResult: authResult ?? this.authResult,
    );
  }
}
