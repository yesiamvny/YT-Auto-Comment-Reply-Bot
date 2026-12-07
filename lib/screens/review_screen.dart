import 'dart:async';

import 'package:flutter/material.dart';

import '../models/scan_settings.dart';
import '../services/scan_controller.dart';
import 'policy_checklist_screen.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({required this.controller, super.key});

  final ScanController controller;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final TextEditingController _keywordReplyController;
  late final TextEditingController _defaultReplyController;
  late final TextEditingController _maxVideosController;
  late final TextEditingController _maxCommentsController;

  bool _consentGiven = false;
  String? _localError;

  ScanController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _keywordReplyController = TextEditingController(text: controller.keywordReplyText);
    _defaultReplyController = TextEditingController(text: controller.defaultReply);
    _maxVideosController = TextEditingController(
      text: controller.scanSettings.maxVideosToCheck.toString(),
    );
    _maxCommentsController = TextEditingController(
      text: controller.scanSettings.maxCommentsPerVideo.toString(),
    );
  }

  @override
  void dispose() {
    _keywordReplyController.dispose();
    _defaultReplyController.dispose();
    _maxVideosController.dispose();
    _maxCommentsController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    _clearLocalError();

    final maxVideos = _nonNegativeInt(_maxVideosController);
    if (maxVideos == null) {
      setState(() => _localError = 'max_videos_to_check must be 0 (all) or a positive number.');
      return;
    }
    final maxComments = _nonNegativeInt(_maxCommentsController);
    if (maxComments == null) {
      setState(() => _localError = 'max_comments_per_video must be 0 (all) or a positive number.');
      return;
    }

    await controller.updateScanSettings(
      controller.scanSettings.copyWith(
        maxVideosToCheck: maxVideos,
        maxCommentsPerVideo: maxComments,
      ),
    );

    final validationError = controller.validateReviewDrafts();
    if (validationError != null) {
      setState(() => _localError = validationError);
      return;
    }

    final started = await controller.start(consentGiven: _consentGiven);
    if (!started && mounted) {
      setState(() => _localError = controller.errorMessage);
    }
  }

  int? _nonNegativeInt(TextEditingController controller) {
    final parsed = int.tryParse(controller.text.trim());
    if (parsed == null || parsed < 0) {
      return null;
    }
    return parsed;
  }

  void _clearLocalError() {
    if (mounted && _localError != null) {
      setState(() => _localError = null);
    }
  }

  Future<void> _persistScanSettingsIfValid() async {
    final maxVideos = _nonNegativeInt(_maxVideosController);
    final maxComments = _nonNegativeInt(_maxCommentsController);
    if (maxVideos == null || maxComments == null) {
      return; // invalid drafts are rejected on START; last valid settings remain saved
    }
    await controller.updateScanSettings(
      controller.scanSettings.copyWith(
        maxVideosToCheck: maxVideos,
        maxCommentsPerVideo: maxComments,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRunning = controller.isRunning;
    final channel = controller.channel;
    final error = _localError ?? controller.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review replies'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Policy checklist',
            icon: const Icon(Icons.policy_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PolicyChecklistScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Your YouTube channel', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          if (channel == null) ...<Widget>[
                            const Text('Channel not detected yet.'),
                            const SizedBox(height: 8),
                            FilledButton.tonal(
                              onPressed: controller.isBusy ? null : controller.retryLoadChannel,
                              child: const Text('Detect my channel'),
                            ),
                          ] else ...<Widget>[
                            Text(channel.title.isEmpty ? '(Untitled channel)' : channel.title),
                            const SizedBox(height: 8),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: const Text('Advanced: read-only channel ID'),
                              children: <Widget>[
                                SelectableText(channel.id),
                                const SizedBox(height: 8),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _keywordReplyController,
                    minLines: 5,
                    maxLines: 12,
                    enabled: !isRunning,
                    onChanged: (value) {
                      _clearLocalError();
                      unawaited(controller.updateKeywordReplyText(value));
                    },
                    decoration: const InputDecoration(
                      labelText: 'Keyword replies',
                      hintText: 'keyword|reply\nprice|Thanks! See the price in the video.\nQUESTION|I will answer soon.',
                      helperText:
                          'One per line: keyword|reply. Case-insensitive substring. First matching keyword wins.',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _defaultReplyController,
                    enabled: !isRunning,
                    onChanged: (value) {
                      _clearLocalError();
                      unawaited(controller.updateDefaultReply(value));
                    },
                    decoration: const InputDecoration(
                      labelText: 'default_reply',
                      border: OutlineInputBorder(),
                      helperText: 'Sent when no keyword matches.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  ExpansionTile(
                    title: const Text('Scan settings'),
                    children: <Widget>[
                      TextField(
                        controller: _maxVideosController,
                        keyboardType: TextInputType.number,
                        enabled: !isRunning,
                        onChanged: (_) {
                          _clearLocalError();
                          unawaited(_persistScanSettingsIfValid());
                        },
                        decoration: const InputDecoration(
                          labelText: 'max_videos_to_check',
                          helperText: '0 means check all my uploads.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _maxCommentsController,
                        keyboardType: TextInputType.number,
                        enabled: !isRunning,
                        onChanged: (_) {
                          _clearLocalError();
                          unawaited(_persistScanSettingsIfValid());
                        },
                        decoration: const InputDecoration(
                          labelText: 'max_comments_per_video',
                          helperText: '0 means check all comments on each selected video.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.timer_outlined),
                        title: Text('Scan interval'),
                        subtitle: Text('${ScanSettings.scanIntervalSeconds} seconds'),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.hourglass_bottom),
                        title: const Text('Between replies'),
                        subtitle: Text(
                          'Random delay ${ScanSettings.minReplyDelaySeconds}-${ScanSettings.maxReplyDelaySeconds} seconds.',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    value: _consentGiven,
                    onChanged: isRunning
                        ? null
                        : (value) => setState(() => _consentGiven = value ?? false),
                    title: const Text('Consent and policy check'),
                    subtitle: const Text(
                      'I own or am allowed to reply on this channel. My keyword and default replies are appropriate, relevant, not spam, not impersonation, and permitted. I checked current YouTube policy, restrictions, verification, quota, and rate limits.',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: isRunning
                        ? controller.stop
                        : (controller.isBusy
                            ? null
                            : (_consentGiven ? _start : null)),
                    icon: Icon(isRunning ? Icons.stop_circle_outlined : Icons.play_circle_outline),
                    label: Text(isRunning ? 'STOP' : 'START'),
                  ),
                  if (!isRunning && !_consentGiven && !controller.isBusy)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Check consent and policy to enable START.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: controller.isBusy
                        ? null
                        : controller.requestBatteryOptimizationExemption,
                    icon: const Icon(Icons.battery_saver_outlined),
                    label: const Text('Optional: battery optimization exemption'),
                  ),
                  const SizedBox(height: 12),
                  if (isRunning)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              controller.notificationPermissionGranted == false
                                  ? 'Notification permission was denied; no persistent notification may appear. Scanning can still run, and STOP remains in app.'
                                  : 'Minimize the app. If notification permission/channel allows it, a persistent notification shows scanning. Press STOP when done.',
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'App swipe-close/kill, force-stop, battery optimization, phone off, network loss, Android restrictions, or app termination may stop scanning. Phone must stay on + network + app not killed. Not strict 24/7 reliability. Already-posted replies are not recalled.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (controller.isScanning) ...<Widget>[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 16),
                  Text('Status', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(controller.statusMessage),
                  if (controller.lastScanTime != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text('Last scan: ${controller.lastScanTime!.toLocal()}'),
                  ],
                  if (controller.lastReplyTime != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text('Last reply: ${controller.lastReplyTime!.toLocal()}'),
                  ],
                  const SizedBox(height: 4),
                  Text('Queued replies: ${controller.pendingReplyCount}'),
                  Text('Replies sent this session: ${controller.repliesSentThisSession}'),
                  if (error != null && error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(error, style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: controller.isRunning ? null : controller.signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
