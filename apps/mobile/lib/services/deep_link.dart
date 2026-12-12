import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/countries.dart';
import '../constants/tabs.dart';
import '../screens/tune_trend_app.dart';
import '../screens/video_player_screen.dart';
import 'api_client.dart';
import 'selection_store.dart';

const String kWebHost = 'tunetrend.pdouvch.com';

final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

class DeepLinkTarget {
  final String videoId;
  final String? country;
  final TrendTab tab;
  final String? title;

  const DeepLinkTarget({
    required this.videoId,
    this.country,
    this.tab = TrendTab.trending,
    this.title,
  });
}

String? _validCountry(Object? raw) {
  if (raw is! String) return null;
  final code = raw.toUpperCase();
  return isValidCountry(code) ? code : null;
}

TrendTab _tabFromKey(Object? raw) {
  for (final tab in TrendTab.values) {
    if (tab.key == raw) return tab;
  }
  return TrendTab.trending;
}

/// `https://tunetrend.pdouvch.com/<country>/watch/<videoId>[?tab=<key>]`.
DeepLinkTarget? parseLinkUri(Uri uri) {
  if (uri.scheme != 'https' || uri.host != kWebHost) return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 3 || segments[1] != 'watch') return null;
  final videoId = segments[2];
  if (!_videoIdPattern.hasMatch(videoId)) return null;
  return DeepLinkTarget(
    videoId: videoId,
    country: _validCountry(segments[0]),
    tab: _tabFromKey(uri.queryParameters['tab']),
  );
}

/// FCM data keys: `videoId` (required), `country`, `tab`, `title`.
DeepLinkTarget? parseNotificationData(Map<String, dynamic> data) {
  final videoId = data['videoId'];
  if (videoId is! String || !_videoIdPattern.hasMatch(videoId)) return null;
  final rawTitle = data['title'];
  final title = rawTitle is String ? rawTitle.trim() : '';
  return DeepLinkTarget(
    videoId: videoId,
    country: _validCountry(data['country']),
    tab: _tabFromKey(data['tab']),
    title: title.isEmpty ? null : title,
  );
}

/// Opens a song from a link or notification once the app UI is ready.
/// Never touches the remembered home selection.
class DeepLinkOpener {
  DeepLinkOpener({
    required this.fetchTitle,
    required this.locale,
    required this.navigate,
  });

  static final DeepLinkOpener instance = DeepLinkOpener(
    fetchTitle: (id) => ApiClient().fetchVideoTitle(id),
    locale: () => PlatformDispatcher.instance.locale,
    navigate: _navigateToPlayer,
  );

  final Future<String?> Function(String videoId) fetchTitle;
  final Locale Function() locale;

  /// Returns false when the navigator is not available yet (target stays queued).
  final bool Function(DeepLinkTarget target, String title, String country)
  navigate;

  bool _ready = false;
  DeepLinkTarget? _pending;
  int _latest = 0;
  int _inFlight = 0;

  /// True while a target is queued or still being resolved/opened.
  bool get hasPending => _pending != null || _inFlight > 0;

  void open(DeepLinkTarget target) {
    _pending = target;
    if (_ready) _flush();
  }

  void markReady() {
    _ready = true;
    _flush();
  }

  void _flush() {
    final target = _pending;
    if (target == null) return;
    _pending = null;
    _inFlight++;
    _resolveAndNavigate(target, ++_latest).whenComplete(() => _inFlight--);
  }

  Future<void> _resolveAndNavigate(DeepLinkTarget target, int ticket) async {
    String title = target.title ?? '';
    if (target.title == null) {
      try {
        title = await fetchTitle(target.videoId) ?? '';
      } catch (_) {
        title = '';
      }
    }
    if (ticket != _latest) return; // a newer target superseded this one
    final country =
        target.country ?? SelectionStore.instance.resolve(locale()).country;
    if (!navigate(target, title, country) && _pending == null) {
      _pending = target;
    }
  }
}

bool _navigateToPlayer(DeepLinkTarget target, String title, String country) {
  final navigator = appNavigatorKey.currentState;
  if (navigator == null) return false;
  navigator.popUntil((r) => r.isFirst);
  navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => VideoPlayerScreen(
        videoId: target.videoId,
        title: title,
        country: country,
        categoryId: '',
        tab: target.tab,
      ),
    ),
  );
  return true;
}

/// Receives Android App Links from MainActivity (`tunetrend/deep_link`).
class DeepLinkChannel {
  static const MethodChannel _channel = MethodChannel('tunetrend/deep_link');

  static Future<void> start({DeepLinkOpener? opener}) async {
    final target = opener ?? DeepLinkOpener.instance;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink') _handle(call.arguments, target);
      return null;
    });
    try {
      final initial = await _channel.invokeMethod<String>('getInitialLink');
      _handle(initial, target);
    } on MissingPluginException {
      // Not running on Android.
    } on PlatformException {
      // Ignore; links are optional.
    }
  }

  static void _handle(Object? url, DeepLinkOpener opener) {
    if (url is! String) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final parsed = parseLinkUri(uri);
    if (parsed != null) opener.open(parsed);
  }
}
