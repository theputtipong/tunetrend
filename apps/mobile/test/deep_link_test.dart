import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tunetrend_mobile/constants/tabs.dart';
import 'package:tunetrend_mobile/services/deep_link.dart';

void main() {
  group('parseLinkUri', () {
    Uri u(String s) => Uri.parse(s);

    test('valid link with tab', () {
      final t = parseLinkUri(
        u('https://tunetrend.pdouvch.com/th/watch/dQw4w9WgXcQ?tab=mv'),
      )!;
      expect(t.videoId, 'dQw4w9WgXcQ');
      expect(t.country, 'TH');
      expect(t.tab, TrendTab.musicVideos);
      expect(t.title, isNull);
    });

    test('uppercase country accepted, default tab trending', () {
      final t = parseLinkUri(
        u('https://tunetrend.pdouvch.com/KR/watch/dQw4w9WgXcQ'),
      )!;
      expect(t.country, 'KR');
      expect(t.tab, TrendTab.trending);
    });

    test('unknown tab falls back to trending', () {
      final t = parseLinkUri(
        u('https://tunetrend.pdouvch.com/th/watch/dQw4w9WgXcQ?tab=zzz'),
      )!;
      expect(t.tab, TrendTab.trending);
    });

    test('unsupported country gives target with null country', () {
      final t = parseLinkUri(
        u('https://tunetrend.pdouvch.com/xx/watch/dQw4w9WgXcQ'),
      )!;
      expect(t.country, isNull);
    });

    test('rejects wrong host, scheme, shape and ids', () {
      for (final s in [
        'https://example.com/th/watch/dQw4w9WgXcQ',
        'http://tunetrend.pdouvch.com/th/watch/dQw4w9WgXcQ',
        'https://tunetrend.pdouvch.com/th/watch/dQw4w9WgXcQ/extra',
        'https://tunetrend.pdouvch.com/th/play/dQw4w9WgXcQ',
        'https://tunetrend.pdouvch.com/th/watch/dQw4w9WgXc',
        'https://tunetrend.pdouvch.com/th/watch/dQw4w9WgX\$Q',
        'https://tunetrend.pdouvch.com/',
      ]) {
        expect(parseLinkUri(u(s)), isNull, reason: s);
      }
    });
  });

  group('parseNotificationData', () {
    test('valid data', () {
      final t = parseNotificationData({
        'videoId': 'dQw4w9WgXcQ',
        'country': 'jp',
        'tab': 'new',
        'title': '  Song  ',
      })!;
      expect(t.country, 'JP');
      expect(t.tab, TrendTab.newReleases);
      expect(t.title, 'Song');
    });

    test('missing or bad videoId gives null', () {
      expect(parseNotificationData({'country': 'TH'}), isNull);
      expect(parseNotificationData({'videoId': 'short'}), isNull);
      expect(parseNotificationData({'videoId': 12345678901}), isNull);
    });

    test('blank title becomes null; bad country null', () {
      final t = parseNotificationData({
        'videoId': 'dQw4w9WgXcQ',
        'title': '  ',
        'country': 'xx',
      })!;
      expect(t.title, isNull);
      expect(t.country, isNull);
      expect(t.tab, TrendTab.trending);
    });
  });

  group('DeepLinkOpener', () {
    late List<List<Object?>> navigated;
    late bool navReady;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      navigated = [];
      navReady = true;
    });

    DeepLinkOpener make(Future<String?> Function(String) fetch) =>
        DeepLinkOpener(
          fetchTitle: fetch,
          locale: () => const Locale('th', 'TH'),
          navigate: (t, title, country) {
            if (!navReady) return false;
            navigated.add([t.videoId, title, country, t.tab]);
            return true;
          },
        );

    const a = DeepLinkTarget(videoId: 'aaaaaaaaaaa', country: 'KR');
    const b = DeepLinkTarget(
      videoId: 'bbbbbbbbbbb',
      tab: TrendTab.musicVideos,
      title: 'Given',
    );

    test('hasPending: queued, in flight, then done', () async {
      final o = make((id) async => 'T-$id');
      expect(o.hasPending, isFalse);
      o.open(a);
      expect(o.hasPending, isTrue);
      o.markReady();
      expect(o.hasPending, isTrue); // title fetch in flight
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(navigated, hasLength(1));
      expect(o.hasPending, isFalse);
    });

    test('queues before ready and opens only the latest', () async {
      final o = make((id) async => 'T-$id');
      o.open(a);
      o.open(b);
      await Future<void>.delayed(Duration.zero);
      expect(navigated, isEmpty);
      o.markReady();
      await Future<void>.delayed(Duration.zero);
      expect(navigated, [
        ['bbbbbbbbbbb', 'Given', 'TH', TrendTab.musicVideos],
      ]);
    });

    test('opens immediately after ready, fetching title', () async {
      final o = make((id) async => 'T-$id')..markReady();
      o.open(a);
      await Future<void>.delayed(Duration.zero);
      expect(navigated, [
        ['aaaaaaaaaaa', 'T-aaaaaaaaaaa', 'KR', TrendTab.trending],
      ]);
    });

    test('title fetch failure or null gives empty title', () async {
      final o = make((id) async => throw Exception('x'))..markReady();
      o.open(a);
      await Future<void>.delayed(Duration.zero);
      final o2 = make((id) async => null)..markReady();
      o2.open(a);
      await Future<void>.delayed(Duration.zero);
      expect(navigated.map((e) => e[1]), ['', '']);
    });

    test('later target wins while earlier fetch is in flight', () async {
      final slow = Completer<String?>();
      final o = make(
        (id) => id == 'aaaaaaaaaaa' ? slow.future : Future.value('B'),
      )..markReady();
      o.open(a);
      o.open(b);
      slow.complete('A');
      await Future<void>.delayed(Duration.zero);
      expect(navigated.map((e) => e[0]), ['bbbbbbbbbbb']);
    });

    test('keeps target queued when navigator unavailable', () async {
      navReady = false;
      final o = make((id) async => 'T')..markReady();
      o.open(a);
      await Future<void>.delayed(Duration.zero);
      expect(navigated, isEmpty);
      navReady = true;
      o.markReady();
      await Future<void>.delayed(Duration.zero);
      expect(navigated.length, 1);
    });
  });
}
