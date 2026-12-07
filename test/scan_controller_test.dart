import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/scan_settings.dart';
import 'package:youtube_comment_replier/models/youtube_models.dart';
import 'package:youtube_comment_replier/services/foreground_service.dart';
import 'package:youtube_comment_replier/services/scan_controller.dart';
import 'package:youtube_comment_replier/services/secure_settings_store.dart';
import 'package:youtube_comment_replier/services/youtube_data_api.dart';
import 'package:youtube_comment_replier/services/youtube_identity_service.dart';

import 'secure_settings_store_test.dart' show InMemorySecureStorage;

class FakeIdentity implements YouTubeIdentityService {
  bool restored = false;
  bool signedIn = false;
  bool signedOut = false;

  @override
  Future<bool> restoreSession() async => restored;

  @override
  Future<bool> signIn() async {
    signedIn = true;
    return true;
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
  }

  @override
  Future<String?> getAccessToken() async => 'fake-access-token';

  @override
  Future<String?> refreshAccessToken() async => 'fake-refresh-access-token';
}

class FakeForegroundService implements ForegroundServiceController {
  int starts = 0;
  int stops = 0;
  int batteryRequests = 0;

  @override
  Future<void> start() async {
    starts++;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => false;

  @override
  Future<void> requestBatteryOptimizationExemption() async {
    batteryRequests++;
  }
}

class FakeYouTubeApi implements YouTubeApi {
  List<YouTubeComment> comments = <YouTubeComment>[];
  List<String> videoIds = <String>['v1'];
  Set<String> ownReplies = <String>{};
  List<String> insertedParentIds = <String>[];
  List<String> insertedTexts = <String>[];

  int? lastMaxVideosToCheck;
  int? lastMaxCommentsPerVideo;

  @override
  Future<YouTubeChannel> getMyChannel() async => const YouTubeChannel(
        id: 'UC_MY_CHANNEL',
        title: 'My Channel',
        uploadsPlaylistId: 'UPLOADS',
      );

  @override
  Future<List<String>> listUploadVideoIds({
    required String uploadsPlaylistId,
    int maxVideosToCheck = 0,
  }) async {
    lastMaxVideosToCheck = maxVideosToCheck;
    return videoIds;
  }

  @override
  Future<List<YouTubeComment>> listTopLevelComments({
    required String videoId,
    int maxCommentsPerVideo = 0,
  }) async {
    lastMaxCommentsPerVideo = maxCommentsPerVideo;
    return comments;
  }

  @override
  Future<bool> hasOwnChannelReply({
    required String commentId,
    required String myChannelId,
  }) async {
    return ownReplies.contains(commentId);
  }

  @override
  Future<String?> insertReply({
    required String parentId,
    required String textOriginal,
  }) async {
    insertedParentIds.add(parentId);
    insertedTexts.add(textOriginal);
    return 'bot-${insertedParentIds.length}';
  }
}

YouTubeComment comment(
  String id, {
  String authorChannelId = 'UC_OTHER',
  String text = 'Hello',
  bool canReply = true,
}) {
  return YouTubeComment(
    id: id,
    videoId: 'v1',
    authorChannelId: authorChannelId,
    authorDisplayName: 'Viewer',
    text: text,
    canReply: canReply,
  );
}

Future<ScanController> makeController({
  required FakeYouTubeApi api,
  required SecureSettingsStore store,
  FakeForegroundService? foreground,
  FakeIdentity? identity,
}) async {
  final controller = ScanController(
    identity: identity ?? (FakeIdentity()..restored = true),
    api: api,
    store: store,
    foregroundService: foreground ?? FakeForegroundService(),
    requestNotificationPermission: () async => true,
  );
  await controller.initialize();
  return controller;
}

void main() {
  test('scan discovers eligible comments, skips duplicates, own-channel, bot, replied, already replied, disabled; matching + default', () async {
    final api = FakeYouTubeApi();
    final store = SecureSettingsStore(storage: InMemorySecureStorage());
    await store.writeRepliedCommentIds(<String>{'already-persisted'});
    await store.writeNextReplyTime(DateTime.now().toUtc().add(const Duration(minutes: 5)));
    await store.writeBotCommentIds(<String>{'bot-comment-id'});
    await store.writeKeywordReplyText('price|Matching PRICE reply');
    await store.writeDefaultReply('Thanks for watching!');

    final controller = await makeController(api: api, store: store);
    api.comments = <YouTubeComment>[
      comment('c1', text: 'What is the PRICE?'),
      comment('c1', text: 'What is the PRICE?'), // duplicate in scan
      comment('c2', text: 'No keyword'), // default reply
      comment('c3', authorChannelId: 'UC_MY_CHANNEL', text: 'price'), // my channel
      comment('bot-comment-id', text: 'bot comment'), // known inserted bot comment
      comment('c5', canReply: false, text: 'price'), // cannot reply
      comment('already-persisted', text: 'price'), // persisted replied ID
    ];
    api.ownReplies.add('c2-own'); // unrelated
    // c2 gets default; add a separate already replied on YouTube check.
    api.comments.add(comment('c6', text: 'price'));
    api.ownReplies.add('c6');

    // Mark bot ID check separately: comment authored by my channel was skipped first.
    // A top-level bot ID would be checked if it ever appeared; scan still deduplicates.
    // Start uses existing channel from auto-detection.
    await controller.start(consentGiven: true);

    final pending = controller.pendingReplies;
    expect(pending.map((reply) => reply.commentId).toSet(), <String>{'c1', 'c2'});
    expect(pending.singleWhere((reply) => reply.commentId == 'c1').replyText, 'Matching PRICE reply');
    expect(pending.singleWhere((reply) => reply.commentId == 'c2').replyText, 'Thanks for watching!');
    expect(pending.where((reply) => reply.commentId == 'c1'), hasLength(1));
    expect(controller.repliedCommentIds, contains('c6'));
    expect(controller.repliedCommentIds, contains('already-persisted'));

    await controller.stop();
  });

  test('scan settings max_videos_to_check=0/max_comments_per_video=0 mean all; positive values passed through', () async {
    final api = FakeYouTubeApi();
    final store = SecureSettingsStore(storage: InMemorySecureStorage());
    await store.writeScanSettings(const ScanSettings(maxVideosToCheck: 0, maxCommentsPerVideo: 0));
    final controller = await makeController(api: api, store: store);

    await controller.start(consentGiven: true);
    expect(api.lastMaxVideosToCheck, 0);
    expect(api.lastMaxCommentsPerVideo, 0);
    await controller.stop();

    await controller.updateScanSettings(const ScanSettings(maxVideosToCheck: 3, maxCommentsPerVideo: 4));
    await controller.stop();
    await controller.start(consentGiven: true);
    expect(api.lastMaxVideosToCheck, 3);
    expect(api.lastMaxCommentsPerVideo, 4);
    await controller.stop();
  });
}
