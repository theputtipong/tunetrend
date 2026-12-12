import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/services/pip.dart';

class FakePipGateway implements PipGateway {
  FakePipGateway({this.available = true, this.armResult = true});
  final bool available;
  bool armResult;
  final List<String> calls = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> armAutoEnter() async {
    calls.add('arm');
    return armResult;
  }

  @override
  Future<void> disarm() async => calls.add('disarm');

  @override
  Future<bool> isInPip() async => false;
}

void main() {
  group('shouldAutoEnterPip', () {
    test('true only when playing and on player screen', () {
      expect(
        shouldAutoEnterPip(isPlaying: true, isOnPlayerScreen: true),
        isTrue,
      );
      expect(
        shouldAutoEnterPip(isPlaying: true, isOnPlayerScreen: false),
        isFalse,
      );
      expect(
        shouldAutoEnterPip(isPlaying: false, isOnPlayerScreen: true),
        isFalse,
      );
      expect(
        shouldAutoEnterPip(isPlaying: false, isOnPlayerScreen: false),
        isFalse,
      );
    });
  });

  group('PipArmer', () {
    test('arms once when playing', () async {
      final g = FakePipGateway();
      final armer = PipArmer(g);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      expect(g.calls, ['arm']);
    });

    test('disarms when paused', () async {
      final g = FakePipGateway();
      final armer = PipArmer(g);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      await armer.update(isPlaying: false, isOnPlayerScreen: true);
      expect(g.calls, ['arm', 'disarm']);
    });

    test('does nothing when unavailable', () async {
      final g = FakePipGateway(available: false);
      final armer = PipArmer(g);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      await armer.update(isPlaying: false, isOnPlayerScreen: true);
      expect(g.calls, isEmpty);
    });

    test('stays unarmed when arm fails and retries on next update', () async {
      final g = FakePipGateway(armResult: false);
      final armer = PipArmer(g);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      g.armResult = true;
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      await armer.update(isPlaying: true, isOnPlayerScreen: true);
      expect(g.calls, ['arm', 'arm', 'arm']);
    });

    test('does not disarm when never armed', () async {
      final g = FakePipGateway();
      final armer = PipArmer(g);
      await armer.update(isPlaying: false, isOnPlayerScreen: false);
      expect(g.calls, isEmpty);
    });

    test('rapid updates apply in order and end in latest state', () async {
      final g = FakePipGateway();
      final armer = PipArmer(g);
      await Future.wait([
        armer.update(isPlaying: true, isOnPlayerScreen: true),
        armer.update(isPlaying: false, isOnPlayerScreen: true),
        armer.update(isPlaying: true, isOnPlayerScreen: true),
      ]);
      expect(g.calls, ['arm', 'disarm', 'arm']);
    });
  });

  group('FloatingPipGateway off Android', () {
    test('unavailable and no-ops', () async {
      final g = FloatingPipGateway(isAndroid: false);
      expect(await g.isAvailable(), isFalse);
      expect(await g.armAutoEnter(), isFalse);
      await g.disarm();
    });
  });

  group('shouldAutoFullScreen', () {
    test('only for phones outside PiP with a normal-sized window', () {
      bool f(bool tablet, bool pip, double side) => shouldAutoFullScreen(
        isTablet: tablet,
        isInPip: pip,
        shortestSide: side,
      );
      expect(f(true, false, 800), isFalse);
      expect(f(false, true, 390), isFalse);
      expect(f(false, false, 128), isFalse);
      expect(f(false, false, 390), isTrue);
    });
  });

  group('shouldPauseOnHide', () {
    test('pauses when hidden outside PiP, keeps playing inside PiP', () {
      expect(shouldPauseOnHide(isInPip: false), isTrue);
      expect(shouldPauseOnHide(isInPip: true), isFalse);
    });
  });

  group('FloatingPipGateway SDK branching', () {
    const channel = MethodChannel('tunetrend/pip_legacy');
    late List<String> calls;

    void mockSdk(int sdk, {bool inPip = false}) {
      calls = [];
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add('${call.method}:${call.arguments}');
            if (call.method == 'sdkInt') return sdk;
            if (call.method == 'isInPip') return inPip;
            return null;
          });
    }

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('sdk 24 is unavailable and does not arm', () async {
      mockSdk(24);
      final g = FloatingPipGateway(isAndroid: true, legacyChannel: channel);
      expect(await g.isAvailable(), isFalse);
      expect(await g.armAutoEnter(), isFalse);
      expect(calls.where((c) => c.startsWith('setAutoEnter')), isEmpty);
    });

    test('sdk 28 arms and disarms through the legacy channel', () async {
      mockSdk(28);
      final g = FloatingPipGateway(isAndroid: true, legacyChannel: channel);
      expect(await g.armAutoEnter(), isTrue);
      await g.disarm();
      expect(calls, contains('setAutoEnter:true'));
      expect(calls, contains('setAutoEnter:false'));
    });

    test('isInPip reads the legacy channel', () async {
      mockSdk(28, inPip: true);
      final g = FloatingPipGateway(isAndroid: true, legacyChannel: channel);
      expect(await g.isInPip(), isTrue);
    });
  });

  group('PipArmer shared native flag', () {
    test('reset lets a screen re-arm after another screen disarmed', () async {
      final g = _SharedFlagGateway();
      final a = PipArmer(g);
      final b = PipArmer(g);
      await a.update(isPlaying: true, isOnPlayerScreen: true);
      await b.update(isPlaying: true, isOnPlayerScreen: true);
      await b.update(isPlaying: false, isOnPlayerScreen: false); // B disposed
      expect(g.armed, isFalse);
      await a.update(isPlaying: true, isOnPlayerScreen: true);
      expect(g.armed, isFalse, reason: 'cached state skips the gateway');
      await a.reset();
      await a.update(isPlaying: true, isOnPlayerScreen: true);
      expect(g.armed, isTrue);
    });
  });
}

class _SharedFlagGateway implements PipGateway {
  bool armed = false;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> armAutoEnter() async => armed = true;

  @override
  Future<void> disarm() async => armed = false;

  @override
  Future<bool> isInPip() async => false;
}
