import 'dart:async';

import 'package:PiliPlus/pages/video/play_url_request.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rapid taps join one query, reset cancels and admits the next', () async {
    final query = PlayUrlRequest();
    final one = Completer<void>();
    final two = Completer<void>();
    late CancelToken first;
    final old = query.run((token) {
      first = token;
      return one.future;
    });
    expect(query.run((_) => fail('duplicate')), same(old));
    query.invalidate();
    expect(first.isCancelled, isTrue);
    final next = query.run((_) => two.future);
    one.complete();
    await old;
    expect(query.pending, same(next));
    two.complete();
    await next;
    expect(query.pending, isNull);
    expect(query.token!.isCancelled, isFalse);
  });

  test('reload and disposal also invalidate late callbacks', () async {
    final query = PlayUrlRequest();
    final first = query.run((_) async {});
    final oldToken = query.token!;
    final next = query.run((_) async {}, replace: true);
    final newToken = query.token!;
    expect(oldToken.isCancelled, isTrue);
    await Future.wait([first, next]);
    query.invalidate();
    expect(newToken.isCancelled, isTrue);
    expect(query.token, isNull);
  });
}
