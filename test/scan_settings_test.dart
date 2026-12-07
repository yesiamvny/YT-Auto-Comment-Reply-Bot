import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/scan_settings.dart';

void main() {
  test('scan interval and randomized reply delay constants match requirements', () {
    expect(ScanSettings.scanInterval, const Duration(seconds: 60));
    expect(ScanSettings.scanIntervalSeconds, 60);
    expect(ScanSettings.minReplyDelaySeconds, 180);
    expect(ScanSettings.maxReplyDelaySeconds, 240);
    expect(ScanSettings.minReplyDelay, const Duration(seconds: 180));
    expect(ScanSettings.maxReplyDelay, const Duration(seconds: 240));
  });

  test('max videos/comments default to 0 meaning all', () {
    const settings = ScanSettings();
    expect(settings.maxVideosToCheck, 0);
    expect(settings.maxCommentsPerVideo, 0);
    expect(settings.validate(), isNull);
  });

  test('positive limits are accepted; negatives are rejected', () {
    expect(const ScanSettings(maxVideosToCheck: 5, maxCommentsPerVideo: 100).validate(), isNull);
    expect(const ScanSettings(maxVideosToCheck: -1).validate(), contains('max_videos_to_check'));
    expect(const ScanSettings(maxCommentsPerVideo: -1).validate(), contains('max_comments_per_video'));
  });

  test('JSON uses snake_case persisted scan settings', () {
    const settings = ScanSettings(maxVideosToCheck: 3, maxCommentsPerVideo: 50);
    final json = settings.toJson();
    expect(json['max_videos_to_check'], 3);
    expect(json['max_comments_per_video'], 50);
    expect(json['scan_interval_seconds'], 60);

    final restored = ScanSettings.fromJson(json);
    expect(restored.maxVideosToCheck, 3);
    expect(restored.maxCommentsPerVideo, 50);
  });

  test('fromJson repairs negative or invalid values safely', () {
    final restored = ScanSettings.fromJson(<String, dynamic>{
      'max_videos_to_check': -1,
      'max_comments_per_video': 'nope',
    });
    expect(restored.maxVideosToCheck, 0);
    expect(restored.maxCommentsPerVideo, 0);
  });
}
