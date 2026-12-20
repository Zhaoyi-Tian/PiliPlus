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

  test(
    'non-Android long press increases only forward bytes and restores at 1x',
    () {
      final normal = options(1, bps: 16000000);
      final fast = options(3, bps: 16000000);
      expect(normal['demuxer-max-bytes'], '${4 * mib}');
      expect(fast['demuxer-max-bytes'], '33000000');
      expect(fast['demuxer-max-back-bytes'], '${4 * mib}');
      expect(fast['cache-secs'], '48.000');
      expect(fast['demuxer-hysteresis-secs'], '32.000');
      expect(options(1, bps: 16000000), normal);
    },
  );

  test('bounds memory for extreme, low and unknown bitrates', () {
    expect(options(4, bps: 90000000)['demuxer-max-bytes'], '${32 * mib}');
    expect(options(3, bps: 300000)['demuxer-max-bytes'], '${4 * mib}');
    expect(options(3)['demuxer-max-bytes'], '${12 * mib}');
    expect(options(0.5)['demuxer-max-bytes'], '${4 * mib}');
  });

  test('Android VOD keeps fixed limits through speed and bitrate changes', () {
    for (final speed in [0.5, 1.0, 2.0, 3.0, 4.0]) {
      for (final bps in [null, 0, 300000, 16000000, 90000000]) {
        final limits = VodBuffer.options(
          speed: speed,
          seconds: 16,
          videoBitsPerSecond: bps,
          manualMiB: null,
          androidVideo: true,
        );
        expect(limits['demuxer-max-bytes'], '${64 * mib}');
        expect(limits['demuxer-max-back-bytes'], '${16 * mib}');
        expect(limits['cache-secs'], (speed * 16).toStringAsFixed(3));
      }
    }
  });

  test('Android keeps the configured time cap and manual byte limits', () {
    for (final size in [2.5, 4.0, 64.0]) {
      final limits = VodBuffer.options(
        speed: 3,
        seconds: 8,
        manualMiB: size,
        androidVideo: true,
      );
      expect(limits['cache-secs'], '24.000');
      expect(limits['demuxer-hysteresis-secs'], '16.000');
      expect(limits['demuxer-max-bytes'], '${(size * mib).round()}');
      expect(limits['demuxer-max-back-bytes'], limits['demuxer-max-bytes']);
    }
  });

  test('explicit limits win even when set to the default value', () {
    for (final size in [2.5, 4.0, 64.0]) {
      final fast = options(3, bps: 16000000, manual: size);
      expect(fast['demuxer-max-bytes'], '${(size * mib).round()}');
      expect(fast['demuxer-max-back-bytes'], fast['demuxer-max-bytes']);
    }
  });
}
