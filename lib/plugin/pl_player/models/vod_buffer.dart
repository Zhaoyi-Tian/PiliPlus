/// mpv limits readahead by both media time and compressed packet bytes.
abstract final class VodBuffer {
  static const _mib = 1 << 20;
  static const defaultMiB = 4.0;

  static Map<String, String> options({
    required double speed,
    required double seconds,
    required double? manualMiB,
    int? videoBitsPerSecond,
    bool afterSeek = false,
  }) {
    final mediaSeconds = seconds * speed;
    final baseBytes = ((manualMiB ?? defaultMiB) * _mib).round();
    var ahead = baseBytes;
    if (manualMiB == null && speed > 1) {
      // Aim for five wall-clock seconds at the selected DASH bitrate, with
      // headroom for audio and packet overhead. Don't inflate seek history.
      final bytes = videoBitsPerSecond != null && videoBitsPerSecond > 0
          ? videoBitsPerSecond / 8 * speed * 5 * 1.1
          : baseBytes * speed;
      ahead = bytes.round().clamp(baseBytes, 32 * _mib);
    }
    var behind = baseBytes;
    if (afterSeek &&
        manualMiB == null &&
        videoBitsPerSecond != null &&
        videoBitsPerSecond > 0) {
      // Reserve nearby media for subsequent scrubs only. Keep initial
      // playback and manually configured byte limits unchanged.
      final nearby = (videoBitsPerSecond / 8 * 5.5).round();
      if (speed <= 1) ahead = nearby.clamp(baseBytes, 12 * _mib);
      behind = nearby.clamp(baseBytes, 8 * _mib);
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
