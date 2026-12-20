import 'dart:ui' as ui;

/// Holds at most two decoded sprite sheets. Widgets own a separate handle to
/// the shared pixels, so eviction cannot invalidate a frame being painted.
class PreviewCache {
  final _images = <String, ui.Image>{};
  final _pending = <String, Future<void>>{};
  int _generation = 0;

  ui.Image? acquire(String url) {
    final image = _images.remove(url);
    if (image == null) return null;
    _images[url] = image;
    return image.clone();
  }

  Future<void> load(String url, Future<ui.Image?> Function(String) fetch) {
    if (_images.containsKey(url)) return Future.value();
    final generation = _generation;
    return _pending.putIfAbsent(url, () async {
      try {
        final image = await fetch(url);
        if (image == null) return;
        if (generation != _generation) {
          image.dispose();
          return;
        }
        if (_images.length == 2) {
          _images.remove(_images.keys.first)!.dispose();
        }
        _images[url] = image;
      } finally {
        if (generation == _generation) _pending.remove(url);
      }
    });
  }

  void clear() {
    _generation++;
    _pending.clear();
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }
}
