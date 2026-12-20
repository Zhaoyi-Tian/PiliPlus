import 'dart:async';
import 'dart:ui' as ui;

import 'package:PiliPlus/models_new/video/video_shot/data.dart';
import 'package:PiliPlus/plugin/pl_player/models/preview_cache.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _image(String _) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(2, 2);
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('timestamp lookup preserves leading entries and duplicates', () {
    final data = VideoShotData(
      imgXLen: 10,
      imgYLen: 10,
      imgXSize: 160,
      imgYSize: 90,
      image: [],
      index: [0, 0, 4, 6, 6, 12],
    );
    for (var t = -1; t <= 15; t++) {
      final previous = data.index.where((value) => value <= t).length - 2;
      expect(data.frameAt(t), previous < 0 ? 0 : previous);
    }
  });

  test('LRU releases sheets but a visible image has its own handle', () async {
    final cache = PreviewCache();
    await cache.load('a', _image);
    await cache.load('b', _image);
    final visible = cache.acquire('a')!;
    await cache.load('c', _image);
    expect(cache.acquire('b'), isNull);
    cache.clear();
    expect(visible.debugDisposed, isFalse);
    visible.dispose();
  });

  test('fast scrub fetches only the running and latest sheets', () async {
    final cache = PreviewCache();
    final pending = Completer<ui.Image>();
    final first = cache.load('a', (_) => pending.future);
    final skipped = cache.load('b', (_) => fail('outdated'));
    final last = cache.load('c', _image);
    await skipped;
    expect(cache.load('c', (_) => fail('duplicate')), same(last));
    pending.complete(await _image('a'));
    await Future.wait([first, last]);
    final image = cache.acquire('c')!;
    expect(cache.acquire('b'), isNull);
    image.dispose();
    cache.clear();
  });

  test('release discards waiting preview work', () async {
    final cache = PreviewCache();
    final pending = Completer<ui.Image?>();
    final first = cache.load('a', (_) => pending.future);
    final skipped = cache.load('b', (_) => fail('late preview'));
    cache.dropWaiting();
    pending.complete(null);
    await Future.wait([first, skipped]);
    cache.clear();
  });

  test('clear during a load discards only the old generation', () async {
    final cache = PreviewCache();
    final request = Completer<ui.Image>();
    final old = cache.load('a', (_) => request.future);
    expect(cache.load('a', (_) => fail('duplicate')), same(old));
    cache.clear();
    await cache.load('a', _image);
    final lateImage = await _image('a');
    request.complete(lateImage);
    await old;
    expect(lateImage.debugDisposed, isTrue);
    final current = cache.acquire('a')!;
    expect(current.debugDisposed, isFalse);
    current.dispose();
    cache.clear();
  });
}
