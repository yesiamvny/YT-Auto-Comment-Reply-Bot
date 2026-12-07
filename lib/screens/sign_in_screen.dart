import 'package:flutter/material.dart';

import '../app_config.dart';
import '../services/scan_controller.dart';
import 'policy_checklist_screen.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({required this.controller, super.key});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('YouTube Comment Replier')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Icon(Icons.smart_toy_outlined, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 24),
                  Text(
                    'Reply to your YouTube comments',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Sign in with Google, grant only the requested YouTube permission, review your keyword replies, then press START. No API key. No client secret.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: controller.isBusy || !AppConfig.hasGoogleAndroidClientId
                        ? null
                        : controller.signIn,
                    icon: const Icon(Icons.login),
                    label: Text(controller.isBusy ? 'Please wait...' : 'Sign in with Google'),
                  ),
                  const SizedBox(height: 12),
                  if (!AppConfig.hasGoogleAndroidClientId) ...<Widget>[
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Build setup needed: GOOGLE_ANDROID_CLIENT_ID was not supplied. This is an Android OAuth client ID, not an API key or client secret. The app builder must register package ${AppConfig.appPackageName} + SHA-1 and rebuild.',
                          style: TextStyle(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 12),
                  if (controller.errorMessage != null) ...<Widget>[
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          controller.errorMessage!,
                          style: TextStyle(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ),
                  ] else
                    Text(
                      controller.statusMessage,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PolicyChecklistScreen(),
                        ),
                      );
                    },
                    child: const Text('Policy checklist'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Automated commenting may violate YouTube policy or spam rules. Check current YouTube Terms, API policy, verification, quota, and commenting restrictions. No legal advice or no-ban guarantee.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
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
