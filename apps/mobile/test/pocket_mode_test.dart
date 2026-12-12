import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/services/pocket_mode.dart';

class FakePocketModeDevice implements PocketModeDevice {
  final calls = <String>[];

  @override
  Future<void> keepScreenOn(bool on) async => calls.add('keepOn:$on');

  @override
  Future<void> dimToMinimum() async => calls.add('dim');

  @override
  Future<void> restoreBrightness() async => calls.add('restore');
}

void main() {
  late FakePocketModeDevice device;
  late PocketModeController controller;

  setUp(() {
    device = FakePocketModeDevice();
    controller = PocketModeController(device);
  });

  test('lock calls keepScreenOn(true) then dimToMinimum', () async {
    await controller.lock();
    expect(device.calls, ['keepOn:true', 'dim']);
    expect(controller.isLocked, true);
  });

  test('unlock restores', () async {
    await controller.lock();
    await controller.unlock();
    expect(device.calls.sublist(device.calls.length - 2), [
      'restore',
      'keepOn:false',
    ]);
    expect(controller.isLocked, false);
  });

  test('lock twice calls device once', () async {
    await controller.lock();
    await controller.lock();
    expect(device.calls.where((c) => c == 'dim').length, 1);
  });

  test('unlock when not locked does nothing', () async {
    await controller.unlock();
    expect(device.calls, isEmpty);
  });

  test('dispose restores device', () async {
    await controller.lock();
    controller.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(device.calls.sublist(device.calls.length - 2), [
      'restore',
      'keepOn:false',
    ]);
  });

  test('notifies listeners on lock and unlock', () async {
    var n = 0;
    controller.addListener(() => n++);
    await controller.lock();
    await controller.unlock();
    expect(n, 2);
  });

  test('dispose when not locked does nothing', () async {
    controller.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(device.calls, isEmpty);
  });

  test('unlock during pending lock leaves device restored, no dim', () async {
    final d = _SlowDevice();
    final c = PocketModeController(d);
    final locking = c.lock();
    final unlocking = c.unlock();
    d.keepOnCompleters[0].complete();
    await locking;
    d.restoreCompleter.complete();
    await Future<void>.delayed(Duration.zero);
    d.keepOnCompleters[1].complete();
    await unlocking;
    expect(c.isLocked, false);
    expect(d.calls, ['keepOn:true', 'restore', 'keepOn:false']);
  });

  test('dispose during pending lock does not dim afterwards', () async {
    final d = _SlowDevice();
    final c = PocketModeController(d);
    final locking = c.lock();
    c.dispose();
    d.keepOnCompleters[0].complete();
    await locking;
    expect(d.calls.contains('dim'), false);
    expect(d.calls.last, anyOf('keepOn:false', 'restore'));
  });

  test('device errors are swallowed; lock still tries to dim', () async {
    final t = _ThrowingDevice();
    final c = PocketModeController(t);
    await c.lock();
    expect(c.isLocked, true);
    expect(t.calls, ['keepOn:true', 'dim']);
    await c.unlock();
    c.dispose();
    expect(t.calls, ['keepOn:true', 'dim', 'restore', 'keepOn:false']);
  });
}

class _SlowDevice implements PocketModeDevice {
  final calls = <String>[];
  final keepOnCompleters = <Completer<void>>[];
  final restoreCompleter = Completer<void>();

  @override
  Future<void> keepScreenOn(bool on) {
    calls.add('keepOn:$on');
    final c = Completer<void>();
    keepOnCompleters.add(c);
    return c.future;
  }

  @override
  Future<void> dimToMinimum() async => calls.add('dim');

  @override
  Future<void> restoreBrightness() {
    calls.add('restore');
    return restoreCompleter.future;
  }
}

class _ThrowingDevice implements PocketModeDevice {
  final calls = <String>[];

  @override
  Future<void> keepScreenOn(bool on) async {
    calls.add('keepOn:$on');
    throw Exception('boom');
  }

  @override
  Future<void> dimToMinimum() async {
    calls.add('dim');
    throw Exception('boom');
  }

  @override
  Future<void> restoreBrightness() async {
    calls.add('restore');
    throw Exception('boom');
  }
}
