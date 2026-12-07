import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../models/youtube_models.dart';
import 'secret_redactor.dart';

class YouTubeApiException implements Exception {
  const YouTubeApiException(
    this.message, {
    this.statusCode,
    this.reason,
  });

  final String message;
  final int? statusCode;
  final String? reason;

  @override
  String toString() {
    final code = statusCode == null ? '' : ' (HTTP $statusCode)';
    final why = reason == null || reason!.isEmpty ? '' : ' [$reason]';
    return SecretRedactor.redact('YouTubeApiException$code$why: $message');
  }
}

class OfflineException implements Exception {
  const OfflineException(this.message);

  final String message;

  @override
  String toString() => 'OfflineException: $message';
}

class AuthExpiredException implements Exception {
  const AuthExpiredException(this.message);

  final String message;

  @override
  String toString() => 'AuthExpiredException: $message';
}

class InsufficientPermissionsException implements Exception {
  const InsufficientPermissionsException(this.message);

  final String message;

  @override
  String toString() => 'InsufficientPermissionsException: $message';
}

class QuotaExceededException implements Exception {
  const QuotaExceededException(this.message);

  final String message;

  @override
  String toString() => 'QuotaExceededException: $message';
}

class CommentsDisabledException implements Exception {
  const CommentsDisabledException(this.message);

  final String message;

  @override
  String toString() => 'CommentsDisabledException: $message';
}

class CommentRejectedException implements Exception {
  const CommentRejectedException(this.message);

  final String message;

  @override
  String toString() => 'CommentRejectedException: $message';
}

class InvalidCommentException implements Exception {
  const InvalidCommentException(this.message);

  final String message;

  @override
  String toString() => 'InvalidCommentException: $message';
}

abstract class YouTubeApi {
  Future<YouTubeChannel> getMyChannel();

  Future<List<String>> listUploadVideoIds({
    required String uploadsPlaylistId,
    int maxVideosToCheck = 0,
  });

  Future<List<YouTubeComment>> listTopLevelComments({
    required String videoId,
    int maxCommentsPerVideo = 0,
  });

  Future<bool> hasOwnChannelReply({
    required String commentId,
    required String myChannelId,
  });

  Future<String?> insertReply({
    required String parentId,
    required String textOriginal,
  });
}

final Uri _baseUri = Uri.parse('https://www.googleapis.com/youtube/v3/');

class YouTubeDataApiClient implements YouTubeApi {
  YouTubeDataApiClient({
    required Future<String?> Function() accessTokenProvider,
    Future<String?> Function()? refreshAccessTokenProvider,
    http.Client? httpClient,
    Duration requestTimeout = const Duration(seconds: 30),
  })  : _accessTokenProvider = accessTokenProvider,
        _refreshAccessTokenProvider = refreshAccessTokenProvider,
        _client = httpClient ?? http.Client(),
        _requestTimeout = requestTimeout;

  final Future<String?> Function() _accessTokenProvider;
  final Future<String?> Function()? _refreshAccessTokenProvider;
  final http.Client _client;
  final Duration _requestTimeout;

  void dispose() => _client.close();

  @override
  Future<YouTubeChannel> getMyChannel() async {
    final uri = _endpoint('channels', <String, String>{
      'part': 'contentDetails,snippet',
      'mine': 'true',
    });
    final body = _jsonMap(await _get(uri));
    final items = body['items'];
    if (items is! List || items.isEmpty) {
      throw const YouTubeApiException(
        'No YouTube channel was found for this Google account.',
        reason: 'channelNotFound',
      );
    }

    final first = items.first;
    if (first is! Map<String, dynamic>) {
      throw const YouTubeApiException('YouTube returned an invalid channel.');
    }

    final id = first['id']?.toString() ?? '';
    final snippet = _stringKeyedMap(first['snippet']);
    final contentDetails = _stringKeyedMap(first['contentDetails']);
    final relatedPlaylists = _stringKeyedMap(contentDetails['relatedPlaylists']);
    final title = snippet['title']?.toString() ?? '';
    final uploadsPlaylistId = relatedPlaylists['uploads']?.toString() ?? '';

    if (id.isEmpty || uploadsPlaylistId.isEmpty) {
      throw const YouTubeApiException(
        'YouTube did not return a channel ID and uploads playlist.',
        reason: 'missingContentDetails',
      );
    }

    return YouTubeChannel(
      id: id,
      title: title,
      uploadsPlaylistId: uploadsPlaylistId,
    );
  }

