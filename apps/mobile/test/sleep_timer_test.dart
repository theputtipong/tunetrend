import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/services/sleep_timer.dart';

class _Target implements SleepTimerTarget {
  final calls = <String>[];
  @override
  Future<void> setVolume(int v) async => calls.add('vol$v');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  void releasePocket() => calls.add('release');
}

void main() {
  late DateTime now;
  late SleepTimer timer;
  late _Target target;
  final t0 = DateTime(2026, 1, 1, 12);

  setUp(() {
    now = t0;
    timer = SleepTimer(clock: () => now);
    target = _Target();
    timer.attach(target);
  });

  tearDown(() => timer.cancel());

  Future<void> at(Duration d) async {
    now = t0.add(d);
    await timer.tick();
  }

  test(
    'fades over last 10 s then pauses, restores volume, releases pocket',
    () async {
      timer.start(const Duration(minutes: 15));
      await at(const Duration(minutes: 14, seconds: 49));
      expect(target.calls, isEmpty);
      for (var s = 50; s <= 59; s++) {
        await at(Duration(minutes: 14, seconds: s));
      }
      expect(target.calls, [for (var v = 90; v >= 0; v -= 10) 'vol$v']);
      await at(const Duration(minutes: 15));
      expect(target.calls.sublist(10), ['pause', 'vol100', 'release']);
      expect(timer.mode, SleepTimerMode.off);
    },
  );

  test('repeated tick in the same second does not repeat volume', () async {
    timer.start(const Duration(seconds: 30));
    await at(const Duration(seconds: 20));
    await at(const Duration(seconds: 20));
    expect(target.calls, ['vol90']);
  });

  test('cancel during fade restores volume without pausing', () async {
    timer.start(const Duration(minutes: 1));
    await at(const Duration(seconds: 55));
    target.calls.clear();
    timer.cancel();
    expect(target.calls, ['vol100']);
    expect(timer.mode, SleepTimerMode.off);
  });

  test('cancel without fade makes no calls', () {
    timer.start(const Duration(minutes: 1));
    timer.cancel();
    expect(target.calls, isEmpty);
  });

  test('restarting replaces the previous deadline', () async {
    timer.start(const Duration(minutes: 30));
    timer.start(const Duration(minutes: 15));
    await at(const Duration(minutes: 15));
    expect(target.calls, ['pause', 'vol100', 'release']);
    await at(const Duration(minutes: 30));
    expect(target.calls.length, 3);
  });

  test('detaching the last target cancels', () {
    timer.start(const Duration(minutes: 5));
    timer.detach(target);
    expect(timer.mode, SleepTimerMode.off);
  });

  test(
    'detaching a covering target keeps running and fires on the earlier',
    () async {
      final b = _Target();
      timer.attach(b);
      timer.start(const Duration(minutes: 5));
      timer.detach(b);
      expect(timer.mode, SleepTimerMode.minutes);
      await at(const Duration(minutes: 5));
      expect(target.calls, ['pause', 'vol100', 'release']);
      expect(b.calls, isEmpty);
    },
  );

  test('acts on the last attached target', () async {
    final b = _Target();
    timer.attach(b);
    timer.start(const Duration(minutes: 1));
    await at(const Duration(minutes: 1));
    expect(b.calls, ['pause', 'vol100', 'release']);
    expect(target.calls, ['pause', 'release']);
  });

  test('end of video mode and stopNow', () async {
    timer.startEndOfVideo();
    expect(timer.stopAtEnd, isTrue);
    expect(timer.mode, SleepTimerMode.endOfVideo);
    await timer.stopNow();
    expect(target.calls, ['pause', 'release']);
    expect(timer.mode, SleepTimerMode.off);
    expect(timer.stopAtEnd, isFalse);
  });

  test('stopNow during a fade still restores volume once', () async {
    timer.start(const Duration(minutes: 1));
    await at(const Duration(seconds: 55));
    target.calls.clear();
    await timer.stopNow();
    expect(target.calls, ['pause', 'vol100', 'release']);
  });

  test('remaining rounds up to whole minutes', () async {
    timer.start(const Duration(minutes: 30));
    now = t0.add(const Duration(minutes: 1, seconds: 59));
    expect(timer.remaining, const Duration(minutes: 28, seconds: 1));
    expect(timer.remainingMinutes, 29);
  });

  test('notifies on minute change and at 10 s left', () async {
    var n = 0;
    timer.addListener(() => n++);
    timer.start(const Duration(minutes: 2));
    final base = n;
    await at(const Duration(seconds: 30));
    expect(n, base);
    await at(const Duration(seconds: 61));
    expect(n, base + 1);
    await at(const Duration(seconds: 110));
    expect(n, base + 2);
  });

  test('start during a fade restores volume', () async {
    timer.start(const Duration(minutes: 1));
    await at(const Duration(seconds: 55));
    target.calls.clear();
    timer.start(const Duration(minutes: 5));
    expect(target.calls, ['vol100']);
  });

  test('startEndOfVideo during a fade restores volume', () async {
    timer.start(const Duration(minutes: 1));
    await at(const Duration(seconds: 55));
    target.calls.clear();
    timer.startEndOfVideo();
    expect(target.calls, ['vol100']);
    expect(timer.mode, SleepTimerMode.endOfVideo);
  });

  test('fire pauses and releases every attached target', () async {
    final b = _Target();
    timer.attach(b);
    timer.start(const Duration(minutes: 1));
    await at(const Duration(minutes: 1));
    expect(target.calls, ['pause', 'release']);
    expect(b.calls, ['pause', 'vol100', 'release']);
  });

  test('stopNow pauses and releases every attached target', () async {
    final b = _Target();
    timer.attach(b);
    timer.startEndOfVideo();
    await timer.stopNow();
    expect(target.calls, ['pause', 'release']);
    expect(b.calls, ['pause', 'release']);
  });

  test('remainingMinutes is null when not counting down', () {
    expect(timer.remainingMinutes, isNull);
    timer.startEndOfVideo();
    expect(timer.remainingMinutes, isNull);
  });

  test('a throwing pause still restores volume and releases pocket', () async {
    final bad = _ThrowingTarget();
    timer.attach(bad);
    timer.start(const Duration(minutes: 1));
    await at(const Duration(minutes: 1));
    expect(bad.calls, ['vol100', 'release']);
    expect(target.calls, ['pause', 'release']);
  });

  group('shouldContinueAutoplay', () {
    test('false when stopped by sleep', () {
      expect(
        shouldContinueAutoplay(stoppedBySleep: true, autoPlayChoice: true),
        isFalse,
      );
    });
    test('true only when user chose autoplay', () {
      expect(
        shouldContinueAutoplay(stoppedBySleep: false, autoPlayChoice: true),
        isTrue,
      );
      expect(
        shouldContinueAutoplay(stoppedBySleep: false, autoPlayChoice: false),
        isFalse,
      );
      expect(
        shouldContinueAutoplay(stoppedBySleep: false, autoPlayChoice: null),
        isFalse,
      );
    });
  });
}

class _ThrowingTarget extends _Target {
  @override
  Future<void> pause() async => throw StateError('boom');
}
