class AppConfig {
  static const appName = 'YouTube Comment Replier';
  static const appPackageName = 'com.example.youtubecommentreplier';
  static const projectName = 'youtube_comment_replier';

  /// Android OAuth 2.0 client ID, injected at build time.
  ///
  /// This is not an API key and not a client secret. The matching Google Cloud
  /// Android client must use [appPackageName] and the APK signing SHA-1.
  static const googleAndroidClientId = String.fromEnvironment(
    'GOOGLE_ANDROID_CLIENT_ID',
    defaultValue: '',
  );

  static const youtubeScope = 'https://www.googleapis.com/auth/youtube.force-ssl';
  static const discoveryUrl = 'https://accounts.google.com/.well-known/openid-configuration';

  static const _googleClientSuffix = '.apps.googleusercontent.com';

  static bool get hasGoogleAndroidClientId => googleAndroidClientId.trim().isNotEmpty;

  static String get oauthClientPrefix {
    final clientId = googleAndroidClientId.trim();
    if (clientId.endsWith(_googleClientSuffix)) {
      return clientId.substring(0, clientId.length - _googleClientSuffix.length);
    }
    return clientId;
  }

  static String get redirectUrl {
    final prefix = oauthClientPrefix.isEmpty ? 'UNCONFIGURED' : oauthClientPrefix;
    return 'com.googleusercontent.apps.$prefix:/oauth2redirect';
  }
}