  @override
  Future<List<String>> listUploadVideoIds({
    required String uploadsPlaylistId,
    int maxVideosToCheck = 0,
  }) async {
    if (maxVideosToCheck < 0) {
      throw ArgumentError.value(maxVideosToCheck, 'maxVideosToCheck', 'Must be 0 or positive.');
    }

    final videoIds = <String>[];
    final seenVideoIds = <String>{};
    String? pageToken;

    while (true) {
      final remaining = maxVideosToCheck == 0 ? null : maxVideosToCheck - videoIds.length;
      if (remaining != null && remaining <= 0) {
        break;
      }

      final pageSize = remaining == null ? 50 : math.min(remaining, 50);
      final query = <String, String>{
        'part': 'snippet,contentDetails',
        'playlistId': uploadsPlaylistId,
        'maxResults': pageSize.toString(),
      };
      if (pageToken != null && pageToken.isNotEmpty) {
        query['pageToken'] = pageToken;
      }

      final body = _jsonMap(await _get(_endpoint('playlistItems', query)));
      final items = body['items'];
      if (items is List) {
        for (final item in items) {
          if (item is! Map<String, dynamic>) {
            continue;
          }
          final snippet = _stringKeyedMap(item['snippet']);
          final contentDetails = _stringKeyedMap(item['contentDetails']);
          final resourceId = _stringKeyedMap(snippet['resourceId']);

          final videoId = contentDetails['videoId']?.toString() ??
              resourceId['videoId']?.toString() ??
              snippet['videoId']?.toString() ??
              '';
          if (videoId.isEmpty || !seenVideoIds.add(videoId)) {
            continue;
          }
          videoIds.add(videoId);
          if (maxVideosToCheck != 0 && videoIds.length >= maxVideosToCheck) {
            break;
          }
        }
      }

      if (maxVideosToCheck != 0 && videoIds.length >= maxVideosToCheck) {
        break;
      }

      final nextPageToken = body['nextPageToken']?.toString();
      if (nextPageToken == null || nextPageToken.isEmpty) {
        break;
      }
      pageToken = nextPageToken;
    }

    return videoIds;
  }

