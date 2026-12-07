import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/scan_settings.dart';
import 'package:youtube_comment_replier/models/youtube_models.dart';
import 'package:youtube_comment_replier/services/scan_controller.dart';
import 'package:youtube_comment_replier/services/secure_settings_store.dart';

import 'scan_controller_test.dart' show FakeForegroundService, FakeIdentity, FakeYouTubeApi, comment;
import 'secure_settings_store_test.dart' show InMemorySecureStorage;

void main() {
  test('app restart restores securely persisted keywords, default, scan settings, replied IDs, timing; no auto-start; no duplicates', () async {
    final memory = InMemorySecureStorage();
    final store = SecureSettingsStore(storage: memory);

    await store.writeKeywordReplyText('hello|Hi there');
    await store.writeDefaultReply('Thanks for watching!');
    await store.writeScanSettings(const ScanSettings(maxVideosToCheck: 4, maxCommentsPerVideo: 25));
    await store.writeRepliedCommentIds(<String>{'comment1', 'comment2'});
    await store.writeBotCommentIds(<String>{'bot1'});
    final lastReply = DateTime.utc(2026, 1, 1, 12);
    final nextReply = lastReply.add(const Duration(minutes: 3));
    await store.writeLastReplyTime(lastReply);
    await store.writeNextReplyTime(nextReply);

    final api = FakeYouTubeApi();
    final foreground = FakeForegroundService();
    final identity = FakeIdentity()..restored = true;
    final controller = ScanController(
      identity: identity,
      api: api,
      store: store,
      foregroundService: foreground,
      requestNotificationPermission: () async => true,
    );

    await controller.initialize();

    expect(controller.keywordReplyText, 'hello|Hi there');
    expect(controller.defaultReply, 'Thanks for watching!');
    expect(controller.scanSettings.maxVideosToCheck, 4);
    expect(controller.scanSettings.maxCommentsPerVideo, 25);
    expect(controller.repliedCommentIds, containsAll(<String>['comment1', 'comment2']));
    expect(controller.lastReplyTime, lastReply);
    expect(controller.nextReplyTime, nextReply);
    expect(controller.isRunning, isFalse); // safe restart; user presses START
    expect(foreground.starts, 0);

    await controller.start(consentGiven: true);
    expect(api.insertedParentIds, isEmpty); // nothing in flight in this mock
    await controller.stop();
  });

  test('restart relies on persisted replied IDs and checks comments.list for existing own-channel replies to prevent duplicates', () async {
    final store = SecureSettingsStore(storage: InMemorySecureStorage());
    await store.writeRepliedCommentIds(<String>{'alreadyReplied'});
    await store.writeNextReplyTime(DateTime.now().toUtc().add(const Duration(minutes: 3)));

    final api = FakeYouTubeApi();
    api.comments = <YouTubeComment>[
      comment('alreadyReplied'),
      comment('alreadyOnYoutube'),
      comment('newComment'),
    ];
    api.ownReplies.add('alreadyOnYoutube');

    final controller = ScanController(
      identity: FakeIdentity()..restored = true,
      api: api,
      store: store,
      foregroundService: FakeForegroundService(),
      requestNotificationPermission: () async => true,
    );
    await controller.initialize();
    await controller.start(consentGiven: true);

    expect(controller.pendingReplies.map((reply) => reply.commentId), contains('newComment'));
    expect(controller.pendingReplies.map((reply) => reply.commentId), isNot(contains('alreadyReplied')));
    expect(controller.pendingReplies.map((reply) => reply.commentId), isNot(contains('alreadyOnYoutube')));
    await controller.stop();
  });
}
