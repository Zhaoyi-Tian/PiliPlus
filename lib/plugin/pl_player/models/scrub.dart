import 'dart:async';

/// Keep sub-millisecond deltas across pointer events. Round only the target.
class ScrubOffset {
  ScrubOffset(int milliseconds) : _value = milliseconds.toDouble();

  double _value;

  int advance(num deltaMs, int totalMs) {
    _value = (_value + deltaMs).clamp(0, totalMs).toDouble();
    return _value.round();
  }
}

/// Only gesture releases enter this queue. A single seek starts immediately.
/// During a burst, keep one trailing target, even if the native command is
/// acknowledged long before the decoder resumes submitting frames.
class ScrubQueue {
  ScrubQueue(this._seek);

  final Future<void> Function(Duration) _seek;
  // A single release has zero added delay. During repeated releases wait
  // for one quiet interval, so a periodic timer cannot seek mid-burst.
  static const window = Duration(milliseconds: 90);
  Timer? _timer;
  int _generation = 0;
  bool _dragging = false;
  bool _busy = false;
  Duration? _pending;
  Duration? _sent;

  Duration? get pending => _pending;
  // The player can still be reporting the position before the last seek.
  Duration? get dragOrigin => _pending ?? _sent;

  void begin() {
    _dragging = true;
  }

  void finish(Duration? target) {
    _dragging = false;
    if (target != null) {
      _pending = _sent == target ? null : target;
      if (_timer != null) _restartWindow();
    }
    _flush();
  }

  void _flush() {
    if (_timer != null || _busy) return;
    _sent = null;
    final target = _pending;
    if (_dragging || target == null) return;
    _pending = null;
    _sent = target;
    _busy = true;
    final generation = _generation;
    _restartWindow();
    unawaited(
      _seek(target).whenComplete(() {
        if (generation == _generation) {
          _busy = false;
          _flush();
        }
      }),
    );
  }

  void _restartWindow() {
    _timer?.cancel();
    _timer = Timer(window, () {
      _timer = null;
      _flush();
    });
  }

  void reset() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _sent = null;
    _dragging = false;
    _busy = false;
  }
}
