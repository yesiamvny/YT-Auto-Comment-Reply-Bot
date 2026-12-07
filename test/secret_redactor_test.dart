import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/services/secret_redactor.dart';

void main() {
  test('redacts OAuth tokens, secrets, API keys, private keys, JWTs, and Bearer headers', () {
    final input = '''
Authorization: Bearer ya29.aAccessTokenValue
access_token=ya29.aAccessTokenValue
refresh_token=1//refresh-token-value
client_secret=super-secret-value
api_key=AIzaSyFakeKey
private_key=-----BEGIN PRIVATE KEY-----
secret
-----END PRIVATE KEY-----
eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.signature
''';

    final output = SecretRedactor.redact(input);
    expect(output, isNot(contains('ya29.aAccessTokenValue')));
    expect(output, isNot(contains('1//refresh-token-value')));
    expect(output, isNot(contains('super-secret-value')));
    expect(output, isNot(contains('AIzaSyFakeKey')));
    expect(output, isNot(contains('secret\n-----END PRIVATE KEY')));
    expect(output, contains('[REDACTED'));
  });

  test('safeErrorMessage redacts exception text', () {
    final message = safeErrorMessage(StateError('Bearer ya29.tokenValue access_token=value'));
    expect(message, isNot(contains('ya29.tokenValue')));
    expect(message, isNot(contains('access_token=value')));
  });
}
