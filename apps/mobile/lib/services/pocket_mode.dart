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
    await _safe(() => _device.keepScreenOn(true));
    if (!_locked) return;
    await _safe(_device.dimToMinimum);
  }

  Future<void> unlock() async {
    if (!_locked) return;
    _locked = false;
    notifyListeners();
    await _release();
  }

  Future<void> _release() async {
    // Order matters: screen_brightness's reset re-applies a copy of the window
    // attributes taken while KEEP_SCREEN_ON was set, so clearing the wakelock
    // first leaves the flag stuck on. Reset brightness first, then release.
    await _safe(_device.restoreBrightness);
    await _safe(() => _device.keepScreenOn(false));
  }

  Future<void> _safe(Future<void> Function() call) async {
    try {
      await call();
    } catch (e) {
      debugPrint('PocketMode device error: $e');
    }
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
