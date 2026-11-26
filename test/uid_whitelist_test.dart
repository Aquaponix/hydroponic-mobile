import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UID rules require verified Google sign-in for data and commands', () {
    final rules =
        (jsonDecode(File('firebase/database.rules.json').readAsStringSync())
                as Map)['rules']
            as Map;
    expect(rules.containsKey('allowed_emails'), isFalse);
    for (final expression in [
      rules['hidroponik']['.read'],
      rules['hidroponik']['command']['.write'],
    ]) {
      expect(
        expression,
        contains("root.child('allowed_users').child(auth.uid).val() === true"),
      );
      expect(expression, contains("auth.token.email_verified === true"));
      expect(expression, contains("sign_in_provider === 'google.com'"));
      expect(expression, isNot(contains('allowed_emails')));
    }
    expect(rules['allowed_users'][r'$uid']['.write'], isFalse);
    expect(
      rules['allowed_users'][r'$uid']['.read'],
      r'auth != null && auth.uid === $uid',
    );
  });
}
