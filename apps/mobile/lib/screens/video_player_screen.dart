import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../constants/app_links.dart';
import '../constants/auth_config.dart';
import '../constants/countries.dart';
import '../constants/tabs.dart';
import '../constants/theme.dart';
import '../i18n/dictionary.dart';
import '../i18n/lang.dart';
import '../i18n/strings.dart';
import '../models/song.dart';
import '../services/api_client.dart';
import '../services/pip.dart';
import '../services/pocket_mode.dart';
import '../services/sleep_timer.dart';
import '../services/unavailable_videos.dart';
import '../widgets/add_to_playlist_sheet.dart';
import '../widgets/pocket_lock_overlay.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/song_list_skeleton.dart';
import '../widgets/song_tile.dart';
import '../widgets/state_message.dart';
import '../widgets/trend_tabs.dart';
import 'tune_trend_app.dart' show routeObserver;

const _autoPlayDelay = Duration(seconds: 5);
const _autoPlayPromptCountdownSeconds = 5;

// autoFullScreen only checks width > height, so tablets in landscape would be forced fullscreen.
const _tabletShortestSideBreakpoint = 600.0;

// Reserved so a 16:9 video can be height-capped in wide landscape layouts.
const _headerRowHeight = kMinInteractiveDimension;
const _autoAdvanceBannerHeight = 56.0;

class VideoPlayerScreen extends StatefulWidget {
  final String videoId;
  final String title;
  final String country;
  final String categoryId;
  final TrendTab tab;
  final List<Song>? queue;

