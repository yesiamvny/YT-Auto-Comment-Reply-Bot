import 'package:flutter/material.dart';

import 'app.dart';
import 'services/foreground_service.dart';
import 'services/native_permissions.dart';
import 'services/secure_settings_store.dart';
import 'services/youtube_data_api.dart';
import 'services/youtube_identity_service.dart';
import 'services/scan_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final secureStore = SecureSettingsStore();
  final identity = AppAuthGoogleYouTubeIdentityService(secureStore: secureStore);
  final youtubeApi = YouTubeDataApiClient(
    accessTokenProvider: identity.getAccessToken,
    refreshAccessTokenProvider: identity.refreshAccessToken,
  );
  final controller = ScanController(
    identity: identity,
    api: youtubeApi,
    store: secureStore,
    foregroundService: AndroidForegroundServiceController(),
    requestNotificationPermission: requestPostNotificationsPermission,
  );

  await controller.initialize();
  runApp(YouTubeCommentReplierApp(controller: controller));
}
