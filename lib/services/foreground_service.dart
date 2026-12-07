import 'package:flutter/services.dart';

abstract class ForegroundServiceController {
  Future<void> start();
  Future<void> stop();
  Future<bool> isIgnoringBatteryOptimizations();
  Future<void> requestBatteryOptimizationExemption();
}

class AndroidForegroundServiceController implements ForegroundServiceController {
  static const MethodChannel _channel = MethodChannel(
    'com.example.youtubecommentreplier/foreground_service',
  );

  @override
  Future<void> start() async {
    await _channel.invokeMethod<void>('startForegroundService');
  }

  @override
  Future<void> stop() async {
    await _channel.invokeMethod<void>('stopForegroundService');
  }

  @override
  Future<bool> isIgnoringBatteryOptimizations() async {
    final result = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
    return result ?? false;
  }

  @override
  Future<void> requestBatteryOptimizationExemption() async {
    await _channel.invokeMethod<void>('requestBatteryOptimizationExemption');
  }
}

class NoopForegroundServiceController implements ForegroundServiceController {
  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => false;

  @override
  Future<void> requestBatteryOptimizationExemption() async {}
}
