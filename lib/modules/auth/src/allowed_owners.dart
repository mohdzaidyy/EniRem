/// Verified owner Google accounts allowed to access EniRem data.
/// Must match the allowlist deployed in `firestore.rules`.
const Set<String> kAllowedOwnerEmails = <String>{
  'enirem.reema@gmail.com',
  'enirem.uzair@gmail.com',
};

/// Web OAuth client ID (type 3) from `google-services.json` used by
/// `google_sign_in` v7 on Android to obtain an ID token for Firebase Auth.
const String kGoogleWebServerClientId =
    '74955243368-npt1ua59nn0n8eggg1fqs6kskl0e49o4.apps.googleusercontent.com';

/// Returns true only when [email] matches one of the two allowed owner accounts.
bool isAllowedOwnerEmail(String? email) {
  if (email == null) return false;
  final String normalized = email.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return kAllowedOwnerEmails.contains(normalized);
}
