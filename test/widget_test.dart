import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/app.dart';
import 'package:youtube_comment_replier/screens/policy_checklist_screen.dart';
import 'package:youtube_comment_replier/screens/review_screen.dart';
import 'package:youtube_comment_replier/screens/sign_in_screen.dart';
import 'package:youtube_comment_replier/services/scan_controller.dart';
import 'package:youtube_comment_replier/services/secure_settings_store.dart';

import 'scan_controller_test.dart' show FakeForegroundService, FakeIdentity, FakeYouTubeApi;
import 'secure_settings_store_test.dart' show InMemorySecureStorage;

Future<void> scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

Future<void> expectContainingAfterScroll(WidgetTester tester, String text) async {
  final target = find.textContaining(text);
  final scrollable = find.byType(Scrollable).first;

  for (var i = 0; i < 40; i++) {
    if (tester.any(target)) {
      break;
    }
    await tester.drag(scrollable, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 50));
  }

  expect(target, findsWidgets);
}

Future<ScanController> testController({bool signedIn = false}) async {
  final api = FakeYouTubeApi();
  final controller = ScanController(
    identity: FakeIdentity(),
    api: api,
    store: SecureSettingsStore(storage: InMemorySecureStorage()),
    foregroundService: FakeForegroundService(),
    requestNotificationPermission: () async => true,
  );
  await controller.initialize();
  if (signedIn) {
    await controller.signIn();
  }
  return controller;
}

void main() {
  testWidgets('Material 3 app opens simple sign-in screen; no API key or client secret fields', (tester) async {
    final controller = await testController();
    await tester.pumpWidget(YouTubeCommentReplierApp(controller: controller));

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.textContaining('No API key'), findsOneWidget);
    expect(find.textContaining('No client secret'), findsOneWidget);
    expect(find.textContaining('GOOGLE_ANDROID_CLIENT_ID'), findsOneWidget); // build setup note, not app user entry
    expect(find.textContaining('API key'), findsWidgets); // policy note, not secret field
    expect(find.byType(TextField), findsNothing);

    controller.dispose();
  });

  testWidgets('review screen has channel, keyword|reply, default_reply, scan settings, consent, START/STOP, battery, policy', (tester) async {
    final controller = await testController(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: ReviewScreen(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Your YouTube channel'), findsOneWidget);
    expect(find.text('My Channel'), findsOneWidget);
    expect(find.text('Advanced: read-only channel ID'), findsOneWidget);
    expect(find.text('Keyword replies'), findsOneWidget);
    expect(find.textContaining('One per line: keyword|reply'), findsOneWidget);
    expect(find.text('default_reply'), findsOneWidget);
    expect(find.text('Thanks for watching!'), findsOneWidget);
    expect(find.text('Scan settings'), findsOneWidget);
    expect(find.text('max_videos_to_check'), findsNothing); // inside collapsed expansion; still built? tolerate hidden
    expect(find.text('Consent and policy check'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('STOP'), findsNothing);
    expect(find.text('Optional: battery optimization exemption'), findsOneWidget);
    expect(find.byTooltip('Policy checklist'), findsOneWidget);

    await tester.tap(find.text('Scan settings'));
    await tester.pumpAndSettle();
    expect(find.text('max_videos_to_check'), findsOneWidget);
    expect(find.text('max_comments_per_video'), findsOneWidget);
    expect(find.textContaining('0 means check all my uploads'), findsOneWidget);
  });

  testWidgets('START disabled until consent; then enabled; running shows STOP and minimized guidance; STOP stops', (tester) async {
    final controller = await testController(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: ReviewScreen(controller: controller)));
    await tester.pumpAndSettle();

    FilledButton startButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'START'));
    expect(startButton.onPressed, isNull);

    await scrollToAndTap(tester, find.text('Consent and policy check'));
    await tester.pumpAndSettle();

    startButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'START'));
    expect(startButton.onPressed, isNotNull);

    await scrollToAndTap(tester, find.widgetWithText(FilledButton, 'START'));
    await tester.pumpAndSettle();

    if (!tester.any(find.widgetWithText(FilledButton, 'STOP'))) {
      final startFinder = find.widgetWithText(FilledButton, 'START');
      final startButton = startFinder.evaluate().isEmpty ? null : tester.widget<FilledButton>(startFinder);
      print(
        'DEBUG START STATE isRunning=${controller.isRunning} '
        'isBusy=${controller.isBusy} '
        'validation=${controller.validateReviewDrafts()} '
        'error=${controller.errorMessage} '
        'status=${controller.statusMessage} '
        'startOnPressed=${startButton?.onPressed != null} '
        'pending=${controller.pendingReplyCount}',
      );
    }

    expect(find.widgetWithText(FilledButton, 'STOP'), findsOneWidget);
    expect(find.textContaining('Minimize the app'), findsOneWidget);
    expect(find.textContaining('Phone must stay on + network + app not killed'), findsOneWidget);
    expect(find.textContaining('Not strict 24/7 reliability'), findsOneWidget);

    await scrollToAndTap(tester, find.widgetWithText(FilledButton, 'STOP'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'START'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('invalid keyword line is shown; consent alone not enough', (tester) async {
    final controller = await testController(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: ReviewScreen(controller: controller)));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Keyword replies'), 'not a valid line');
    await scrollToAndTap(tester, find.text('Consent and policy check'));
    await tester.pumpAndSettle();
    await scrollToAndTap(tester, find.widgetWithText(FilledButton, 'START'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Invalid keyword|reply line'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'START'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('invalid numeric scan settings are shown; consent alone not enough', (tester) async {
    final controller = await testController(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: ReviewScreen(controller: controller)));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Keyword replies'), 'price|Price reply');
    await scrollToAndTap(tester, find.text('Scan settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.widgetWithText(TextField, 'max_videos_to_check'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'max_videos_to_check'), '-1');
    await tester.pump();

    await scrollToAndTap(tester, find.text('Consent and policy check'));
    await tester.pumpAndSettle();

    await scrollToAndTap(tester, find.widgetWithText(FilledButton, 'START'));
    await tester.pumpAndSettle();

    expect(
      find.text('max_videos_to_check must be 0 (all) or a positive number.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'START'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'STOP'), findsNothing);

    controller.dispose();
  });

  testWidgets('policy checklist includes verification, quota, consent, spam, policy, no legal/no-ban claims, secrets', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PolicyChecklistScreen()));
    expect(find.textContaining('not legal advice'), findsOneWidget);
    await expectContainingAfterScroll(tester, 'Google OAuth verification');
    await expectContainingAfterScroll(tester, 'quota');
    await expectContainingAfterScroll(tester, 'appropriate user consent');
    await expectContainingAfterScroll(tester, 'Do not post irrelevant comments, spam');
    await expectContainingAfterScroll(tester, 'no-ban guarantee');
    await expectContainingAfterScroll(tester, 'client secret');
  });

  testWidgets('sign in screen policy checklist can open', (tester) async {
    final controller = await testController();
    await tester.pumpWidget(MaterialApp(home: SignInScreen(controller: controller)));
    await scrollToAndTap(tester, find.text('Policy checklist'));
    await tester.pumpAndSettle();
    expect(find.byType(PolicyChecklistScreen), findsOneWidget);
    controller.dispose();
  });
}
