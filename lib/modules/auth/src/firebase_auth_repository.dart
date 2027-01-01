import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'allowed_owners.dart';
import 'auth_models.dart';

/// Firebase + Google Sign-In implementation of [AuthRepository].
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    this.serverClientId = kGoogleWebServerClientId,
  }) : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
       _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final String serverClientId;
  Future<void>? _initFuture;

  Future<void> _ensureGoogleSignInInitialized() {
    return _initFuture ??= _googleSignIn.initialize(
      serverClientId: serverClientId,
    );
  }

  AuthUser? _mapAllowedUser(User? user) {
    if (user == null) return null;
    if (!user.emailVerified || !isAllowedOwnerEmail(user.email)) {
      return null;
    }
    return AuthUser(
      uid: user.uid,
      email: user.email!.trim().toLowerCase(),
      displayName: user.displayName,
      photoUrl: user.photoURL,
    );
  }

  @override
  AuthUser? get currentUser => _mapAllowedUser(_firebaseAuth.currentUser);

  @override
  Stream<AuthUser?> get authStateChanges {
    return _firebaseAuth.authStateChanges().asyncMap((User? user) async {
      if (user == null) return null;
      final AuthUser? mapped = _mapAllowedUser(user);
      if (mapped == null) {
        await signOut();
        return null;
      }
      return mapped;
    });
  }

  @override
  Future<AuthResult> signIn() async {
    try {
      await _ensureGoogleSignInInitialized();
      final GoogleSignInAccount account = await _googleSignIn.authenticate();

      if (!isAllowedOwnerEmail(account.email)) {
        await _safeSignOutGoogle();
        return AuthUnauthorized(email: account.email);
      }

      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        await _safeSignOutGoogle();
        return const AuthFailure('Google did not return a valid ID token.');
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );
      final UserCredential userCredential =
          await _firebaseAuth.signInWithCredential(credential);

      final AuthUser? mapped = _mapAllowedUser(userCredential.user);
      if (mapped == null) {
        final String email = userCredential.user?.email ?? account.email;
        await signOut();
        return AuthUnauthorized(email: email);
      }

      return AuthSignedIn(mapped);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return const AuthCancelled();
      }
      return AuthFailure(error.description ?? 'Google sign-in failed.');
    } on FirebaseAuthException catch (error) {
      return AuthFailure(error.message ?? 'Sign-in failed (${error.code}).');
    } catch (_) {
      return const AuthFailure('Could not sign in. Please try again.');
    }
  }

  @override
  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    await _safeSignOutGoogle();
  }

  @override
  Future<String?> getIdToken() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  Future<void> _safeSignOutGoogle() async {
    try {
      await _ensureGoogleSignInInitialized();
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignore provider sign-out failures so local Firebase session always clears.
    }
  }
}
