import 'dart:async';

import 'package:flutter/foundation.dart';

enum SleepTimerMode { off, minutes, endOfVideo }

/// Whether the player may auto-advance to the next song.
bool shouldContinueAutoplay({
  required bool stoppedBySleep,
  required bool? autoPlayChoice,
}) => !stoppedBySleep && autoPlayChoice == true;

/// A player the sleep timer can fade out and stop.
abstract class SleepTimerTarget {
  Future<void> setVolume(int v);
  Future<void> pause();
  void releasePocket();
}

/// App-level sleep timer. Players attach/detach themselves; the timer acts on
/// the most recently attached one (the screen on top).
class SleepTimer extends ChangeNotifier {
  SleepTimer({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static final instance = SleepTimer();

  final DateTime Function() _clock;
  final List<SleepTimerTarget> _targets = [];
  SleepTimerMode _mode = SleepTimerMode.off;
  DateTime? _deadline;
  Timer? _ticker;
  int? _lastFadeSecond;
  bool _fading = false;
  int _lastNotifiedMinute = -1;
  bool _notifiedTenSeconds = false;
  int? _activeMinutes;

  SleepTimerMode get mode => _mode;

  /// Minutes originally requested by [start]; null unless in minutes mode.
  int? get activeMinutes => _activeMinutes;
  bool get stopAtEnd => _mode == SleepTimerMode.endOfVideo;

  Duration? get remaining {
    final d = _deadline;
    if (_mode != SleepTimerMode.minutes || d == null) return null;
    final left = d.difference(_clock());
    return left.isNegative ? Duration.zero : left;
  }

  /// Whole minutes left, rounded up (28m01s -> 29); null unless counting down.
  int? get remainingMinutes {
    final r = remaining;
    return r == null ? null : (r.inSeconds / 60).ceil();
  }

  SleepTimerTarget? get _target => _targets.isEmpty ? null : _targets.last;

  void start(Duration d) {
    _restoreVolumeIfFading();
    _reset();
    _mode = SleepTimerMode.minutes;
    _activeMinutes = d.inMinutes;
    _deadline = _clock().add(d);
    _lastNotifiedMinute = _wholeMinutesLeft(d);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
  }

  void startEndOfVideo() {
    _restoreVolumeIfFading();
    _reset();
    _mode = SleepTimerMode.endOfVideo;
    notifyListeners();
  }

  void cancel() {
    final wasFading = _fading;
    final target = _target;
    final wasActive = _mode != SleepTimerMode.off;
    _reset();
    if (wasFading) target?.setVolume(100);
    if (wasActive) notifyListeners();
  }

  void attach(SleepTimerTarget t) => _targets.add(t);

  void detach(SleepTimerTarget t) {
    _targets.remove(t);
    if (_targets.isEmpty) cancel();
  }

  Future<void> stopNow() async {
    final wasFading = _fading;
    await _finish(restoreVolume: wasFading);
  }

  /// Pauses and releases every attached target (nothing may keep playing);
  /// restores volume only on the target that was faded (the last attached).
  Future<void> _finish({required bool restoreVolume}) async {
    final targets = List<SleepTimerTarget>.of(_targets);
    final faded = _target;
    _reset();
    notifyListeners();
    try {
      for (final t in targets) {
        try {
          await t.pause();
        } catch (e) {
          debugPrint('SleepTimer: pause failed: $e');
        }
      }
      if (restoreVolume) await faded?.setVolume(100);
    } finally {
      for (final t in targets) {
        t.releasePocket();
      }
    }
  }

  void _restoreVolumeIfFading() {
    if (_fading) _target?.setVolume(100);
  }

  @visibleForTesting
  Future<void> tick() async {
    final deadline = _deadline;
    if (_mode != SleepTimerMode.minutes || deadline == null) return;
    final left = deadline.difference(_clock());
    final seconds = (left.inMilliseconds / 1000).ceil();
    if (seconds <= 0) {
      await _finish(restoreVolume: true);
      return;
    }
    if (seconds <= 10) {
      if (!_notifiedTenSeconds) {
        _notifiedTenSeconds = true;
        notifyListeners();
      }
      if (_lastFadeSecond != seconds) {
        _lastFadeSecond = seconds;
        _fading = true;
        await _target?.setVolume((seconds - 1) * 10);
      }
      return;
    }
    final minute = _wholeMinutesLeft(left);
    if (minute != _lastNotifiedMinute) {
      _lastNotifiedMinute = minute;
      notifyListeners();
    }
  }

  int _wholeMinutesLeft(Duration d) => (d.inSeconds / 60).ceil();

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _deadline = null;
    _mode = SleepTimerMode.off;
    _lastFadeSecond = null;
    _fading = false;
    _lastNotifiedMinute = -1;
    _notifiedTenSeconds = false;
    _activeMinutes = null;
  }
}
