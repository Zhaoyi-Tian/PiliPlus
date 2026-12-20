import 'dart:async';

/// Keep only the latest sheet behind the in-flight download. Scrubbing over
/// several minutes must not queue every intermediate sprite ahead of playback.
class PreviewQueue {
  _Sheet? _active;
  _Sheet? _waiting;

  Future<void> load(String url, Future<void> Function() fetch) {
    final active = _active;
    if (active != null && active.url == url) {
      dropWaiting();
      return active.done.future;
    }
    final waiting = _waiting;
    if (waiting != null && waiting.url == url) return waiting.done.future;
    dropWaiting();
    final next = _Sheet(url, fetch);
    if (active == null) {
      unawaited(_run(next));
    } else {
      _waiting = next;
    }
    return next.done.future;
  }

  Future<void> _run(_Sheet item) async {
    _active = item;
    try {
      await item.fetch();
      item.done.complete();
    } catch (error, stack) {
      item.done.completeError(error, stack);
    } finally {
      if (identical(_active, item)) {
        _active = null;
        final next = _waiting;
        _waiting = null;
        if (next != null) unawaited(_run(next));
      }
    }
  }

  void dropWaiting() {
    _waiting?.done.complete();
    _waiting = null;
  }

  void reset() {
    dropWaiting();
    _active = null;
  }
}

class _Sheet {
  _Sheet(this.url, this.fetch);

  final String url;
  final Future<void> Function() fetch;
  final done = Completer<void>();
}
