import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/reply_rules.dart';
import '../models/scan_settings.dart';
import '../models/youtube_models.dart';
import 'foreground_service.dart';
import 'secret_redactor.dart';
import 'secure_settings_store.dart';
import 'youtube_data_api.dart';
import 'youtube_identity_service.dart';

Duration randomReplyDelay(Random random) {
  final seconds = ScanSettings.minReplyDelaySeconds +
      random.nextInt(
        ScanSettings.maxReplyDelaySeconds - ScanSettings.minReplyDelaySeconds + 1,
      );
  return Duration(seconds: seconds);
}

class ScanController extends ChangeNotifier {
  ScanController({
    required YouTubeIdentityService identity,
    required YouTubeApi api,
    required SecureSettingsStore store,
    ForegroundServiceController? foregroundService,
    Future<bool> Function()? requestNotificationPermission,
    DateTime Function()? clock,
    Random? random,
  })  : _identity = identity,
        _api = api,
        _store = store,
        _foregroundService = foregroundService ?? AndroidForegroundServiceController(),
        _requestNotificationPermission = requestNotificationPermission,
        _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final YouTubeIdentityService _identity;
  final YouTubeApi _api;
  final SecureSettingsStore _store;
  final ForegroundServiceController _foregroundService;
  final Future<bool> Function()? _requestNotificationPermission;
  final DateTime Function() _clock;
  final Random _random;

  bool _isInitialized = false;
  bool _isSignedIn = false;
  bool _isBusy = false;
  bool _isRunning = false;
  bool _isScanning = false;
  bool? _notificationPermissionGranted;
  bool _isSendingReply = false;
  bool _isDisposed = false;
  int _scanEpoch = 0;
  String? _sendingCommentId;
  YouTubeChannel? _channel;
  String _keywordReplyText = '';
  String _defaultReply = ReplyRules.defaultReplyText;
  ScanSettings _scanSettings = const ScanSettings();
  String? _errorMessage;
  String _statusMessage = 'Sign in to continue.';
  DateTime? _lastScanTime;
  DateTime? _lastReplyTime;
  DateTime? _nextReplyTime;
  int _repliesSentThisSession = 0;

  final Set<String> _repliedCommentIds = <String>{};
  final Set<String> _botCommentIds = <String>{};
  final Set<String> _suppressedCommentIds = <String>{};
  final List<PendingReply> _pendingReplies = <PendingReply>[];

  Timer? _scanTimer;
  Timer? _replyTimer;

  bool get isInitialized => _isInitialized;
  bool get isSignedIn => _isSignedIn;
  bool get isBusy => _isBusy;
  bool get isRunning => _isRunning;
  bool get isScanning => _isScanning;
  bool? get notificationPermissionGranted => _notificationPermissionGranted;
  YouTubeChannel? get channel => _channel;
  String get keywordReplyText => _keywordReplyText;
  String get defaultReply => _defaultReply;
  ScanSettings get scanSettings => _scanSettings;
  String? get errorMessage => _errorMessage;
  String get statusMessage => _statusMessage;
  DateTime? get lastScanTime => _lastScanTime;
  DateTime? get lastReplyTime => _lastReplyTime;
  DateTime? get nextReplyTime => _nextReplyTime;
  int get repliesSentThisSession => _repliesSentThisSession;
  int get pendingReplyCount => _pendingReplies.length;
  Set<String> get repliedCommentIds => Set<String>.unmodifiable(_repliedCommentIds);
  List<PendingReply> get pendingReplies => List<PendingReply>.unmodifiable(_pendingReplies);

