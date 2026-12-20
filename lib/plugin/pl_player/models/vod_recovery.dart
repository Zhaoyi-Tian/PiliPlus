import 'dart:async';

/// A slow connection can keep returning bytes without reporting an error.
/// Arm only after playback has advanced, never on an initial seek or load.
class VodRecovery {
  Timer? _timer;
  bool _transportError = false;
  bool _used = false;
  Duration? _firstPosition;
  bool _advanced = false;

  void reset() {
    interrupt();
    _used = false;
  }

  void interrupt() {
    cancel();
    _firstPosition = null;
    _advanced = false;
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void progress(Duration position) {
    if (_used || _advanced) return;
    final start = _firstPosition ??= position;
    if (position - start >= const Duration(milliseconds: 150)) {
      _advanced = true;
    }
  }

  void schedule({
    required bool transportError,
    required bool alternate,
    required bool Function() stillStalled,
    required Future<void> Function() reopen,
  }) {
    if (_used || (!transportError && (!alternate || !_advanced))) return;
    if (_timer != null) {
      // An explicit error can shorten the grace period for a slow stream.
      if (!transportError || _transportError) return;
      cancel();
    }
    _transportError = transportError;
    final delay = transportError && alternate
        ? const Duration(milliseconds: 900)
        : const Duration(seconds: 3);
    _timer = Timer(delay, () {
      _timer = null;
      if (!stillStalled()) return;
      _used = true;
      unawaited(reopen());
    });
  }
}
