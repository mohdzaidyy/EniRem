/// Public API for the auth module.
library;

export 'src/allowed_owners.dart'
    show kAllowedOwnerEmails, isAllowedOwnerEmail;
export 'src/auth_models.dart'
    show
        AuthCancelled,
        AuthFailure,
        AuthRepository,
        AuthResult,
        AuthSignedIn,
        AuthUnauthorized,
        AuthUser;
export 'src/firebase_auth_repository.dart' show FirebaseAuthRepository;
export 'src/firebase_bootstrap.dart' show initializeEniRemFirebase;
