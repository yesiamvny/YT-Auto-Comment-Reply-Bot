class SecretRedactor {
  static final RegExp _bearerToken = RegExp(
    r'Bearer\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );

  static final RegExp _sensitiveAssignment = RegExp(
    r'(access[_-]?token|refresh[_-]?token|id[_-]?token|auth[_-]?token|session[_-]?token|client[_-]?secret|api[_-]?key|private[_-]?key|password|passphrase)\s*[:=]\s*[^\s,;&"\x27]+',
    caseSensitive: false,
  );

  static final RegExp _sensitiveCamelCaseAssignment = RegExp(
    r'(accessToken|refreshToken|idToken|authToken|sessionToken|clientSecret|apiKey|privateKey)\s*[:=]\s*[^\s,;&"\x27]+',
  );

  static final RegExp _sensitiveJsonField = RegExp(
    r'"(access_token|refresh_token|id_token|auth_token|session_token|client_secret|api_key|private_key|password|passphrase|accessToken|refreshToken|idToken|authToken|sessionToken|clientSecret|apiKey|privateKey)"\s*:\s*"[^"]*"',
    caseSensitive: false,
  );

  static final RegExp _googleApiKey = RegExp(r'AIza[A-Za-z0-9_-]{10,}');

  static final RegExp _googleAccessToken = RegExp(r'ya29\.[A-Za-z0-9_-]+');
  static final RegExp _googleRefreshToken = RegExp(r'1//[A-Za-z0-9_-]+');
  static final RegExp _jwt = RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+');
  static final RegExp _privateKeyBlock = RegExp(
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----',
  );

  static String redact(String input) {
    var output = input;
    output = output.replaceAll(_privateKeyBlock, '[REDACTED_PRIVATE_KEY]');
    output = output.replaceAll(_bearerToken, 'Bearer [REDACTED]');
    output = output.replaceAllMapped(
      _sensitiveAssignment,
      (match) => '${match.group(1)}=[REDACTED]',
    );
    output = output.replaceAllMapped(
      _sensitiveCamelCaseAssignment,
      (match) => '${match.group(1)}=[REDACTED]',
    );
    output = output.replaceAllMapped(
      _sensitiveJsonField,
      (match) => '"${match.group(1)}":"[REDACTED]"',
    );
    output = output.replaceAll(_googleAccessToken, '[REDACTED_ACCESS_TOKEN]');
    output = output.replaceAll(_googleRefreshToken, '[REDACTED_REFRESH_TOKEN]');
    output = output.replaceAll(_googleApiKey, '[REDACTED_API_KEY]');
    output = output.replaceAll(_jwt, '[REDACTED_JWT]');
    return output;
  }
}

String safeErrorMessage(Object error) => SecretRedactor.redact(error.toString());
