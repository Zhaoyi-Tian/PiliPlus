import 'package:PiliPlus/utils/image_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const url = 'https://i2.hdslb.com/bfs/archive/demo.jpg';
  test('rounds up to a reusable physical size without shrinking originals', () {
    expect(ImageUtils.cardCover(url, 519, 10), '$url@576w.webp');
    expect(ImageUtils.cardCover(url, 576, 80), '$url@576w.webp');
    expect(ImageUtils.cardCover(url, 577, 80), '$url@672w.webp');
    expect(ImageUtils.cardCover(url, 519, 100), url);
    expect(ImageUtils.cardCover(url, null, 80), url);
    expect(ImageUtils.cardCover(url, 1600, 80), url);
  });

  test('only resizes bare archive covers on the image CDN', () {
    for (final other in [
      null,
      '$url?token=unchanged',
      '$url@480w.webp',
      'https://example.com/bfs/archive/demo.jpg',
      'https://i0.hdslb.com/bfs/face/demo.jpg',
    ]) {
      expect(ImageUtils.cardCover(other, 512, 10), other);
    }
  });
}
