import 'package:flutter/material.dart';

class PolicyChecklistScreen extends StatelessWidget {
  const PolicyChecklistScreen({super.key});

  static const checklist = <String>[
    'Check current YouTube Terms of Service, YouTube API Services Terms, Developer Policies, API documentation, commenting restrictions, account standing, verification, and quota.',
    'Check current Google OAuth verification requirements and sensitive/restricted scope review requirements.',
    'Check Play Console / Play policies if distributing publicly; do not ship an unverified private build to public users.',
    'Request only the required YouTube permission: https://www.googleapis.com/auth/youtube.force-ssl.',
    'Obtain appropriate user consent. Confirm the app may reply on the user\'s channel and that each reply is wanted, relevant, accurate, and not misleading.',
    'Do not post irrelevant comments, spam, mass keyword replies, duplicate replies, impersonation, fake engagement, or content that hides automation.',
    'Do not bypass YouTube restrictions, rate limits, moderation, commenting restrictions, quota, verification, account restrictions, or platform rules.',
    'Respect rate limits: scan every 60 seconds; random delay 180-240 seconds between replies; quota/rate-limited scans retry safely on a later check unless you press STOP; choose appropriate max_videos_to_check and max_comments_per_video.',
    'Do not post replies that violate community guidelines, legal restrictions, privacy, copyright, defamation, harassment, or commercial restrictions.',
    'Do not claim legal advice, full policy compliance, strict 24/7 reliability, no-ban guarantee, or permission to automate beyond the user\'s rights.',
    'Automated commenting / mass keyword replies may violate policy or spam rules even when technically possible.',
    'Secrets: no API key, client secret, access token, refresh token, private key, keystore, or token value in source, APK assets, logs, screenshots, issues, commits, or messages.',
    'Stop when unsure; review generated replies; monitor channel activity; respond to platform enforcement; support revocation/sign-out.',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Policy checklist')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: checklist.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Checklist only; not legal advice. Current policy checks remain your responsibility.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              );
            }
            return CheckboxListTile(
              value: false,
              onChanged: null,
              title: Text(checklist[index - 1]),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
            );
          },
        ),
      ),
    );
  }
}
