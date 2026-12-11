import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/services/pip.dart';

class FakePipGateway implements PipGateway {
  FakePipGateway({this.available = true});
  final bool available;
  final List<String> calls = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> armAutoEnter() async => calls.add('arm');

  @override
  Future<void> disarm() async => calls.add('disarm');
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
}
