import 'dart:io' show Platform;

import 'package:floating/floating.dart';
import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;

/// Auto-enter PiP only while a video is playing on the player screen.
bool shouldAutoEnterPip({
  required bool isPlaying,
  required bool isOnPlayerScreen,
}) => isPlaying && isOnPlayerScreen;

/// Audio must not keep playing while the app is hidden without a floating
/// picture; pause whenever the app is hidden and not in PiP.
bool shouldPauseOnHide({required bool isInPip}) => !isInPip;

/// Auto-fullscreen on landscape must not fire for tablets, in PiP, or in a
/// tiny window: it would pause the video.
bool shouldAutoFullScreen({
  required bool isTablet,
  required bool isInPip,
  required double shortestSide,
}) => !isTablet && !isInPip && shortestSide >= 300;

abstract class PipGateway {
  Future<bool> isAvailable();

  /// Enter PiP automatically when the user leaves the app.
  /// Returns true only if auto-enter is actually armed.
  Future<bool> armAutoEnter();

  Future<void> disarm();

  /// Whether the activity is currently showing in picture-in-picture.
  Future<bool> isInPip();
}

/// Android-only PiP. SDK 31+ uses the `floating` plugin (OnLeavePiP);
/// SDK 26-30 uses MainActivity.onUserLeaveHint via a small method channel.
/// No-op on other platforms.
class FloatingPipGateway implements PipGateway {
  FloatingPipGateway({
    this._floating,
    bool? isAndroid,
    MethodChannel? legacyChannel,
  }) : _isAndroid = isAndroid ?? Platform.isAndroid,
       _legacy = legacyChannel ?? const MethodChannel('tunetrend/pip_legacy');

  final bool _isAndroid;
  final MethodChannel _legacy;
  Floating? _floating;
  int? _sdk;

  Floating get _f => _floating ??= Floating();

  Future<int> _sdkInt() async =>
      _sdk ??= await _legacy.invokeMethod<int>('sdkInt') ?? 0;

  @override
  Future<bool> isAvailable() async {
    if (!_isAndroid) return false;
    try {
      if (await _sdkInt() < 26) return false;
      return await _f.isPipAvailable;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> armAutoEnter() async {
    if (!_isAndroid) return false;
    try {
      final sdk = await _sdkInt();
      if (sdk >= 31) {
        await _f.enable(const OnLeavePiP(aspectRatio: Rational.landscape()));
        return true;
      }
      if (sdk >= 26) {
        await _legacy.invokeMethod<void>('setAutoEnter', true);
        return true;
      }
    } on PlatformException {
      // fall through: not armed
    }
    return false;
  }

  @override
  Future<bool> isInPip() async {
    if (!_isAndroid) return false;
    try {
      return await _legacy.invokeMethod<bool>('isInPip') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> disarm() async {
    if (!_isAndroid) return;
    try {
      final sdk = await _sdkInt();
      if (sdk >= 31) {
        await _f.cancelOnLeavePiP();
      } else if (sdk >= 26) {
        await _legacy.invokeMethod<void>('setAutoEnter', false);
      }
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

  /// Forget the cached state so the next [update] re-applies it to the
  /// gateway (another screen may have changed the shared native flag).
  Future<void> reset() {
    final run = _queue.then((_) {
      _armed = false;
    });
    _queue = run.catchError((_) {});
    return run;
  }

  Future<void> _apply(bool want) async {
    if (want == _armed) return;
    if (!await _gateway.isAvailable()) return;
    if (want) {
      _armed = await _gateway.armAutoEnter();
    } else {
      await _gateway.disarm();
      _armed = false;
    }
  }
}
