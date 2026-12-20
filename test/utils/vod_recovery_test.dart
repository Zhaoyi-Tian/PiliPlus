import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/models/vod_recovery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late VodRecovery recovery;
  late int attempts;
  late bool stalled;

  setUp(() {
    recovery = VodRecovery();
    attempts = 0;
    stalled = true;
  });

  void schedule({
    bool error = false,
    bool alternate = true,
    Future<bool> Function()? probe,
  }) {
    recovery.schedule(
      transportError: error,
      alternate: alternate,
      checkAlternate: probe,
      stillStalled: () => stalled,
      reopen: () {
        attempts++;
        return Future.value();
      },
    );
  }

  void play() {
    recovery
      ..progress(const Duration(seconds: 178))
      ..progress(const Duration(seconds: 179));
  }

  testWidgets('slow reads must follow playback and have a mirror', (
    tester,
  ) async {
    recovery.progress(const Duration(seconds: 178));
    schedule();
    await tester.pump(const Duration(seconds: 8));
    play();
    schedule(alternate: false);
    await tester.pump(const Duration(seconds: 8));
    expect(attempts, 0);
  });

  testWidgets('a persistent stall retries once per open', (tester) async {
    play();
    schedule();
    await tester.pump(const Duration(milliseconds: 2999));
    expect(attempts, 0);
    schedule();
    await tester.pump(const Duration(milliseconds: 1));
    expect(attempts, 1);
    schedule(error: true);
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 1);
    recovery.reset();
    schedule();
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 1);
    play();
    schedule();
    await tester.pump(const Duration(seconds: 3));
    expect(attempts, 2);
  });

  testWidgets('a seek or pause disarms the watchdog', (tester) async {
    play();
    schedule();
    recovery.interrupt();
    schedule();
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 0);
  });

  testWidgets('a resumed stream keeps its retry for a later stall', (
    tester,
  ) async {
    play();
    schedule();
    recovery.cancel();
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 0);
    schedule();
    stalled = false;
    await tester.pump(const Duration(seconds: 4));
    expect(attempts, 0);
    stalled = true;
    schedule();
    await tester.pump(const Duration(seconds: 3));
    expect(attempts, 1);
  });

  testWidgets('a slow mirror keeps the original and limits probing', (
    tester,
  ) async {
    play();
    var probes = 0;
    Future<bool> slow() {
      probes++;
      return Future.value(false);
    }

    schedule(probe: slow);
    await tester.pump(const Duration(seconds: 4));
    schedule(probe: slow);
    await tester.pump(const Duration(seconds: 4));
    expect(probes, 1);
    expect(attempts, 0);
    schedule(error: true);
    await tester.pump(const Duration(seconds: 1));
    expect(attempts, 1);
  });

  testWidgets('a second stall may probe again after a late result', (
    tester,
  ) async {
    play();
    final lateResult = Completer<bool>();
    schedule(probe: () => lateResult.future);
    await tester.pump(const Duration(seconds: 3));
    recovery.cancel();
    lateResult.complete(true);
    await tester.pump();
    expect(attempts, 0);
    schedule(probe: () => Future.value(true));
    await tester.pump(const Duration(seconds: 3));
    expect(attempts, 1);
  });

  testWidgets('failed probes are capped at two per video', (tester) async {
    play();
    var probes = 0;
    for (var i = 0; i < 4; i++) {
      schedule(
        probe: () {
          probes++;
          return Future.value(false);
        },
      );
      await tester.pump(const Duration(seconds: 3));
      recovery.cancel();
    }
    expect(probes, 2);
    expect(attempts, 0);
  });

  testWidgets('only a still-stalled player uses a responsive mirror', (
    tester,
  ) async {
    play();
    final response = Completer<bool>();
    schedule(probe: () => response.future);
    await tester.pump(const Duration(seconds: 3));
    expect(attempts, 0);
    stalled = false;
    response.complete(true);
    await tester.pump();
    expect(attempts, 0);
    stalled = true;
    recovery.reset();
    play();
    schedule(probe: () => Future.value(true));
    await tester.pump(const Duration(seconds: 3));
    expect(attempts, 1);
  });

  testWidgets('late probes are ignored after a new open or cancellation', (
    tester,
  ) async {
    for (final stop in [recovery.reset, recovery.interrupt, recovery.cancel]) {
      recovery.reset();
      play();
      final response = Completer<bool>();
      schedule(probe: () => response.future);
      await tester.pump(const Duration(seconds: 3));
      stop();
      response.complete(true);
      await tester.pump();
      expect(attempts, 0);
    }
  });

  testWidgets('an explicit error with a mirror acts sooner', (tester) async {
    play();
    schedule();
    schedule(error: true);
    await tester.pump(const Duration(milliseconds: 899));
    expect(attempts, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(attempts, 1);
  });

  testWidgets('a failed connection without a mirror waits three seconds', (
    tester,
  ) async {
    schedule(error: true, alternate: false);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(attempts, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(attempts, 1);
  });
}