  @override
  Future<List<YouTubeComment>> listTopLevelComments({
    required String videoId,
    int maxCommentsPerVideo = 0,
  }) async {
    if (maxCommentsPerVideo < 0) {
      throw ArgumentError.value(maxCommentsPerVideo, 'maxCommentsPerVideo', 'Must be 0 or positive.');
    }

    final comments = <YouTubeComment>[];
    final seenCommentIds = <String>{};
    String? pageToken;

    while (true) {
      final remaining = maxCommentsPerVideo == 0 ? null : maxCommentsPerVideo - comments.length;
      if (remaining != null && remaining <= 0) {
        break;
      }

      final pageSize = remaining == null ? 100 : math.min(remaining, 100);
      final query = <String, String>{
        'part': 'snippet',
        'videoId': videoId,
        'maxResults': pageSize.toString(),
        'order': 'time',
      };
      if (pageToken != null && pageToken.isNotEmpty) {
        query['pageToken'] = pageToken;
      }

      final body = _jsonMap(await _get(_endpoint('commentThreads', query)));
      final items = body['items'];
      if (items is List) {
        for (final item in items) {
          if (item is! Map<String, dynamic>) {
            continue;
          }
          final threadSnippet = _stringKeyedMap(item['snippet']);
          final topLevelComment = _stringKeyedMap(threadSnippet['topLevelComment']);
          if (topLevelComment.isEmpty) {
            continue;
          }

          final commentId = topLevelComment['id']?.toString() ?? '';
          if (commentId.isEmpty || !seenCommentIds.add(commentId)) {
            continue;
          }

          final commentSnippet = _stringKeyedMap(topLevelComment['snippet']);
          final authorChannelIdMap = _stringKeyedMap(commentSnippet['authorChannelId']);
          final authorChannelId = authorChannelIdMap['value']?.toString() ?? '';
          final text = commentSnippet['textOriginal']?.toString() ??
              commentSnippet['textDisplay']?.toString() ??
              '';
          final canReplyValue = threadSnippet['canReply'] ?? commentSnippet['canReply'];
          final canReply = canReplyValue == true;
          final commentVideoId = commentSnippet['videoId']?.toString() ??
              threadSnippet['videoId']?.toString() ??
              videoId;

          comments.add(
            YouTubeComment(
              id: commentId,
              videoId: commentVideoId,
              authorChannelId: authorChannelId,
              authorDisplayName: commentSnippet['authorDisplayName']?.toString() ?? '',
              text: text,
              publishedAt: _tryParseDate(commentSnippet['publishedAt']),
              canReply: canReply,
            ),
          );

          if (maxCommentsPerVideo != 0 && comments.length >= maxCommentsPerVideo) {
            break;
          }
        }
      }

      if (maxCommentsPerVideo != 0 && comments.length >= maxCommentsPerVideo) {
        break;
      }

      final nextPageToken = body['nextPageToken']?.toString();
      if (nextPageToken == null || nextPageToken.isEmpty) {
        break;
      }
      pageToken = nextPageToken;
    }

    return comments;
  }

  @override
  Future<bool> hasOwnChannelReply({
    required String commentId,
    required String myChannelId,
  }) async {
    String? pageToken;

    while (true) {
      final query = <String, String>{
        'part': 'snippet',
        'parentId': commentId,
        'maxResults': '100',
      };
      if (pageToken != null && pageToken.isNotEmpty) {
        query['pageToken'] = pageToken;
      }

      final body = _jsonMap(await _get(_endpoint('comments', query)));
      final items = body['items'];
      if (items is List) {
        for (final item in items) {
          if (item is! Map<String, dynamic>) {
            continue;
          }
          final snippet = _stringKeyedMap(item['snippet']);
          final authorChannelId = _stringKeyedMap(snippet['authorChannelId']);
          if (authorChannelId['value']?.toString() == myChannelId) {
            return true;
          }
        }
      }

      final nextPageToken = body['nextPageToken']?.toString();
      if (nextPageToken == null || nextPageToken.isEmpty) {
        break;
      }
      pageToken = nextPageToken;
    }

    return false;
  }

  @override
  Future<String?> insertReply({
    required String parentId,
    required String textOriginal,
  }) async {
    final trimmed = textOriginal.trim();
    if (parentId.trim().isEmpty || trimmed.isEmpty) {
      throw const InvalidCommentException('Reply parent ID and text are required.');
    }

    final uri = _endpoint('comments', <String, String>{'part': 'snippet'});
    final responseBody = _jsonMap(
      await _post(
        uri,
        <String, dynamic>{
          'snippet': <String, dynamic>{
            'parentId': parentId,
            'textOriginal': trimmed,
          },
        },
      ),
    );
    return responseBody['id']?.toString();
  }

  Future<String> _get(Uri uri, {bool retryOnUnauthorized = true}) async {
    final Map<String, String> headers;
    try {
      headers = await _authHeaders();
    } on Exception catch (error) {
      throw _mapProviderFailure(error);
    }

    http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(_requestTimeout);
    } on TimeoutException {
      throw const OfflineException('YouTube request timed out; will retry.');
    } on SocketException {
      throw const OfflineException('Network is offline or YouTube is unreachable; will retry.');
    } on http.ClientException {
      throw const OfflineException('Network request failed; will retry.');
    }

