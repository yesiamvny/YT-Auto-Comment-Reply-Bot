import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/scan_settings.dart';
import 'package:youtube_comment_replier/services/scan_controller.dart';

void main() {
  test('randomReplyDelay returns integer seconds from 180 through 240 inclusive', () {
    for (var seed = 0; seed < 500; seed++) {
      final delay = randomReplyDelay(Random(seed));
      expect(delay.inMicroseconds % Duration(seconds: 1).inMicroseconds, 0);
      expect(delay.inSeconds, inInclusiveRange(ScanSettings.minReplyDelaySeconds, ScanSettings.maxReplyDelaySeconds));
    }
  });

  test('both randomized boundaries are reachable', () {
    // Random(seed).nextInt(61) produces 0 and 60 for some seeds; verify scan over many seeds.
    final seconds = <int>{};
    for (var seed = 0; seed < 1000; seed++) {
      seconds.add(randomReplyDelay(Random(seed)).inSeconds);
    }
    expect(seconds, contains(ScanSettings.minReplyDelaySeconds));
    expect(seconds, contains(ScanSettings.maxReplyDelaySeconds));
    expect(seconds, hasLength(61));
  });
}
