import 'dart:async';

import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/plugin/pl_player/models/scrub.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a horizontal drag retains the fractional start and tiny deltas', () {
    final offset = ScrubOffset(12940);
    for (var i = 0; i < 99; i++) {
      offset.advance(0.25, 20000);
    }
    expect(offset.advance(0.25, 20000), 12965);
    expect(offset.advance(56.8, 20000), 13022);
    expect(offset.advance(99999, 20000), 20000);
    expect(offset.advance(-1, 20000), 19999);
    expect(offset.advance(-99999, 20000), 0);
    expect(offset.advance(1, 0), 0);
  });

  testWidgets(
    'thumb and accessibility use milliseconds through the last second',
    (tester) async {
      final targets = <int>[];
      const color = Color(0xff000000);
      await tester.pumpWidget(
        Center(
          child: SizedBox(
            width: 400,
            height: 40,
            child: ProgressBar(
              progress: 0,
              total: 12,
              totalMilliseconds: () => 12900,
              onDragStart: (_) {},
              onSeek: targets.add,
              progressBarColor: color,
              baseBarColor: color,
              bufferedBarColor: color,
              thumbColor: color,
              thumbGlowColor: color,
            ),
          ),
        ),
      );
      final finder = find.byType(ProgressBar);
      tester.renderObject<RenderProgressBar>(finder)
        ..increaseAction()
        ..decreaseAction();
      expect(targets, [645, 0]);
      await tester.tapAt(tester.getTopRight(finder) + const Offset(-1, 20));
      await tester.pump();
      expect(targets.last, 12900);
    },
  );

  const first = Duration(milliseconds: 8300);
  const last = Duration(milliseconds: 9845);
  late List<Duration> sent;
  late ScrubQueue queue;
  setUp(() {
    sent = [];
    queue = ScrubQueue((target) {
      sent.add(target);
      return Future.value();
    });
  });

  testWidgets(
    'a single release is immediate and bursts keep the final target',
    (tester) async {
      queue.finish(first);
      expect(sent, [first]);
      for (var i = 1; i < 9; i++) {
        queue.finish(Duration(seconds: i));
      }
      queue.finish(last);
      await tester.pump(ScrubQueue.window - const Duration(milliseconds: 1));
      expect(sent, [first]);
      expect(queue.pending, last);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent, [first, last]);
      expect(queue.pending, isNull);
      await tester.pump(ScrubQueue.window);
    },
  );

  testWidgets(
    'each new release extends the quiet period without an intermediate seek',
    (tester) async {
      queue.finish(first);
      expect(queue.dragOrigin, first);
      for (var i = 1; i <= 9; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        final target = Duration(seconds: i);
        queue.finish(target);
        expect(queue.dragOrigin, target);
        expect(sent, [first]);
      }
      await tester.pump(ScrubQueue.window);
      expect(sent, [first, const Duration(seconds: 9)]);
      await tester.pump(ScrubQueue.window);
      expect(queue.dragOrigin, isNull);
    },
  );

  testWidgets('returning to the first target discards the queued jump', (
    tester,
  ) async {
    queue
      ..finish(first)
      ..finish(last)
      ..finish(first);
    await tester.pump(ScrubQueue.window);
    expect(sent, [first]);
  });

  testWidgets('hold the pending release during a new drag, resume on cancel', (
    tester,
  ) async {
    queue
      ..finish(first)
      ..finish(last)
      ..begin();
    await tester.pump(ScrubQueue.window);
    expect(sent, [first]);
    queue.finish(null);
    expect(sent, [first, last]);
    await tester.pump(ScrubQueue.window);
  });

  testWidgets('a pending command never races a slow native seek', (
    tester,
  ) async {
    final ack = Completer<void>();
    queue = ScrubQueue((target) {
      sent.add(target);
      return ack.future;
    })..finish(first);
    await tester.pump(ScrubQueue.window);
    queue
      ..finish(const Duration(seconds: 5))
      ..finish(last);
    expect(sent, [first]);
    ack.complete();
    await tester.pump();
    expect(sent, [first, last]);
    await tester.pump(ScrubQueue.window);
  });

  testWidgets(
    'switching sources drops old targets and ignores old completions',
    (tester) async {
      final oldAck = Completer<void>();
      final newAck = Completer<void>();
      queue =
          ScrubQueue((target) {
              sent.add(target);
              return sent.length == 1 ? oldAck.future : newAck.future;
            })
            ..finish(first)
            ..finish(last)
            ..reset()
            ..finish(Duration.zero);
      oldAck.complete();
      await tester.pump(ScrubQueue.window);
      expect(sent, [first, Duration.zero]);
      queue.finish(last);
      expect(sent, [first, Duration.zero]);
      newAck.complete();
      await tester.pump();
      expect(sent, [first, Duration.zero, last]);
      await tester.pump(ScrubQueue.window);
    },
  );
}