    if (response.statusCode == 401 && retryOnUnauthorized) {
      final refreshedToken = await _refreshAccessToken();
      if (refreshedToken != null && refreshedToken.isNotEmpty) {
        return _get(uri, retryOnUnauthorized: false);
      }
      throw const AuthExpiredException('Google permission expired. Sign in again.');
    }

    _ensureSuccess(response);
    return response.body;
  }

  Future<String> _post(
    Uri uri,
    Map<String, dynamic> body, {
    bool retryOnUnauthorized = true,
  }) async {
    final Map<String, String> headers;
    try {
      headers = await _authHeaders();
    } on Exception catch (error) {
      throw _mapProviderFailure(error);
    }
    headers['Content-Type'] = 'application/json; charset=utf-8';

    http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw const OfflineException('YouTube request timed out; will retry.');
    } on SocketException {
      throw const OfflineException('Network is offline or YouTube is unreachable; will retry.');
    } on http.ClientException {
      throw const OfflineException('Network request failed; will retry.');
    }

    if (response.statusCode == 401 && retryOnUnauthorized) {
      final refreshedToken = await _refreshAccessToken();
      if (refreshedToken != null && refreshedToken.isNotEmpty) {
        return _post(uri, body, retryOnUnauthorized: false);
      }
      throw const AuthExpiredException('Google permission expired. Sign in again.');
    }

    _ensureSuccess(response);
    return response.body;
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const AuthExpiredException('Google permission expired. Sign in again.');
    }
    return <String, String>{
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    };
  }

  Future<String?> _refreshAccessToken() async {
    final refresh = _refreshAccessTokenProvider;
    if (refresh == null) {
      return null;
    }
    try {
      return await refresh();
    } on Exception catch (error) {
      throw _mapProviderFailure(error);
    }
  }

  void _ensureSuccess(http.Response response) {
    final statusCode = response.statusCode;
    if (statusCode >= 200 && statusCode < 300) {
      return;
    }
    if (statusCode == 401) {
      throw const AuthExpiredException('Google permission expired. Sign in again.');
    }
    throw mapYouTubeError(statusCode, response.body);
  }
}

Exception mapYouTubeError(int statusCode, String body) {
  final decoded = _tryJsonMap(body);
  final error = _stringKeyedMap(decoded['error']);
  final errors = error['errors'];
  String reason = '';
  if (errors is List && errors.isNotEmpty && errors.first is Map) {
    final firstError = _stringKeyedMap(errors.first);
    reason = firstError['reason']?.toString() ?? '';
  }
  if (reason.isEmpty) {
    reason = error['status']?.toString() ?? error['reason']?.toString() ?? '';
  }

  final serverMessage = error['message']?.toString() ?? _safeBodyMessage(body);
  final message = SecretRedactor.redact(
    serverMessage.isEmpty ? 'YouTube API request failed.' : serverMessage,
  );
  final normalizedReason = reason.toLowerCase();

  if (statusCode == 401) {
    return YouTubeApiException(
      message,
      statusCode: statusCode,
      reason: reason,
    );
  }

  if (statusCode == 429 ||
      (statusCode == 403 &&
          _quotaReasons.contains(normalizedReason)) ||
      normalizedReason == 'quotaexceeded' ||
      normalizedReason == 'dailylimitexceeded' ||
      normalizedReason == 'userratelimitexceeded' ||
      normalizedReason == 'ratelimitexceeded') {
    return QuotaExceededException(
      SecretRedactor.redact(message.isEmpty ? 'YouTube quota or rate limit reached.' : message),
    );
  }

  if (statusCode == 403 && normalizedReason == 'commentsdisabled') {
    return CommentsDisabledException(message);
  }

  if (normalizedReason == 'commentrejected') {
    return CommentRejectedException(message);
  }

  if (statusCode == 400 &&
      (normalizedReason == 'invalidcomment' ||
          normalizedReason == 'invalidcommentthread' ||
          normalizedReason == 'invalidcommentparentid')) {
    return InvalidCommentException(message);
  }

  if (statusCode == 403 &&
      (normalizedReason == 'insufficientpermissions' ||
          normalizedReason == 'insufficientpermission' ||
          normalizedReason == 'autherror' ||
          normalizedReason == 'forbidden' ||
          normalizedReason == 'accessnotconfigured')) {
    return InsufficientPermissionsException(message);
  }

  return YouTubeApiException(
    message,
    statusCode: statusCode,
    reason: reason,
  );
}

