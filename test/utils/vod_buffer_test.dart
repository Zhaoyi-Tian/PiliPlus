import 'package:PiliPlus/plugin/pl_player/models/vod_buffer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mib = 1 << 20;
  Map<String, String> options(double speed, {int? bps, double? manual}) =>
      VodBuffer.options(
        speed: speed,
        seconds: 16,
        manualMiB: manual,
        videoBitsPerSecond: bps,
      );

  test('a long press increases only forward bytes and restores at 1x', () {
    final normal = options(1, bps: 16000000);
    final fast = options(3, bps: 16000000);
    expect(normal['demuxer-max-bytes'], '${4 * mib}');
    expect(fast['demuxer-max-bytes'], '33000000');
    expect(fast['demuxer-max-back-bytes'], '${4 * mib}');
    expect(fast['cache-secs'], '48.000');
    expect(fast['demuxer-hysteresis-secs'], '32.000');
    expect(options(1, bps: 16000000), normal);
  });

  test('bounds memory for extreme, low and unknown bitrates', () {
    expect(options(4, bps: 90000000)['demuxer-max-bytes'], '${32 * mib}');
    expect(options(3, bps: 300000)['demuxer-max-bytes'], '${4 * mib}');
    expect(options(3)['demuxer-max-bytes'], '${12 * mib}');
    expect(options(0.5)['demuxer-max-bytes'], '${4 * mib}');
  });

  test('nearby seek cache uses bounded compressed media bytes', () {
    Map<String, String> seekOptions(double speed, int? bps, [double? manual]) =>
        VodBuffer.options(
          speed: speed,
          seconds: 16,
          manualMiB: manual,
          videoBitsPerSecond: bps,
          afterSeek: true,
        );
    final seek = seekOptions(1, 16000000);
    expect(seek['demuxer-max-bytes'], '11000000');
    expect(seek['demuxer-max-back-bytes'], '${8 * mib}');
    expect(seekOptions(1, 64000000)['demuxer-max-bytes'], '${12 * mib}');
    expect(seekOptions(3, 16000000)['demuxer-max-bytes'], '33000000');
    expect(seekOptions(1, null), options(1));
    expect(seekOptions(1, 2000000), options(1));
    expect(seekOptions(3, 16000000, 2.5), options(3, manual: 2.5));
  });

  test('explicit limits win even when set to the default value', () {
    for (final size in [2.5, 4.0, 64.0]) {
      final fast = options(3, bps: 16000000, manual: size);
      expect(fast['demuxer-max-bytes'], '${(size * mib).round()}');
      expect(fast['demuxer-max-back-bytes'], fast['demuxer-max-bytes']);
    }
  });
}
