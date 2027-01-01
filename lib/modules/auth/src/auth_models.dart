/// Authenticated EniRem owner profile.
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthUser &&
        other.uid == uid &&
        other.email == email &&
        other.displayName == displayName &&
        other.photoUrl == photoUrl;
  }

  @override
  int get hashCode => Object.hash(uid, email, displayName, photoUrl);
}

/// Outcome of an interactive Google sign-in attempt.
sealed class AuthResult {
  const AuthResult();
}

/// Sign-in succeeded for one of the two allowed owner accounts.
final class AuthSignedIn extends AuthResult {
  const AuthSignedIn(this.user);
  final AuthUser user;
}

/// The user dismissed the Google account picker without signing in.
final class AuthCancelled extends AuthResult {
  const AuthCancelled();
}

/// A valid Google account was chosen, but it is not one of the two owners.
final class AuthUnauthorized extends AuthResult {
  const AuthUnauthorized({required this.email});
  final String email;
}

/// Sign-in failed because of a network, configuration, or provider error.
final class AuthFailure extends AuthResult {
  const AuthFailure(this.message);
  final String message;
}

/// Public interface consumed by the UI layer (UI never touches Firebase directly).
abstract interface class AuthRepository {
  AuthUser? get currentUser;
  Stream<AuthUser?> get authStateChanges;
  Future<AuthResult> signIn();
  Future<void> signOut();
  Future<String?> getIdToken();
}