const Set<String> _quotaReasons = <String>{
  'quotaexceeded',
  'dailylimitexceeded',
  'userratelimitexceeded',
  'ratelimitexceeded',
  'rate_limit_exceeded',
};

String _safeBodyMessage(String body) {
  // Redact before any later truncation; truncating first can remove private-key
  // terminators or secret fields and defeat redaction.
  return body;
}

Exception _mapProviderFailure(Object error) {
  if (error is AuthExpiredException ||
      error is OfflineException ||
      error is QuotaExceededException ||
      error is InsufficientPermissionsException ||
      error is YouTubeApiException ||
      error is CommentsDisabledException ||
      error is CommentRejectedException ||
      error is InvalidCommentException) {
    return error as Exception;
  }

  // Inspect provider error text only to classify it; never reproduce it.
  final providerDetails = <String>[error.toString()];
  try {
    // flutter_appauth exposes `platformErrorDetails.error`; read it without
    // retaining or printing raw provider details. Keep this app's provider
    // classification independent of a particular plugin exception subclass.
    final dynamic appAuthError = error;
    final dynamic details = appAuthError.platformErrorDetails;
    final dynamic providerCode = details?.error;
    if (providerCode != null) {
      providerDetails.add(providerCode.toString());
    }
  } on NoSuchMethodError {
    // Other provider exceptions simply don't expose AppAuth details.
  }
  final lowered = providerDetails.join(' ').toLowerCase();

  if (lowered.contains('invalid_grant') ||
      lowered.contains('invalid grant') ||
      lowered.contains('revoked') ||
      lowered.contains('expired') ||
      lowered.contains('unauthorized') ||
      lowered.contains('invalid_scope') ||
      lowered.contains('invalid_client') ||
      lowered.contains('unauthorized_client') ||
      lowered.contains('access_denied') ||
      lowered.contains('insufficient permission') ||
      lowered.contains('insufficientpermissions')) {
    return const AuthExpiredException('Google permission expired. Sign in again.');
  }

  if (lowered.contains('quota') ||
      lowered.contains('rate limit') ||
      lowered.contains('ratelimit') ||
      lowered.contains('too many requests') ||
      lowered.contains('429')) {
    return const QuotaExceededException('YouTube quota or rate limit reached.');
  }

  if (lowered.contains('socket') ||
      lowered.contains('timeout') ||
      lowered.contains('timed out') ||
      lowered.contains('connection') ||
      lowered.contains('network') ||
      lowered.contains('offline') ||
      lowered.contains('unreachable') ||
      lowered.contains('failed host lookup')) {
    return const OfflineException('Network or Google token service is unreachable; will retry.');
  }

  return const YouTubeApiException(
    'Google token or YouTube request failed safely.',
    reason: 'providerFailure',
  );
}

Map<String, dynamic> _jsonMap(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const YouTubeApiException('YouTube returned invalid JSON.');
  } on FormatException {
    throw const YouTubeApiException('YouTube returned invalid JSON.');
  }
}

Map<String, dynamic> _tryJsonMap(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
  } on FormatException {
    return <String, dynamic>{};
  }
  return <String, dynamic>{};
}

Map<String, dynamic> _stringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return <String, dynamic>{};
}

Uri _endpoint(String name, Map<String, String> queryParameters) {
  return _baseUri.resolve(name).replace(queryParameters: queryParameters);
}

DateTime? _tryParseDate(Object? value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.tryParse(value)?.toUtc();
}
