import 'dart:io' show Platform;

import 'package:floating/floating.dart';
import 'package:flutter/services.dart' show PlatformException;

/// Auto-enter PiP only while a video is playing on the player screen.
bool shouldAutoEnterPip({
  required bool isPlaying,
  required bool isOnPlayerScreen,
}) => isPlaying && isOnPlayerScreen;

abstract class PipGateway {
  Future<bool> isAvailable();

  /// Enter PiP automatically when the user leaves the app.
  Future<void> armAutoEnter();

  Future<void> disarm();
}

/// Android-only PiP via the `floating` plugin. No-op on other platforms.
class FloatingPipGateway implements PipGateway {
  FloatingPipGateway({this._floating, bool? isAndroid})
    : _isAndroid = isAndroid ?? Platform.isAndroid;

  final bool _isAndroid;
  Floating? _floating;

  Floating get _f => _floating ??= Floating();

  @override
  Future<bool> isAvailable() async {
    if (!_isAndroid) return false;
    try {
      return await _f.isPipAvailable;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> armAutoEnter() async {
    if (!_isAndroid) return;
    try {
      await _f.enable(const OnLeavePiP(aspectRatio: Rational.landscape()));
    } on PlatformException {
      // OnLeavePiP needs Android 12+ (SDK 31); older versions: no auto-enter.
    }
  }

  @override
  Future<void> disarm() async {
    if (!_isAndroid) return;
    try {
      await _f.cancelOnLeavePiP();
    } on PlatformException {
      // Nothing to cancel.
    }
  }
}

/// Arms/disarms the gateway when the desired state changes. Calls are
/// serialized, and only the transition to a different state hits the gateway.
class PipArmer {
  PipArmer(this._gateway);

  final PipGateway _gateway;
  bool _armed = false;
  Future<void> _queue = Future.value();

  Future<void> update({
    required bool isPlaying,
    required bool isOnPlayerScreen,
  }) {
    final want = shouldAutoEnterPip(
      isPlaying: isPlaying,
      isOnPlayerScreen: isOnPlayerScreen,
    );
    final run = _queue.then((_) => _apply(want));
    _queue = run.catchError((_) {});
    return run;
  }

  Future<void> _apply(bool want) async {
    if (want == _armed) return;
    if (!await _gateway.isAvailable()) return;
    if (want) {
      await _gateway.armAutoEnter();
    } else {
      await _gateway.disarm();
    }
    _armed = want;
  }
}
