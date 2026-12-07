class YouTubeChannel {
  const YouTubeChannel({
    required this.id,
    required this.title,
    required this.uploadsPlaylistId,
  });

  final String id;
  final String title;
  final String uploadsPlaylistId;
}

class YouTubeComment {
  const YouTubeComment({
    required this.id,
    required this.videoId,
    required this.authorChannelId,
    required this.authorDisplayName,
    required this.text,
    this.publishedAt,
    this.canReply = true,
  });

  final String id;
  final String videoId;
  final String authorChannelId;
  final String authorDisplayName;
  final String text;
  final DateTime? publishedAt;
  final bool canReply;
}

class PendingReply {
  const PendingReply({
    required this.commentId,
    required this.videoId,
    required this.replyText,
  });

  final String commentId;
  final String videoId;
  final String replyText;
}

class StoredOAuthToken {
  const StoredOAuthToken({
    this.accessToken,
    this.refreshToken,
    this.accessTokenExpirationDateTime,
    this.tokenType,
  });

  final String? accessToken;
  final String? refreshToken;
  final DateTime? accessTokenExpirationDateTime;
  final String? tokenType;

  bool get hasUsableAccessToken {
    final token = accessToken;
    if (token == null || token.isEmpty) {
      return false;
    }
    final expiry = accessTokenExpirationDateTime;
    if (expiry == null) {
      return true;
    }
    return expiry.isAfter(DateTime.now().toUtc().add(const Duration(seconds: 30)));
  }

  StoredOAuthToken copyWith({
    String? accessToken,
    String? refreshToken,
    DateTime? accessTokenExpirationDateTime,
    String? tokenType,
    bool clearAccessTokenExpiration = false,
  }) {
    return StoredOAuthToken(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      accessTokenExpirationDateTime: clearAccessTokenExpiration
          ? null
          : accessTokenExpirationDateTime ?? this.accessTokenExpirationDateTime,
      tokenType: tokenType ?? this.tokenType,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'access_token_expiration': accessTokenExpirationDateTime?.toUtc().toIso8601String(),
        'token_type': tokenType,
      };

  factory StoredOAuthToken.fromJson(Map<String, dynamic> json) {
    return StoredOAuthToken(
      accessToken: json['access_token'] as String?,
      refreshToken: json['refresh_token'] as String?,
      accessTokenExpirationDateTime: _parseDateTime(json['access_token_expiration']),
      tokenType: json['token_type'] as String?,
    );
  }

  // Deliberately no token values in toString output.
}

DateTime? _parseDateTime(Object? value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.tryParse(value)?.toUtc();
}
