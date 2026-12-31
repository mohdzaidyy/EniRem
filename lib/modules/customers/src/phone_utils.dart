/// Normalizes Indian/free-form phone numbers for duplicate detection and search.
///
/// Strips spaces, dashes, brackets, and leading `+91` / `91` / `0` trunk prefixes
/// when matching standard 10-digit Indian mobile numbers.
String normalizePhone(String raw) {
  final String digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    return digits.substring(2);
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    return digits.substring(1);
  }
  return digits;
}

/// Returns true when two raw phone strings represent the same phone number.
bool phonesMatch(String a, String b) {
  final String normA = normalizePhone(a);
  final String normB = normalizePhone(b);
  return normA.isNotEmpty && normA == normB;
}
