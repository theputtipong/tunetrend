import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/services/deep_link.dart';

const _channel = MethodChannel('tunetrend/deep_link');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<DeepLinkTarget> opened;
  late DeepLinkOpener opener;

  setUp(() {
    opened = [];
    opener = DeepLinkOpener(
      fetchTitle: (_) async => 'Title',
      locale: () => const Locale('th', 'TH'),
      navigate: (target, title, country) {
        opened.add(target);
        return true;
      },
    )..markReady();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  void mockInitial(String? url) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'getInitialLink') return url;
          return null;
        });
  }

  Future<void> sendOnLink(Object? url) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          _channel.name,
          _channel.codec.encodeMethodCall(MethodCall('onLink', url)),
          (_) {},
        );
    await Future<void>.delayed(Duration.zero);
  }

  test('initial link opens the target', () async {
    mockInitial('https://tunetrend.pdouvch.com/th/watch/dQw4w9WgXcQ');
    await DeepLinkChannel.start(opener: opener);
    await Future<void>.delayed(Duration.zero);
    expect(opened, hasLength(1));
    expect(opened.single.videoId, 'dQw4w9WgXcQ');
    expect(opened.single.country, 'TH');
  });

  test('null initial link opens nothing', () async {
    mockInitial(null);
    await DeepLinkChannel.start(opener: opener);
    await Future<void>.delayed(Duration.zero);
    expect(opened, isEmpty);
  });

  test('onLink with a valid url opens, junk opens nothing', () async {
    mockInitial(null);
    await DeepLinkChannel.start(opener: opener);
    await sendOnLink('not a link');
    await sendOnLink('https://evil.example/th/watch/dQw4w9WgXcQ');
    await sendOnLink(null);
    expect(opened, isEmpty);
    await sendOnLink('https://tunetrend.pdouvch.com/kr/watch/dQw4w9WgXcQ');
    expect(opened.single.country, 'KR');
  });

  test('missing plugin is ignored', () async {
    await DeepLinkChannel.start(opener: opener);
    expect(opened, isEmpty);
  });
}