  const VideoPlayerScreen({
    super.key,
    required this.videoId,
    required this.title,
    required this.country,
    required this.categoryId,
    required this.tab,
    this.queue,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver, RouteAware {
  final _api = ApiClient();
  final _pocket = PocketModeController(PluginPocketModeDevice());
  late final _sleepTarget = _SleepTarget(
    onSetVolume: (v) => _controller.setVolume(v),
    onPause: _onSleepPause,
    onReleasePocket: () => _pocket.unlock(),
  );
  final _pipGateway = FloatingPipGateway();
  late final _pip = PipArmer(_pipGateway);
  final _isInPip = ValueNotifier<bool>(false);
  // Keeps the one player widget alive when the layout swaps to PiP-only.
  final _playerKey = GlobalKey();
  bool _isPlaying = false;
  // True while the share / playlist sheet is open so it cannot pop into PiP.
  bool _pipSuspended = false;
  // The WebView is drawn by the Navigator overlay (OverlayPortal), above any
  // widget in this route, so the lock must live in the overlay too.
  OverlayEntry? _lockEntry;
  Completer<void>? _unlockWaiter;
  late final YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _playerSub;

  late bool? _autoPlayChoice = widget.queue != null ? true : null;
  bool _handledEnd = false;

  // Set when the sleep timer stopped playback: nothing may auto-advance until
  // the user presses play again.
  bool _stoppedBySleep = false;
  BuildContext? _autoPlayPromptContext;

  // Invalidates a pending auto-advance countdown when the related tab changes.
  int _autoPlayGeneration = 0;
  int? _autoAdvanceSecondsLeft;

  // The controller is reused across videos; recreating it races with WKWebView teardown.
  late String _videoId = widget.videoId;
  late String _title = widget.title;
  late String _categoryId = widget.categoryId;

  bool get _showMv => _categoryId.isEmpty || _categoryId == kMusicCategoryId;

  late TrendTab _relatedTab = widget.tab;
  final _scrollController = ScrollController();
  final _nowPlayingKey = GlobalKey();
  final _shareButtonKey = GlobalKey();
  List<Song> _relatedSongs = const [];
  late Future<List<Song>> _relatedFuture = _loadRelated();

  bool get _isQueue => widget.queue != null;

  Song get _currentSong {
    for (final song in _relatedSongs) {
      if (song.id == _videoId) return song;
    }
    return Song(
      id: _videoId,
      title: _title,
      channelTitle: '',
      thumbnailUrl: '',
      viewCount: '',
      countryCode: widget.country,
      categoryId: _categoryId,
      publishedAt: '',
      videoType: 'General',
    );
  }

  Future<List<Song>> _loadRelated() async {
    final queue = widget.queue;
    if (queue != null) {
      _relatedSongs = queue;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToNowPlaying(),
      );
      return queue;
    }
    final categoryId =
        _relatedTab == TrendTab.musicVideos || _relatedTab == TrendTab.searched
        ? ''
        : _categoryId;
    final songs = await _api.fetchSongs(
      widget.country,
      _relatedTab,
      categoryId: categoryId,
    );
    _relatedSongs = songs;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToNowPlaying());
    return songs;
  }

  Future<void> _scrollToNowPlaying() async {
    if (!mounted || !_scrollController.hasClients) return;
    final index = _relatedSongs.indexWhere((song) => song.id == _videoId);
    if (index <= 0) return;

    const estimatedItemExtent = 84.0;
    final estimate = (index * estimatedItemExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(estimate);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    final targetContext = _nowPlayingKey.currentContext;
    if (targetContext == null || !targetContext.mounted) return;
    await Scrollable.ensureVisible(
      targetContext,
      alignment: 0.3,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _selectRelatedTab(TrendTab tab) {
    if (tab == _relatedTab) return;
    final wasAutoPlaying = _autoPlayChoice == true;
    setState(() {
      _relatedTab = tab;
      _relatedFuture = _loadRelated();
      _autoPlayGeneration++;
      _autoAdvanceSecondsLeft = null;
      if (wasAutoPlaying) _autoPlayChoice = null;
    });
    if (wasAutoPlaying) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(currentStrings.autoPlayStoppedMessage)),
        );
    }
  }

  Future<void> _onSleepPause() {
    _stoppedBySleep = true;
    _autoPlayGeneration++;
    final promptContext = _autoPlayPromptContext;
    if (promptContext != null && promptContext.mounted) {
      Navigator.of(promptContext).pop(null);
    }
    if (mounted && _autoAdvanceSecondsLeft != null) {
      setState(() => _autoAdvanceSecondsLeft = null);
    }
    return _controller.pauseVideo();
  }

  Future<void> _onPlayerValueChanged(YoutubePlayerValue value) async {
    _isPlaying = value.playerState == PlayerState.playing;
    if (_isPlaying) _stoppedBySleep = false;
    if (!_pipSuspended) {
      _pip.update(isPlaying: _isPlaying, isOnPlayerScreen: true);
    }
    if (value.hasError) UnavailableVideos.instance.mark(_videoId);
    final skipBroken = _isQueue && value.hasError;
    if ((value.playerState != PlayerState.ended && !skipBroken) ||
        _handledEnd) {
      return;
    }
    _handledEnd = true;
    if (!mounted) return;

    if (SleepTimer.instance.stopAtEnd) {
      await SleepTimer.instance.stopNow();
      return;
    }

    if (_autoPlayChoice == null) {
      // The prompt dialog would sit above the lock; wait for unlock.
      if (_pocket.isLocked) {
        final waiter = _unlockWaiter = Completer<void>();
        await waiter.future;
        if (!mounted) return;
        if (_stoppedBySleep) return;
      }
      final accepted = await _askAutoPlay();
      if (!mounted) return;
      // Closed by the sleep timer: the user did not answer, keep the choice.
      if (_stoppedBySleep && accepted == null) return;
      setState(() => _autoPlayChoice = accepted ?? false);
    }

    if (!shouldContinueAutoplay(
      stoppedBySleep: _stoppedBySleep,
      autoPlayChoice: _autoPlayChoice,
    )) {
      return;
    }
    await _playNextAfterDelay();
  }

  /// Null when the dialog was closed without an answer (sleep timer).
  Future<bool?> _askAutoPlay() async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        _autoPlayPromptContext = dialogContext;
        return const _AutoPlayPromptDialog();
      },
    );
    _autoPlayPromptContext = null;
    return accepted;
  }

  /// Runs [action] (a sheet that leaves the app) without letting the video
  /// pop into PiP, then re-arms if it is still playing.
  Future<void> _withPipSuspended(Future<void> Function() action) async {
    _pipSuspended = true;
    await _pip.update(isPlaying: false, isOnPlayerScreen: true);
    try {
      await action();
    } finally {
      _pipSuspended = false;
      if (mounted) {
        _pip.update(isPlaying: _isPlaying, isOnPlayerScreen: true);
      }
    }
  }

  Future<void> _shareSong() async {
    final box =
        _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box != null
        ? (box.localToGlobal(Offset.zero) & box.size)
        : null;
    final url = watchPageUrl(widget.country, _videoId, _relatedTab);

    await _withPipSuspended(
      () => SharePlus.instance.share(
        ShareParams(
          text: currentStrings.shareMessage(_title, url, appDownloadUrl),
          subject: _title,
          sharePositionOrigin: origin,
        ),
      ),
    );
  }

  void _showViewCountNotice() {
    final t = currentStrings;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceRaised,
        title: Text(
          t.viewCountNoticeTitle,
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          t.viewCountNoticeBody,
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              t.viewCountNoticeDismiss,
              style: const TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _playNextAfterDelay() async {
    final songs = _relatedSongs;
    if (songs.isEmpty) return;

    final currentIndex = songs.indexWhere((song) => song.id == _videoId);
    Song? candidate;
    for (var i = currentIndex + 1; i < songs.length; i++) {
      if (!_isQueue || !UnavailableVideos.instance.contains(songs[i].id)) {
        candidate = songs[i];
        break;
      }
    }
    if (candidate == null) return;
    final next = candidate;

    final generation = _autoPlayGeneration;
    for (
      var secondsLeft = _autoPlayDelay.inSeconds;
      secondsLeft > 0;
      secondsLeft--
    ) {
      if (!mounted || generation != _autoPlayGeneration) return;
      setState(() => _autoAdvanceSecondsLeft = secondsLeft);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted || generation != _autoPlayGeneration) return;

    setState(() {
      _videoId = next.id;
      _title = next.title;
      _categoryId = next.categoryId;
      _handledEnd = false;
      _autoAdvanceSecondsLeft = null;
    });
    await _controller.loadVideoById(videoId: next.id);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToNowPlaying());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  // Another player (related song) was pushed over this one: it must not arm.
  @override
  void didPushNext() {
    _pip.update(isPlaying: false, isOnPlayerScreen: false);
  }

  // The covering screen disarmed the shared native flag on dispose; re-apply.
  @override
  void didPopNext() {
    _pip.reset();
    if (!_pipSuspended) {
      _pip.update(isPlaying: _isPlaying, isOnPlayerScreen: true);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pocket.addListener(_syncLockEntry);
    _isInPip.addListener(_unlockWhenPipEntered);
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(showFullscreenButton: true),
    );
    _playerSub = _controller.stream.listen(_onPlayerValueChanged);
    SleepTimer.instance.attach(_sleepTarget);
  }

  @override
  void dispose() {
    SleepTimer.instance.detach(_sleepTarget);
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _pocket.removeListener(_syncLockEntry);
    _isInPip.removeListener(_unlockWhenPipEntered);
    _lockEntry?.remove();
    _lockEntry?.dispose();
    _lockEntry = null;
    if (!(_unlockWaiter?.isCompleted ?? true)) _unlockWaiter!.complete();
    _pip.update(isPlaying: false, isOnPlayerScreen: false);
    _pocket.dispose();
    _isInPip.dispose();
    _playerSub?.cancel();
    _controller.close();
    _scrollController.dispose();
    super.dispose();
  }

  void _unlockWhenPipEntered() {
    if (_isInPip.value && _pocket.isLocked) _pocket.unlock();
  }

  // Bottom edge of the player in screen coordinates (0 if not laid out).
  double _videoBottom() {
    final box = _playerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return 0;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }

  void _syncLockEntry() {
    if (_pocket.isLocked && _lockEntry == null) {
      if (_isInPip.value) {
        _pocket.unlock();
        return;
      }
      final videoBottom = _videoBottom();
      final entry = OverlayEntry(
        builder: (_) => Material(
          type: MaterialType.transparency,
          child: PocketLockOverlay(
            onUnlock: _pocket.unlock,
            videoBottom: videoBottom,
          ),
        ),
      );
      _lockEntry = entry;
      Overlay.of(context, rootOverlay: true).insert(entry);
    } else if (!_pocket.isLocked && _lockEntry != null) {
      _lockEntry!.remove();
      _lockEntry!.dispose();
      _lockEntry = null;
      if (!(_unlockWaiter?.isCompleted ?? true)) _unlockWaiter!.complete();
    }
  }

  @override
  void didChangeMetrics() => _refreshPipSoon();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _refreshPipSoon();
    if (state == AppLifecycleState.paused) _pauseIfHiddenOutsidePip();
  }

  // PiP flags lag the lifecycle/metrics events, so poll again shortly after.
  void _refreshPipSoon() {
    _refreshPipState();
    for (final ms in const [300, 1000]) {
      Future<void>.delayed(Duration(milliseconds: ms), () {
        if (mounted) _refreshPipState();
      });
    }
  }

  Future<void> _refreshPipState() async {
    try {
      final inPip = await _pipGateway.isInPip();
      if (mounted) _isInPip.value = inPip;
    } catch (e) {
      debugPrint('PiP state error: $e');
    }
  }

  Future<void> _pauseIfHiddenOutsidePip() async {
    try {
      // Entering PiP can also report `paused`; wait, then re-check.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != AppLifecycleState.paused &&
          state != AppLifecycleState.hidden) {
        return;
      }
      final inPip = await _pipGateway.isInPip();
      if (!mounted) return;
      _isInPip.value = inPip;
      if (shouldPauseOnHide(isInPip: inPip)) await _controller.pauseVideo();
    } catch (e) {
      debugPrint('Hidden-audio guard error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = currentStrings;
    final lang = LangController.instance.resolve();
    final isTablet =
        MediaQuery.sizeOf(context).shortestSide >=
        _tabletShortestSideBreakpoint;

    return ListenableBuilder(
      listenable: _pocket,
      builder: (context, _) => ValueListenableBuilder<bool>(
        valueListenable: _isInPip,
        builder: (context, inPip, _) {
          // A tiny (PiP) window turns landscape; auto-fullscreen would pause it.
          final player = YoutubePlayer(
            key: _playerKey,
            controller: _controller,
            autoFullScreen:
                shouldAutoFullScreen(
                  isTablet: isTablet,
                  isInPip: inPip,
                  shortestSide: MediaQuery.sizeOf(context).shortestSide,
                ) &&
                !_pocket.isLocked,
          );
          if (inPip) {
            return ColoredBox(
              color: Colors.black,
              child: Center(
                child: AspectRatio(aspectRatio: 16 / 9, child: player),
              ),
            );
          }
          return ListenableBuilder(
            listenable: _pocket,
            builder: (context, _) => PopScope(
              canPop: !_pocket.isLocked,
              child: _buildScaffold(t, lang, player),
            ),
          );
        },
      ),
    );
  }

  Widget _buildScaffold(AppStrings t, AppLang lang, Widget player) {
    return Scaffold(
      backgroundColor: Colors.black,
      floatingActionButton: FloatingActionButton.small(
        heroTag: null,
        backgroundColor: AppColors.surfaceRaised,
        tooltip: t.viewCountNoticeTooltip,
        onPressed: _showViewCountNotice,
        child: Icon(
          Icons.verified_outlined,
          color: AppColors.textSecondary,
          size: 20,
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final reservedHeight =
                _headerRowHeight +
                (_autoAdvanceSecondsLeft != null
                    ? _autoAdvanceBannerHeight
                    : 0);
            final maxVideoHeight = (constraints.maxHeight - reservedHeight)
                .clamp(0.0, double.infinity);

            return Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    if (kLoginEnabled)
                      IconButton(
                        onPressed: () => _withPipSuspended(
                          () => showAddToPlaylistSheet(
                            context,
                            _currentSong,
                            source: 'player',
                          ),
                        ),
                        tooltip: t.addToPlaylistTooltip,
                        icon: const Icon(
                          Icons.playlist_add,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    _SleepTimerButton(
                      onPressed: () => showSleepTimerSheet(context),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.lock_outline,
                        color: Colors.white,
                        size: 22,
                      ),
                      tooltip: t.lockScreenTooltip,
                      onPressed: _pocket.lock,
                    ),
                    IconButton(
                      key: _shareButtonKey,
                      onPressed: _shareSong,
                      tooltip: t.shareTooltip,
                      icon: const Icon(
                        Icons.share,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxVideoHeight),
                  child: AspectRatio(aspectRatio: 16 / 9, child: player),
                ),
                if (_autoAdvanceSecondsLeft != null)
                  Container(
                    width: double.infinity,
                    color: Colors.black,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A2D37),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.skip_next,
                              color: AppColors.accent,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              t.autoAdvanceCountdown(_autoAdvanceSecondsLeft!),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: AppColors.background,
                    child: Column(
                      children: [
                        if (!_isQueue) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                            child: TrendTabs(
                              active: _relatedTab,
                              showMusicVideos: _showMv,
                              onSelect: _selectRelatedTab,
                            ),
                          ),
                          Divider(height: 1, color: AppColors.border),
                        ],
                        Expanded(
                          child: FutureBuilder<List<Song>>(
                            future: _relatedFuture,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                return const SongListSkeleton();
                              }

                              if (snapshot.hasError) {
                                return ListView(
                                  children: [
                                    StateMessage(
                                      variant: StateMessageVariant.error,
                                      title: t.errorTitle,
                                      description: t.errorDescription,
                                      retryLabel: t.retry,
                                      onRetry: () => setState(
                                        () => _relatedFuture = _loadRelated(),
                                      ),
                                    ),
                                  ],
                                );
                              }

                              final songs = snapshot.data ?? const [];

                              if (songs.isEmpty) {
                                return ListView(
                                  children: [
                                    StateMessage(
                                      variant: StateMessageVariant.empty,
                                      title: t.emptyTitle,
                                      description: t.emptyDescription(
                                        countryLabel(widget.country, lang),
                                      ),
                                    ),
                                  ],
                                );
                              }

                              return ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                itemCount: songs.length,
                                itemBuilder: (context, index) {
                                  final song = songs[index];
                                  final isPlaying = song.id == _videoId;
                                  return SongTile(
                                    key: isPlaying ? _nowPlayingKey : null,
                                    song: song,
                                    rank: index + 1,
                                    tab: _relatedTab,
                                    isPlaying: isPlaying,
                                    queue: widget.queue,
                                    analyticsSource: _isQueue
                                        ? 'playlist'
                                        : 'player',
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AutoPlayPromptDialog extends StatefulWidget {
  const _AutoPlayPromptDialog();

  @override
  State<_AutoPlayPromptDialog> createState() => _AutoPlayPromptDialogState();
}

class _AutoPlayPromptDialogState extends State<_AutoPlayPromptDialog> {
  int _secondsLeft = _autoPlayPromptCountdownSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), _onTick);
  }

  void _onTick(Timer timer) {
    if (_secondsLeft <= 1) {
      timer.cancel();
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _secondsLeft--);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = currentStrings;
    return AlertDialog(
      backgroundColor: AppColors.surfaceRaised,
      title: Text(
        t.autoPlayPromptTitle,
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.autoPlayPromptDescription,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            t.autoPlayPromptCountdown(_secondsLeft),
            style: TextStyle(color: AppColors.textTertiary, fontSize: 12.5),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            t.autoPlayPromptDecline,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            t.autoPlayPromptAccept,
            style: const TextStyle(
              color: AppColors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SleepTarget implements SleepTimerTarget {
  _SleepTarget({
    required this.onSetVolume,
    required this.onPause,
    required this.onReleasePocket,
  });

  final Future<void> Function(int) onSetVolume;
  final Future<void> Function() onPause;
  final void Function() onReleasePocket;

  @override
  Future<void> setVolume(int v) => onSetVolume(v);

  @override
  Future<void> pause() => onPause();

  @override
  void releasePocket() => onReleasePocket();
}

class _SleepTimerButton extends StatelessWidget {
  const _SleepTimerButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final timer = SleepTimer.instance;
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) {
        final tooltip = currentStrings.sleepTimerTooltip;
        if (timer.mode == SleepTimerMode.minutes) {
          final minutes = timer.remainingMinutes ?? 0;
          return Tooltip(
            message: tooltip,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                alignment: Alignment.center,
                child: Text(
                  '$minutes\u2032',
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          );
        }
        return IconButton(
          icon: Icon(
            timer.mode == SleepTimerMode.endOfVideo
                ? Icons.bedtime
                : Icons.bedtime_outlined,
            color: Colors.white,
            size: 22,
          ),
          tooltip: tooltip,
          onPressed: onPressed,
        );
      },
    );
  }
}
