/// mpv limits readahead by both media time and compressed packet bytes.
abstract final class VodBuffer {
  static const _mib = 1 << 20;
  // Shared fallback for live and audio. Android VOD uses independent limits.
  static const defaultMiB = 4.0;
  static const androidAheadMiB = 64;
  static const androidBehindMiB = 16;

  static Map<String, String> options({
    required double speed,
    required double seconds,
    required double? manualMiB,
    int? videoBitsPerSecond,
    bool androidVideo = false,
  }) {
    final mediaSeconds = seconds * speed;
    final baseBytes = ((manualMiB ?? defaultMiB) * _mib).round();
    var ahead = baseBytes;
    var behind = baseBytes;
    if (manualMiB == null && androidVideo) {
      // Fill ahead even before a long press. Only the media-time limit
      // follows speed. Both byte limits remain fixed through seeks.
      ahead = androidAheadMiB * _mib;
      behind = androidBehindMiB * _mib;
    } else if (manualMiB == null && speed > 1) {
      // Aim for five wall-clock seconds at the selected DASH bitrate, with
      // headroom for audio and packet overhead. Don't inflate seek history.
      final bytes = videoBitsPerSecond != null && videoBitsPerSecond > 0
          ? videoBitsPerSecond / 8 * speed * 5 * 1.1
          : baseBytes * speed;
      ahead = bytes.round().clamp(baseBytes, 32 * _mib);
    }
    return {
      'cache': 'yes',
      'cache-secs': mediaSeconds.toStringAsFixed(3),
      'demuxer-hysteresis-secs': (mediaSeconds / 1.5).toStringAsFixed(3),
      'demuxer-max-bytes': '$ahead',
      'demuxer-max-back-bytes': '$behind',
    };
  }
}