  ReplyRules get currentReplyRules {
    final parsed = parseKeywordReplyLines(_keywordReplyText);
    return ReplyRules(
      keywordReplies: parsed.validRules,
      defaultReply: _defaultReply,
    );
  }

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    try {
      _keywordReplyText = await _store.readKeywordReplyText();
      _defaultReply = await _store.readDefaultReply();
      _scanSettings = await _store.readScanSettings();
      _repliedCommentIds.addAll(await _store.readRepliedCommentIds());
      _botCommentIds.addAll(await _store.readBotCommentIds());
      _lastReplyTime = await _store.readLastReplyTime();
      _nextReplyTime = await _store.readNextReplyTime();
      if (_nextReplyTime == null && _lastReplyTime != null) {
        _nextReplyTime = _lastReplyTime!.add(randomReplyDelay(_random));
      }

      final restored = await _identity.restoreSession();
      if (restored) {
        _isSignedIn = true;
        try {
          await _loadChannel();
        } on AuthExpiredException {
          _isSignedIn = false;
          _errorMessage = 'Google permission expired. Sign in again.';
        } on OfflineException {
          _errorMessage = 'Offline; your session is saved. Try again when connected.';
        } on Exception catch (error) {
          _errorMessage = safeErrorMessage(error);
        }
      }
      _statusMessage = _isSignedIn ? 'Ready. Review settings and press START.' : 'Sign in to continue.';
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
    } finally {
      _isInitialized = true;
      _notify();
    }
  }

  Future<void> signIn() async {
    if (_isBusy) {
      return;
    }
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final didSignIn = await _identity.signIn();
      if (!didSignIn) {
        _statusMessage = 'Sign in was cancelled. No new permission was granted.';
        return;
      }
      _isSignedIn = true;
      await _loadChannel();
      _statusMessage = 'Channel detected. Review settings and press START.';
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'Sign in or channel detection failed.';
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<void> signOut() async {
    await stop();
    try {
      await _identity.signOut();
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
    }
    _isSignedIn = false;
    _channel = null;
    _statusMessage = 'Signed out.';
    _notify();
  }

  Future<void> retryLoadChannel() async {
    if (!_isSignedIn) {
      return;
    }
    _isBusy = true;
    _errorMessage = null;
    _notify();
    try {
      await _loadChannel();
      _statusMessage = 'Channel detected. Review settings and press START.';
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<void> updateKeywordReplyText(String value) async {
    _keywordReplyText = value;
    _notify();
    try {
      await _store.writeKeywordReplyText(value);
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _notify();
    }
  }

  Future<void> updateDefaultReply(String value) async {
    _defaultReply = value;
    _notify();
    try {
      await _store.writeDefaultReply(value);
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _notify();
    }
  }

  Future<void> updateScanSettings(ScanSettings settings) async {
    _scanSettings = settings;
    _notify();
    try {
      await _store.writeScanSettings(settings);
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _notify();
    }
  }

  String? validateReviewDrafts() {
    if (_defaultReply.trim().isEmpty) {
      return 'default_reply cannot be empty.';
    }
    final parsedKeywords = parseKeywordReplyLines(_keywordReplyText);
    if (parsedKeywords.invalidLines.isNotEmpty) {
      final first = parsedKeywords.invalidLines.first;
      return 'Invalid keyword|reply line ${first.lineNumber}. Use keyword|reply, or leave blank.';
    }
    return _scanSettings.validate();
  }

  Future<bool> start({bool consentGiven = false}) async {
    if (_isRunning) {
      return true;
    }
    if (_isBusy) {
      return false;
    }
    if (!consentGiven) {
      _errorMessage = 'Confirm that your replies are appropriate, not spam, and permitted.';
      _notify();
      return false;
    }

    final validationError = validateReviewDrafts();
    if (validationError != null) {
      _errorMessage = validationError;
      _notify();
      return false;
    }
    if (!_isSignedIn) {
      _errorMessage = 'Sign in with Google first.';
      _notify();
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _store.writeKeywordReplyText(_keywordReplyText);
      await _store.writeDefaultReply(_defaultReply);
      await _store.writeScanSettings(_scanSettings);

      if (_channel == null) {
        await _loadChannel();
      }

      if (_requestNotificationPermission != null) {
        _notificationPermissionGranted = await _requestNotificationPermission();
      }

      await _foregroundService.start();
      _isRunning = true;
      _statusMessage = 'Scanning every ${ScanSettings.scanIntervalSeconds} seconds. Press STOP when done.';

      _scanTimer = Timer.periodic(ScanSettings.scanInterval, (_) {
        unawaited(scanOnce());
      });
      _scheduleReplyTimer();
      await scanOnce();
      return _isRunning;
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'Could not start scanning.';
      _isRunning = false;
      _scanTimer?.cancel();
      _scanTimer = null;
      _replyTimer?.cancel();
      _replyTimer = null;
      try {
        await _foregroundService.stop();
      } on Exception {
        // Preserve the original startup error. No secrets are logged.
      }
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<void> stop() async {
    _isRunning = false;
    _scanEpoch++;
    _scanTimer?.cancel();
    _scanTimer = null;
    _replyTimer?.cancel();
    _replyTimer = null;
    _pendingReplies.clear();
    _errorMessage = null;
    _statusMessage =
        'Stopped. No new scans or replies will be scheduled; an in-flight request may already have completed.';

    try {
      await _foregroundService.stop();
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
    }
    await _persistReplyState();
    _notify();
  }

  Future<void> scanOnce() async {
    if (!_isRunning || _isScanning) {
      return;
    }

    _isScanning = true;
    _notify();
    final scanEpoch = _scanEpoch;
    final scanWarnings = <String>[];

    try {
      final currentChannel = _channel ?? await _loadChannel();
      if (!_isRunning || scanEpoch != _scanEpoch) {
        return;
      }
      final parsedKeywords = parseKeywordReplyLines(_keywordReplyText);
      if (parsedKeywords.invalidLines.isNotEmpty) {
        final first = parsedKeywords.invalidLines.first;
        throw InvalidCommentException(
          'Invalid keyword|reply line ${first.lineNumber}. Use keyword|reply, or leave blank.',
        );
      }
      final rules = currentReplyRules;
      if (_defaultReply.trim().isEmpty) {
        throw const InvalidCommentException('default_reply cannot be empty.');
      }

      final videoIds = await _api.listUploadVideoIds(
        uploadsPlaylistId: currentChannel.uploadsPlaylistId,
        maxVideosToCheck: _scanSettings.maxVideosToCheck,
      );
      if (!_isRunning || scanEpoch != _scanEpoch) {
        return;
      }

      for (final videoId in videoIds) {
        if (!_isRunning || scanEpoch != _scanEpoch) {
          break;
        }

        try {
          final comments = await _api.listTopLevelComments(
            videoId: videoId,
            maxCommentsPerVideo: _scanSettings.maxCommentsPerVideo,
          );
          if (!_isRunning || scanEpoch != _scanEpoch) {
            return;
          }
          await _processComments(
            comments: comments,
            fallbackVideoId: videoId,
            myChannelId: currentChannel.id,
            rules: rules,
          );
        } on CommentsDisabledException {
          // Comments disabled on one video must not stop other videos.
          continue;
        } on QuotaExceededException {
          rethrow;
        } on AuthExpiredException {
          rethrow;
        } on OfflineException {
          rethrow;
        } on YouTubeApiException catch (error) {
          scanWarnings.add(safeErrorMessage(error));
          continue;
        } on CommentRejectedException catch (error) {
          scanWarnings.add(safeErrorMessage(error));
          continue;
        } on InvalidCommentException catch (error) {
          scanWarnings.add(safeErrorMessage(error));
          continue;
        } on InsufficientPermissionsException {
          rethrow;
        }
      }

      if (!_isRunning || scanEpoch != _scanEpoch) {
        return;
      }
      _lastScanTime = _clock().toUtc();
      if (scanWarnings.isEmpty) {
        _errorMessage = null;
      } else {
        _errorMessage = scanWarnings.take(3).join('\n');
      }
      _statusMessage = _pendingReplies.isEmpty
          ? 'Scan complete. Waiting for new comments.'
          : 'Scan complete. ${_pendingReplies.length} repl${_pendingReplies.length == 1 ? 'y' : 'ies'} queued.';
    } on QuotaExceededException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'YouTube quota or rate limit reached; will check again on the next scan.';
    } on OfflineException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'Offline or YouTube unreachable; will retry safely when connected.';
    } on AuthExpiredException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      final message = safeErrorMessage(error);
      await stop();
      _isSignedIn = false;
      try {
        await _identity.signOut();
      } on Exception {
        // Preserve the permission error; no raw secrets or provider details are logged.
      }
      _errorMessage = message;
      _statusMessage = 'Google permission expired. Stop and sign in again.';
    } on InsufficientPermissionsException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      final message = safeErrorMessage(error);
      await stop();
      _isSignedIn = false;
      try {
        await _identity.signOut();
      } on Exception {
        // Preserve the permission error; no raw secrets or provider details are logged.
      }
      _errorMessage = message;
      _statusMessage = 'Required YouTube permission was not granted. Sign in again or grant permission.';
    } on CommentsDisabledException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
    } on InvalidCommentException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'Review keyword|reply, default_reply, and scan settings.';
    } on YouTubeApiException catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'YouTube API error; will retry on the next scan.';
    } on Exception catch (error) {
      if (!_isRunning || scanEpoch != _scanEpoch) return;
      _errorMessage = safeErrorMessage(error);
      _statusMessage = 'Scan failed; will retry on the next scan.';
    } finally {
      _isScanning = false;
      _notify();
      _scheduleReplyTimer();
    }
  }

  Future<void> _processComments({
    required List<YouTubeComment> comments,
    required String fallbackVideoId,
    required String myChannelId,
    required ReplyRules rules,
  }) async {
    final commentsInThisScan = <String>{};

    for (final comment in comments) {
      if (!_isRunning) {
        return;
      }
      if (comment.id.isEmpty || !commentsInThisScan.add(comment.id)) {
        continue; // duplicate
      }
      if (comment.authorChannelId == myChannelId) {
        continue; // comments authored by my channel / bot comments
      }
      if (!comment.canReply) {
        continue;
      }
      if (_repliedCommentIds.contains(comment.id) ||
          _botCommentIds.contains(comment.id) ||
          _suppressedCommentIds.contains(comment.id) ||
          _sendingCommentId == comment.id ||
          _pendingReplies.any((pending) => pending.commentId == comment.id)) {
        continue;
      }

      bool ownChannelAlreadyReplied;
      try {
        ownChannelAlreadyReplied = await _api.hasOwnChannelReply(
          commentId: comment.id,
          myChannelId: myChannelId,
        );
      } on CommentsDisabledException {
        continue;
      } on YouTubeApiException {
        rethrow;
      }

      if (!_isRunning) {
        return;
      }

      if (ownChannelAlreadyReplied) {
        _repliedCommentIds.add(comment.id);
        await _persistReplyState();
        continue;
      }

      _pendingReplies.add(
        PendingReply(
          commentId: comment.id,
          videoId: comment.videoId.isEmpty ? fallbackVideoId : comment.videoId,
          replyText: replyForComment(comment.text, rules),
        ),
      );
      _notify();
      _scheduleReplyTimer();
    }
  }

  Future<void> _sendNextReply() async {
    if (_isSendingReply) {
      return;
    }
    _isSendingReply = true;
    try {
      await _sendNextReplyOnce();
    } finally {
      _isSendingReply = false;
      _sendingCommentId = null;
    }
  }

  Future<void> _sendNextReplyOnce() async {
    _replyTimer = null;
    if (!_isRunning || _pendingReplies.isEmpty) {
      return;
    }
    if (!_canReplyNow) {
      _scheduleReplyTimer();
      return;
    }

    final pending = _pendingReplies.first;
    _sendingCommentId = pending.commentId;
    final myChannelId = _channel?.id ?? '';
    if (myChannelId.isEmpty) {
      _scheduleReplyTimer(retryAfter: ScanSettings.scanInterval);
      return;
    }

    try {
      if (_repliedCommentIds.contains(pending.commentId)) {
        _removePending(pending.commentId);
        _scheduleReplyTimer();
        return;
      }

      bool ownChannelAlreadyReplied;
      try {
        ownChannelAlreadyReplied = await _api.hasOwnChannelReply(
          commentId: pending.commentId,
          myChannelId: myChannelId,
        );
      } on CommentsDisabledException {
        _removePending(pending.commentId);
        _suppressedCommentIds.add(pending.commentId);
        _scheduleReplyTimer();
        return;
      }

      if (ownChannelAlreadyReplied) {
        _removePending(pending.commentId);
        _repliedCommentIds.add(pending.commentId);
        await _persistReplyState();
        _scheduleReplyTimer();
        _notify();
        return;
      }

      if (!_isRunning) {
        return;
      }

      final insertedReplyId = await _api.insertReply(
        parentId: pending.commentId,
        textOriginal: pending.replyText,
      );

      if (_repliedCommentIds.contains(pending.commentId)) {
        // Another check found/processed this comment while insert was in flight.
      } else {
        _repliedCommentIds.add(pending.commentId);
      }
      if (insertedReplyId != null && insertedReplyId.isNotEmpty) {
        _botCommentIds.add(insertedReplyId);
      }
      _removePending(pending.commentId);
      final now = _clock().toUtc();
      _lastReplyTime = now;
      _nextReplyTime = now.add(randomReplyDelay(_random));
      _repliesSentThisSession++;
      if (_isRunning) {
        _statusMessage = 'Reply sent. Next reply can be sent after a randomized pause.';
        _errorMessage = null;
      }
      await _persistReplyState();
    } on CommentsDisabledException catch (error) {
      _removePending(pending.commentId);
      _suppressedCommentIds.add(pending.commentId);
      _errorMessage = safeErrorMessage(error);
    } on CommentRejectedException catch (error) {
      _removePending(pending.commentId);
      _suppressedCommentIds.add(pending.commentId);
      _errorMessage = safeErrorMessage(error);
    } on InvalidCommentException catch (error) {
      _removePending(pending.commentId);
      _suppressedCommentIds.add(pending.commentId);
      _errorMessage = safeErrorMessage(error);
    } on QuotaExceededException catch (error) {
      _errorMessage = safeErrorMessage(error);
      _scheduleReplyTimer(retryAfter: ScanSettings.scanInterval);
      _notify();
      return;
    } on OfflineException catch (error) {
      _errorMessage = safeErrorMessage(error);
      _scheduleReplyTimer(retryAfter: ScanSettings.scanInterval);
      _notify();
      return;
    } on AuthExpiredException catch (error) {
      final message = safeErrorMessage(error);
      await stop();
      _isSignedIn = false;
      try {
        await _identity.signOut();
      } on Exception {
        // Preserve the permission error; no raw secrets or provider details are logged.
      }
      _errorMessage = message;
      _statusMessage = 'Google permission expired. Sign in again.';
      _notify();
      return;
    } on InsufficientPermissionsException catch (error) {
      final message = safeErrorMessage(error);
      await stop();
      _isSignedIn = false;
      try {
        await _identity.signOut();
      } on Exception {
        // Preserve the permission error; no raw secrets or provider details are logged.
      }
      _errorMessage = message;
      _statusMessage = 'Required YouTube permission was not granted. Sign in again or grant permission.';
      _notify();
      return;
    } on YouTubeApiException catch (error) {
      _errorMessage = safeErrorMessage(error);
      _scheduleReplyTimer(retryAfter: ScanSettings.scanInterval);
      _notify();
      return;
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _scheduleReplyTimer(retryAfter: ScanSettings.scanInterval);
      _notify();
      return;
    }

    _scheduleReplyTimer();
    _notify();
  }

  bool get _canReplyNow {
    final nextReplyTime = _nextReplyTime;
    if (nextReplyTime == null) {
      return true;
    }
    return !nextReplyTime.isAfter(_clock().toUtc());
  }

  void _scheduleReplyTimer({Duration retryAfter = Duration.zero}) {
    _replyTimer?.cancel();
    _replyTimer = null;
    if (!_isRunning || _pendingReplies.isEmpty) {
      return;
    }

    final now = _clock().toUtc();
    final scheduledFor = _nextReplyTime ?? now;
    var wait = scheduledFor.isAfter(now) ? scheduledFor.difference(now) : Duration.zero;
    if (wait < retryAfter) {
      wait = retryAfter;
    }

    _replyTimer = Timer(wait, () {
      unawaited(_sendNextReply());
    });
  }

  void _removePending(String commentId) {
    _pendingReplies.removeWhere((pending) => pending.commentId == commentId);
  }

  Future<YouTubeChannel> _loadChannel() async {
    final loadedChannel = await _api.getMyChannel();
    _channel = loadedChannel;
    _notify();
    return loadedChannel;
  }

  Future<void> _persistReplyState() async {
    try {
      await _store.writeRepliedCommentIds(_repliedCommentIds);
      await _store.writeBotCommentIds(_botCommentIds);
      await _store.writeLastReplyTime(_lastReplyTime);
      await _store.writeNextReplyTime(_nextReplyTime);
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
    }
  }

  Future<void> requestBatteryOptimizationExemption() async {
    try {
      await _foregroundService.requestBatteryOptimizationExemption();
    } on Exception catch (error) {
      _errorMessage = safeErrorMessage(error);
      _notify();
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _foregroundService.isIgnoringBatteryOptimizations();
    } on Exception {
      return false;
    }
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isRunning = false;
    _scanTimer?.cancel();
    _replyTimer?.cancel();
    unawaited(
      _foregroundService.stop().catchError((Object _) {
        // Disposal must not throw secrets or failure details.
      }),
    );
    super.dispose();
  }
}
