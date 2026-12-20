/// One speed request may outlive the gesture which started it. A release,
/// another speed selection or a source change supersedes all remaining steps.
class PlaybackRateChange {
  static const interval = Duration(milliseconds: 40);
  int _generation = 0;
  bool _changing = false;

  bool get changing => _changing;

  void cancel() {
    _generation++;
    _changing = false;
  }

  Future<bool> apply({
    required double from,
    required double target,
    required bool androidVideoHold,
    required Future<void> Function(double) write,
  }) async {
    final generation = ++_generation;
    _changing = true;
    try {
      // Limit the clock discontinuity when audio is already queued at 1x.
      // Only the final speed is published to the UI, media session and overlays.
      if (androidVideoHold && from == 1 && target == 3) {
        for (final speed in const [1.6, 2.3]) {
          final next = Future<void>.delayed(interval);
          try {
            await write(speed);
          } catch (_) {
            if (generation != _generation) return false;
            // An unsupported intermediate rate must not block the requested one.
            break;
          }
          if (generation != _generation) return false;
          await next;
          if (generation != _generation) return false;
        }
      }
      await write(target);
      return generation == _generation;
    } finally {
      if (generation == _generation) _changing = false;
    }
  }
}
