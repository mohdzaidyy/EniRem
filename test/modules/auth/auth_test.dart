import 'dart:io';

import 'package:enirem/modules/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Allowed owners', () {
    test('contains exactly the two EniRem owner emails', () {
      expect(kAllowedOwnerEmails, hasLength(2));
      expect(kAllowedOwnerEmails, contains('enirem.reema@gmail.com'));
      expect(kAllowedOwnerEmails, contains('enirem.uzair@gmail.com'));
    });

    test('allows both owners regardless of case or surrounding spaces', () {
      expect(isAllowedOwnerEmail('enirem.reema@gmail.com'), isTrue);
      expect(isAllowedOwnerEmail('  ENiREM.Reema@GMAIL.COM  '), isTrue);
      expect(isAllowedOwnerEmail('enirem.uzair@gmail.com'), isTrue);
      expect(isAllowedOwnerEmail('EniRem.Uzair@gmail.com'), isTrue);
    });

    test('rejects third accounts, null, and blank values', () {
      expect(isAllowedOwnerEmail('third.account@gmail.com'), isFalse);
      expect(isAllowedOwnerEmail('enirem.reema@gmail.com.evil.com'), isFalse);
      expect(isAllowedOwnerEmail(''), isFalse);
      expect(isAllowedOwnerEmail('   '), isFalse);
      expect(isAllowedOwnerEmail(null), isFalse);
    });
  });

  group('Auth models', () {
    test('AuthUser supports value equality', () {
      const AuthUser a = AuthUser(
        uid: 'u1',
        email: 'enirem.reema@gmail.com',
        displayName: 'Reema',
      );
      const AuthUser b = AuthUser(
        uid: 'u1',
        email: 'enirem.reema@gmail.com',
        displayName: 'Reema',
      );
      const AuthUser c = AuthUser(
        uid: 'u2',
        email: 'enirem.uzair@gmail.com',
        displayName: 'Uzair',
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('AuthResult sealed subtypes are exhaustive', () {
      String describe(AuthResult result) => switch (result) {
            AuthSignedIn(:final AuthUser user) => 'in:${user.email}',
            AuthCancelled() => 'cancelled',
            AuthUnauthorized(:final String email) => 'denied:$email',
            AuthFailure(:final String message) => 'error:$message',
          };

      expect(
        describe(
          const AuthSignedIn(
            AuthUser(uid: '1', email: 'enirem.reema@gmail.com'),
          ),
        ),
        'in:enirem.reema@gmail.com',
      );
      expect(describe(const AuthCancelled()), 'cancelled');
      expect(
        describe(const AuthUnauthorized(email: 'other@gmail.com')),
        'denied:other@gmail.com',
      );
      expect(describe(const AuthFailure('offline')), 'error:offline');
    });
  });

  group('Firestore security rules', () {
    test('locks all reads and writes to the two verified owner accounts', () {
      final String rules = File('firestore.rules').readAsStringSync();

      expect(rules, contains('request.auth != null'));
      expect(rules, contains('request.auth.token.email_verified == true'));
      expect(rules, contains('request.auth.token.email.lower() in ['));
      for (final String email in kAllowedOwnerEmails) {
        expect(rules, contains("'$email'"));
      }
      expect(rules, isNot(contains('if true')));
      expect(rules, contains('allow read, write: if isAllowedOwner();'));
    });
  });
}
