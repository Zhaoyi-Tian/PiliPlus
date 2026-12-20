import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/models/playback_rate_change.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const step = PlaybackRateChange.interval;
  late PlaybackRateChange change;
  late List<double> rates;
  setUp(() {
    change = PlaybackRateChange();
    rates = [];
  });

  Future<bool> apply({
    double from = 1,
    double target = 3,
    bool hold = true,
    Future<void> Function(double)? write,
  }) => change.apply(
    from: from,
    target: target,
    androidVideoHold: hold,
    write:
        write ??
        (speed) {
          rates.add(speed);
          return Future.value();
        },
  );

  testWidgets('one hold starts immediately and stays at 3x', (tester) async {
    final result = apply();
    expect(rates, [1.6]);
    expect(change.changing, isTrue);
    await tester.pump(step);
    expect(rates, [1.6, 2.3]);
    await tester.pump(step);
    expect(await result, isTrue);
    expect(change.changing, isFalse);
    await tester.pump(const Duration(minutes: 3));
    expect(rates, [1.6, 2.3, 3.0]);
  });

  testWidgets('releasing before either step never reactivates the hold', (
    tester,
  ) async {
    for (final delay in [10, 60]) {
      rates.clear();
      final first = apply();
      await tester.pump(Duration(milliseconds: delay));
      final restore = apply(from: 3, target: 1, hold: false);
      await tester.pump(step * 2);
      expect(await first, isFalse);
      expect(await restore, isTrue);
      expect(rates, [1.6, if (delay >= 40) 2.3, 1.0]);
    }
  });

  testWidgets('a menu selection supersedes a pending speed change', (
    tester,
  ) async {
    final first = apply();
    await tester.pump(step);
    final menu = apply(target: 1.25, hold: false);
    await tester.pump(step * 2);
    expect(await first, isFalse);
    expect(await menu, isTrue);
    expect(rates, [1.6, 2.3, 1.25]);
  });

  testWidgets('a new source invalidates a slow native completion', (
    tester,
  ) async {
    final ack = Completer<void>();
    final first = apply(
      write: (speed) {
        rates.add(speed);
        return ack.future;
      },
    );
    await tester.pump(step * 3);
    expect(rates, [1.6]);
    change.cancel();
    expect(change.changing, isFalse);
    final next = apply();
    ack.complete();
    await tester.pump();
    expect(await first, isFalse);
    expect(change.changing, isTrue);
    await tester.pump(step * 2);
    expect(await next, isTrue);
    expect(rates, [1.6, 1.6, 2.3, 3.0]);
  });

  testWidgets('disposal between steps prevents delayed writes', (tester) async {
    final result = apply();
    await tester.pump(step);
    change.cancel();
    await tester.pump(step);
    expect(await result, isFalse);
    expect(rates, [1.6, 2.3]);
  });

  testWidgets('a rejected intermediate rate falls back to the target', (
    tester,
  ) async {
    final result = apply(
      write: (speed) {
        rates.add(speed);
        if (speed == 1.6) return Future.error(UnsupportedError('rate'));
        return Future.value();
      },
    );
    await tester.pump(step);
    expect(await result, isTrue);
    expect(rates, [1.6, 3.0]);
  });

  test('other speeds and non-hold callers issue one command', () async {
    expect(await apply(hold: false), isTrue);
    expect(await apply(from: 1.5), isTrue);
    expect(await apply(target: 2), isTrue);
    expect(await apply(target: 4), isTrue);
    expect(rates, [3.0, 3.0, 2.0, 4.0]);
  });
}
