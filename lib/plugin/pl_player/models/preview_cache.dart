import 'dart:ui' as ui;

import 'package:PiliPlus/plugin/pl_player/models/preview_queue.dart';

/// Holds at most two decoded sprite sheets. Widgets own a separate handle to
/// the shared pixels, so eviction cannot invalidate a frame being painted.
class PreviewCache {
  final _images = <String, ui.Image>{};
  final _queue = PreviewQueue();
  int _generation = 0;

  ui.Image? acquire(String url) {
    final image = _images.remove(url);
    if (image == null) return null;
    _images[url] = image;
    return image.clone();
  }

  Future<void> load(String url, Future<ui.Image?> Function(String) fetch) {
    if (_images.containsKey(url)) {
      dropWaiting();
      return Future.value();
    }
    final generation = _generation;
    return _queue.load(url, () async {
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
    });
  }

  void dropWaiting() => _queue.dropWaiting();

  void clear() {
    _generation++;
    _queue.reset();
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }
}
