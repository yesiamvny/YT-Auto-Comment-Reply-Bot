import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/reply_rules.dart';
import '../models/scan_settings.dart';
import '../models/youtube_models.dart';

abstract class SecureKeyValueStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureStorageAdapter implements SecureKeyValueStorage {
  FlutterSecureStorageAdapter({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SecureSettingsStore {
  SecureSettingsStore({SecureKeyValueStorage? storage})
      : _storage = storage ?? FlutterSecureStorageAdapter();

  final SecureKeyValueStorage _storage;

  static const keyOAuthToken = 'oauth_token';
  static const keyKeywords = 'keywords';
  static const keyDefaultReply = 'default_reply';
  static const keyMaxVideosToCheck = 'max_videos_to_check';
  static const keyMaxCommentsPerVideo = 'max_comments_per_video';
  static const keyScanInterval = 'scan_interval';
  static const keyLastReplyTime = 'last_reply_time';
  static const keyNextReplyTime = 'next_reply_time';
  static const keyRepliedCommentIds = 'replied_comment_ids';
  static const keyBotCommentIds = 'bot_comment_ids';

  Future<StoredOAuthToken?> readOAuthToken() async {
    final raw = await _storage.read(keyOAuthToken);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return StoredOAuthToken.fromJson(decoded);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> writeOAuthToken(StoredOAuthToken token) async {
    await _storage.write(keyOAuthToken, jsonEncode(token.toJson()));
  }

  Future<void> clearOAuthToken() => _storage.delete(keyOAuthToken);

  Future<String> readKeywordReplyText() async {
    return await _storage.read(keyKeywords) ?? '';
  }

  Future<void> writeKeywordReplyText(String value) async {
    await _storage.write(keyKeywords, value);
  }

  Future<ReplyRules> readReplyRules() async {
    final keywordReplyText = await readKeywordReplyText();
    final defaultReply = await readDefaultReply();
    return ReplyRules.fromKeywordReplyText(keywordReplyText, defaultReply);
  }

  Future<String> readDefaultReply() async {
    return await _storage.read(keyDefaultReply) ?? ReplyRules.defaultReplyText;
  }

  Future<void> writeDefaultReply(String value) async {
    await _storage.write(keyDefaultReply, value);
  }

  Future<ScanSettings> readScanSettings() async {
    final maxVideosRaw = await _storage.read(keyMaxVideosToCheck);
    final maxCommentsRaw = await _storage.read(keyMaxCommentsPerVideo);
    final intervalRaw = await _storage.read(keyScanInterval);

    final decoded = <String, dynamic>{
      'max_videos_to_check': int.tryParse(maxVideosRaw ?? '') ?? 0,
      'max_comments_per_video': int.tryParse(maxCommentsRaw ?? '') ?? 0,
      'scan_interval_seconds': int.tryParse(intervalRaw ?? '') ??
          ScanSettings.scanIntervalSeconds,
    };
    return ScanSettings.fromJson(decoded);
  }

  Future<void> writeScanSettings(ScanSettings settings) async {
    await _storage.write(keyMaxVideosToCheck, settings.maxVideosToCheck.toString());
    await _storage.write(keyMaxCommentsPerVideo, settings.maxCommentsPerVideo.toString());
    await _storage.write(keyScanInterval, ScanSettings.scanIntervalSeconds.toString());
  }

  Future<DateTime?> readLastReplyTime() async {
    return _readDateTime(keyLastReplyTime);
  }

  Future<void> writeLastReplyTime(DateTime? value) async {
    await _writeDateTime(keyLastReplyTime, value);
  }

  Future<DateTime?> readNextReplyTime() async {
    return _readDateTime(keyNextReplyTime);
  }

  Future<void> writeNextReplyTime(DateTime? value) async {
    await _writeDateTime(keyNextReplyTime, value);
  }

  Future<Set<String>> readRepliedCommentIds() => _readStringSet(keyRepliedCommentIds);

  Future<void> writeRepliedCommentIds(Set<String> ids) async {
    await _writeStringSet(keyRepliedCommentIds, ids);
  }

  Future<Set<String>> readBotCommentIds() => _readStringSet(keyBotCommentIds);

  Future<void> writeBotCommentIds(Set<String> ids) async {
    await _writeStringSet(keyBotCommentIds, ids);
  }

  Future<Set<String>> _readStringSet(String key) async {
    final raw = await _storage.read(key);
    if (raw == null || raw.isEmpty) {
      return <String>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <String>{};
      }
      return decoded.whereType<String>().toSet();
    } on FormatException {
      return <String>{};
    }
  }

  Future<void> _writeStringSet(String key, Set<String> ids) async {
    await _storage.write(key, jsonEncode(ids.toList()..sort()));
  }

  Future<DateTime?> _readDateTime(String key) async {
    final raw = await _storage.read(key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  Future<void> _writeDateTime(String key, DateTime? value) async {
    if (value == null) {
      await _storage.delete(key);
      return;
    }
    await _storage.write(key, value.toUtc().toIso8601String());
  }
}
