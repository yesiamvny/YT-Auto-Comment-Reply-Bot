class ScanSettings {
  const ScanSettings({
    this.maxVideosToCheck = 0,
    this.maxCommentsPerVideo = 0,
  });

  /// `0` means check all uploads.
  final int maxVideosToCheck;

  /// `0` means check all comments on each selected video.
  final int maxCommentsPerVideo;

  static const scanIntervalSeconds = 60;
  static const scanInterval = Duration(seconds: scanIntervalSeconds);

  static const minReplyDelaySeconds = 180;
  static const maxReplyDelaySeconds = 240;
  static const minReplyDelay = Duration(seconds: minReplyDelaySeconds);
  static const maxReplyDelay = Duration(seconds: maxReplyDelaySeconds);

  ScanSettings copyWith({
    int? maxVideosToCheck,
    int? maxCommentsPerVideo,
  }) {
    return ScanSettings(
      maxVideosToCheck: maxVideosToCheck ?? this.maxVideosToCheck,
      maxCommentsPerVideo: maxCommentsPerVideo ?? this.maxCommentsPerVideo,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'max_videos_to_check': maxVideosToCheck,
        'max_comments_per_video': maxCommentsPerVideo,
        'scan_interval_seconds': scanIntervalSeconds,
        'min_reply_delay_seconds': minReplyDelaySeconds,
        'max_reply_delay_seconds': maxReplyDelaySeconds,
      };

  factory ScanSettings.fromJson(Map<String, dynamic> json) {
    return ScanSettings(
      maxVideosToCheck: _nonNegativeInt(
        json['max_videos_to_check'],
        fallback: 0,
      ),
      maxCommentsPerVideo: _nonNegativeInt(
        json['max_comments_per_video'],
        fallback: 0,
      ),
    );
  }

  String? validate() {
    if (maxVideosToCheck < 0) {
      return 'max_videos_to_check must be 0 (all) or a positive number.';
    }
    if (maxCommentsPerVideo < 0) {
      return 'max_comments_per_video must be 0 (all) or a positive number.';
    }
    return null;
  }
}

int _nonNegativeInt(Object? value, {required int fallback}) {
  if (value is int && value >= 0) {
    return value;
  }
  if (value is String) {
    final parsed = int.tryParse(value);
    if (parsed != null && parsed >= 0) {
      return parsed;
    }
  }
  return fallback;
}
