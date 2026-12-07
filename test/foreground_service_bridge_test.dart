import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/services/foreground_service.dart';

void main() {
  testWidgets('forwards Foreground Service START/STOP over the native channel', (tester) async {
    const channel = MethodChannel('com.example.youtubecommentreplier/foreground_service');
    final calls = <MethodCall>[];

    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    final service = AndroidForegroundServiceController();
    await service.start();
    await service.stop();

    expect(
      calls.map((call) => call.method).toList(),
      <String>['startForegroundService', 'stopForegroundService'],
    );
    expect(calls, hasLength(2));
    expect(calls.first.arguments, isNull);
    expect(calls.last.arguments, isNull);
  });

  testWidgets('battery optimization checks and exemption request use native bridge', (tester) async {
    const channel = MethodChannel('com.example.youtubecommentreplier/foreground_service');
    final calls = <MethodCall>[];

    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'isIgnoringBatteryOptimizations') return true;
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    final service = AndroidForegroundServiceController();
    expect(await service.isIgnoringBatteryOptimizations(), isTrue);
    await service.requestBatteryOptimizationExemption();

    expect(
      calls.map((call) => call.method).toList(),
      <String>['isIgnoringBatteryOptimizations', 'requestBatteryOptimizationExemption'],
    );
  });
}
