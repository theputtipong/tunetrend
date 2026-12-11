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
    expect(device.calls.sublist(device.calls.length - 2),
        ['keepOn:false', 'restore']);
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
    expect(device.calls.sublist(device.calls.length - 2),
        ['keepOn:false', 'restore']);
  });

  test('notifies listeners on lock and unlock', () async {
    var n = 0;
    controller.addListener(() => n++);
    await controller.lock();
    await controller.unlock();
    expect(n, 2);
  });
}
