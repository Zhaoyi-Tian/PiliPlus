import 'package:dio/dio.dart' show CancelToken;

/// One address lookup per video page. A reset invalidates both the active
/// request and any follow-up work (quality menu, player init, pending taps).
class PlayUrlRequest {
  CancelToken? _token;
  Future<void>? _pending;

  CancelToken? get token => _token;
  Future<void>? get pending => _pending;

  void invalidate() {
    _token?.cancel();
    _token = null;
    _pending = null;
  }

  Future<void> run(
    Future<void> Function(CancelToken token) load, {
    bool replace = false,
  }) {
    final pending = _pending;
    if (!replace && pending != null) return pending;
    invalidate();
    final token = _token = CancelToken();
    return _pending = Future<void>.sync(() => load(token)).whenComplete(() {
      if (identical(token, _token)) _pending = null;
    });
  }
}
