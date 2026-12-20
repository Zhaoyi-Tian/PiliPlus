import 'dart:async';

/// A slow connection can keep returning bytes without reporting an error.
/// Arm only after playback has advanced, never on an initial seek or load.
class VodRecovery {
  Timer? _timer;
  bool _transportError = false;
  bool _used = false;
  // At most one check per stall and two per open. The primary may have
  // recovered while the first probe was still in flight.
  bool _probed = false;
  int _checks = 0;
  int _epoch = 0;
  Duration? _firstPosition;
  bool _advanced = false;

  void reset() {
    interrupt();
    _used = false;
    _checks = 0;
  }

  void interrupt() {
    cancel();
    _firstPosition = null;
    _advanced = false;
  }

  void cancel() {
    _epoch++;
    _probed = false;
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
    Future<bool> Function()? checkAlternate,
    required Future<void> Function() reopen,
  }) {
    if (_used ||
        (!transportError &&
            (_probed || _checks >= 2 || !alternate || !_advanced))) {
      return;
    }
    if (_timer != null) {
      // An explicit error can shorten the grace period for a slow stream.
      if (!transportError || _transportError) return;
      cancel();
    }
    _transportError = transportError;
    final delay = transportError && alternate
        ? const Duration(milliseconds: 900)
        : const Duration(seconds: 3);
    final epoch = ++_epoch;
    _timer = Timer(delay, () async {
      _timer = null;
      if (!stillStalled()) return;
      if (!transportError && checkAlternate != null) {
        _probed = true;
        _checks++;
        // A pause, seek, recovered primary, explicit error or a different
        // video invalidates even a successful in-flight probe.
        if (!await checkAlternate() || _epoch != epoch || !stillStalled()) {
          return;
        }
      }
      _used = true;
      unawaited(reopen());
    });
  }
}
