import 'package:flutter/material.dart';

import 'app_config.dart';
import 'screens/review_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/scan_controller.dart';

class YouTubeCommentReplierApp extends StatelessWidget {
  const YouTubeCommentReplierApp({required this.controller, super.key});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          ),
          home: controller.isSignedIn || controller.isRunning
              ? ReviewScreen(controller: controller)
              : SignInScreen(controller: controller),
        );
      },
    );
  }
}
