import 'package:flutter_appauth/flutter_appauth.dart';

import '../app_config.dart';
import '../models/youtube_models.dart';
import 'secure_settings_store.dart';

abstract class YouTubeIdentityService {
  Future<bool> restoreSession();
  Future<bool> signIn();
  Future<void> signOut();
  Future<String?> getAccessToken();
  Future<String?> refreshAccessToken();
}

class AppAuthGoogleYouTubeIdentityService implements YouTubeIdentityService {
  AppAuthGoogleYouTubeIdentityService({
    required SecureSettingsStore secureStore,
    FlutterAppAuth? appAuth,
    String? clientId,
  })  : _secureStore = secureStore,
        _appAuth = appAuth ?? FlutterAppAuth(),
        _clientId = (clientId ?? AppConfig.googleAndroidClientId).trim();

  final SecureSettingsStore _secureStore;
  final FlutterAppAuth _appAuth;
  final String _clientId;

  StoredOAuthToken? _memoryToken;

  static const _googleClientSuffix = '.apps.googleusercontent.com';

  @override
  Future<bool> restoreSession() async {
    try {
      _memoryToken = await _secureStore.readOAuthToken();
      return _memoryToken != null;
    } on Exception {
      _memoryToken = null;
      return false;
    }
  }

  @override
  Future<bool> signIn() async {
    _ensureClientId();

    try {
      final response = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          _clientId,
          _redirectUrl,
          discoveryUrl: AppConfig.discoveryUrl,
          scopes: const <String>[AppConfig.youtubeScope],
          additionalParameters: const <String, String>{'access_type': 'offline'},
          promptValues: const <String>['consent'],
        ),
      );
      await _saveTokenResponse(response);
      return response.accessToken != null && response.accessToken!.isNotEmpty;
    } on FlutterAppAuthUserCancelledException {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    _memoryToken = null;
    await _secureStore.clearOAuthToken();
  }

  @override
  Future<String?> getAccessToken() async {
    final token = _memoryToken ?? await _secureStore.readOAuthToken();
    _memoryToken = token;
    if (token == null) {
      return null;
    }

    final accessToken = token.accessToken;
    if (accessToken != null && accessToken.isNotEmpty) {
      final expiry = token.accessTokenExpirationDateTime;
      if (expiry == null ||
          expiry.isAfter(DateTime.now().toUtc().add(const Duration(seconds: 30)))) {
        return accessToken;
      }
    }

    return refreshAccessToken();
  }

  @override
  Future<String?> refreshAccessToken() async {
    final current = _memoryToken ?? await _secureStore.readOAuthToken();
    _memoryToken = current;

    final refreshToken = current?.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      final accessToken = current?.accessToken;
      final expiry = current?.accessTokenExpirationDateTime;
      if (accessToken != null &&
          accessToken.isNotEmpty &&
          (expiry == null || expiry.isAfter(DateTime.now().toUtc()))) {
        return accessToken;
      }
      return null;
    }

    _ensureClientId();
    final response = await _appAuth.token(
      TokenRequest(
        _clientId,
        _redirectUrl,
        discoveryUrl: AppConfig.discoveryUrl,
        refreshToken: refreshToken,
        scopes: const <String>[AppConfig.youtubeScope],
      ),
    );
    await _saveTokenResponse(response, previousRefreshToken: refreshToken);
    return response.accessToken;
  }

  Future<void> _saveTokenResponse(
    TokenResponse response, {
    String? previousRefreshToken,
  }) async {
    final current = _memoryToken ?? await _secureStore.readOAuthToken();
    final returnedRefreshToken = response.refreshToken;
    final hasReturnedRefreshToken =
        returnedRefreshToken != null && returnedRefreshToken.isNotEmpty;
    final token = StoredOAuthToken(
      accessToken: response.accessToken,
      refreshToken: hasReturnedRefreshToken
          ? returnedRefreshToken
          : previousRefreshToken ?? current?.refreshToken,
      accessTokenExpirationDateTime: response.accessTokenExpirationDateTime,
      tokenType: response.tokenType,
    );
    _memoryToken = token;
    await _secureStore.writeOAuthToken(token);
  }

  void _ensureClientId() {
    if (_clientId.trim().isEmpty) {
      throw Exception(
        'Google Android OAuth client ID is not configured for this build.',
      );
    }
  }

  String get _redirectUrl {
    var prefix = _clientId.trim();
    if (prefix.endsWith(_googleClientSuffix)) {
      prefix = prefix.substring(0, prefix.length - _googleClientSuffix.length);
    }
    if (prefix.isEmpty) {
      prefix = 'UNCONFIGURED';
    }
    return 'com.googleusercontent.apps.$prefix:/oauth2redirect';
  }
}
