import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/scan_settings.dart';
import 'package:youtube_comment_replier/models/youtube_models.dart';
import 'package:youtube_comment_replier/services/secure_settings_store.dart';

class InMemorySecureStorage implements SecureKeyValueStorage {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  test('required fields are persisted securely under requirement names', () async {
    final memory = InMemorySecureStorage();
    final store = SecureSettingsStore(storage: memory);

    await store.writeKeywordReplyText('hello|Hi\nprice|See price');
    await store.writeDefaultReply('Thanks for watching!');
    await store.writeScanSettings(
      const ScanSettings(maxVideosToCheck: 0, maxCommentsPerVideo: 0),
    );
    await store.writeLastReplyTime(DateTime.utc(2026, 1, 2, 3, 4, 5));
    await store.writeRepliedCommentIds(<String>{'comment1', 'comment2'});
    await store.writeBotCommentIds(<String>{'botReply1'});
    await store.writeNextReplyTime(DateTime.utc(2026, 1, 2, 3, 7, 5));

    expect(memory.values[SecureSettingsStore.keyKeywords], 'hello|Hi\nprice|See price');
    expect(memory.values[SecureSettingsStore.keyDefaultReply], 'Thanks for watching!');
    expect(memory.values[SecureSettingsStore.keyMaxVideosToCheck], '0');
    expect(memory.values[SecureSettingsStore.keyMaxCommentsPerVideo], '0');
    expect(memory.values[SecureSettingsStore.keyScanInterval], '60');
    expect(memory.values[SecureSettingsStore.keyLastReplyTime], '2026-01-02T03:04:05.000Z');
    expect(memory.values[SecureSettingsStore.keyRepliedCommentIds], contains('comment1'));
    expect(memory.values[SecureSettingsStore.keyBotCommentIds], contains('botReply1'));

    expect(await store.readKeywordReplyText(), 'hello|Hi\nprice|See price');
    expect(await store.readDefaultReply(), 'Thanks for watching!');
    expect((await store.readScanSettings()).maxVideosToCheck, 0);
    expect((await store.readScanSettings()).maxCommentsPerVideo, 0);
    expect(await store.readLastReplyTime(), DateTime.utc(2026, 1, 2, 3, 4, 5));
    expect(await store.readRepliedCommentIds(), <String>{'comment1', 'comment2'});
    expect(await store.readBotCommentIds(), <String>{'botReply1'});
    expect(await store.readNextReplyTime(), DateTime.utc(2026, 1, 2, 3, 7, 5));
  });

  test('ReplyRules reads keyword list and default_reply', () async {
    final store = SecureSettingsStore(storage: InMemorySecureStorage());
    await store.writeKeywordReplyText('hello|Hi');
    await store.writeDefaultReply('Thanks for watching!');
    final rules = await store.readReplyRules();
    expect(rules.keywordReplies.single.keyword, 'hello');
    expect(rules.defaultReply, 'Thanks for watching!');
  });

  test('OAuth tokens are JSON in secure storage only, no plain shared prefs, no secrets printed', () async {
    final memory = InMemorySecureStorage();
    final store = SecureSettingsStore(storage: memory);
    await store.writeOAuthToken(
      const StoredOAuthToken(
        accessToken: 'access-value',
        refreshToken: 'refresh-value',
        tokenType: 'Bearer',
      ),
    );

    expect(memory.values[SecureSettingsStore.keyOAuthToken], contains('access-value'));
    expect(memory.values[SecureSettingsStore.keyOAuthToken], contains('refresh-value'));
    final restored = await store.readOAuthToken();
    expect(restored?.accessToken, 'access-value');
    expect(restored?.refreshToken, 'refresh-value');
    expect(restored.toString(), isNot(contains('access-value')));
    expect(restored.toString(), isNot(contains('refresh-value')));

    await store.clearOAuthToken();
    expect(await store.readOAuthToken(), isNull);
  });

  test('corrupt secure values fail closed', () async {
    final memory = InMemorySecureStorage()
      ..values[SecureSettingsStore.keyRepliedCommentIds] = '{bad'
      ..values[SecureSettingsStore.keyOAuthToken] = '{bad';
    final store = SecureSettingsStore(storage: memory);
    expect(await store.readRepliedCommentIds(), isEmpty);
    expect(await store.readOAuthToken(), isNull);
  });
}
