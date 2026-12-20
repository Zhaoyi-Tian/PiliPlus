import 'dart:io';

/// Read one bounded range from an API-supplied alternate while the original
/// stream is still open. Never follow redirects, send cookies or log the URL.
abstract final class VodProbe {
  static const bytes = 128 * 1024;
  static const deadline = Duration(milliseconds: 800);

  static Future<bool> check({
    required Uri uri,
    required String userAgent,
    required String referer,
    required double bytesPerSecond,
  }) async {
    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = deadline
      ..userAgent = userAgent;
    Future<bool> read() async {
      final request = await client.getUrl(uri);
      request
        ..followRedirects = false
        ..persistentConnection = false
        ..headers.set(HttpHeaders.refererHeader, referer)
        ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity')
        ..headers.set(HttpHeaders.rangeHeader, 'bytes=0-${bytes - 1}');
      final response = await request.close();
      final timer = Stopwatch()..start();
      if (response.statusCode != HttpStatus.partialContent ||
          response.contentLength != bytes ||
          response.headers
                  .value(HttpHeaders.contentRangeHeader)
                  ?.startsWith('bytes 0-${bytes - 1}/') !=
              true) {
        return false;
      }
      var received = 0;
      await for (final chunk in response) {
        received += chunk.length;
        if (received > bytes) return false;
      }
      final seconds = timer.elapsedMicroseconds / 1000000;
      return received == bytes && bytes >= bytesPerSecond * seconds;
    }

    try {
      return await read().timeout(deadline, onTimeout: () => false);
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
