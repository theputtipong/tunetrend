import 'package:flutter/foundation.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

abstract class PocketModeDevice {
  Future<void> keepScreenOn(bool on);
  Future<void> dimToMinimum();
  Future<void> restoreBrightness();
}

class PluginPocketModeDevice implements PocketModeDevice {
  @override
  Future<void> keepScreenOn(bool on) =>
      on ? WakelockPlus.enable() : WakelockPlus.disable();

  @override
  Future<void> dimToMinimum() =>
      ScreenBrightness().setApplicationScreenBrightness(0.0);

  @override
  Future<void> restoreBrightness() =>
      ScreenBrightness().resetApplicationScreenBrightness();
}

class PocketModeController extends ChangeNotifier {
  PocketModeController(this._device);

  final PocketModeDevice _device;
  bool _locked = false;

  bool get isLocked => _locked;

  Future<void> lock() async {
    if (_locked) return;
    _locked = true;
    notifyListeners();
    await _device.keepScreenOn(true);
    await _device.dimToMinimum();
  }

  Future<void> unlock() async {
    if (!_locked) return;
    _locked = false;
    notifyListeners();
    await _release();
  }

  Future<void> _release() async {
    await _device.keepScreenOn(false);
    await _device.restoreBrightness();
  }

  @override
  void dispose() {
    if (_locked) {
      _locked = false;
      _release();
    }
    super.dispose();
  }
}
