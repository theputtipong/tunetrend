import 'package:flutter/material.dart';

import '../i18n/dictionary.dart';

class PocketLockOverlay extends StatefulWidget {
  const PocketLockOverlay({
    super.key,
    required this.onUnlock,
    this.videoBottom = 0,
    this.holdDuration = const Duration(seconds: 2),
  });

  final VoidCallback onUnlock;

  /// Distance from the top of the screen to the bottom edge of the player.
  /// Everything above it stays fully transparent so the video is untouched.
  final double videoBottom;
  final Duration holdDuration;

  @override
  State<PocketLockOverlay> createState() => _PocketLockOverlayState();
}

class _PocketLockOverlayState extends State<PocketLockOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: widget.holdDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) widget.onUnlock();
          });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _release() {
    if (_controller.status != AnimationStatus.completed) _controller.reset();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _controller.forward(),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: Stack(
          children: [
            Positioned(
              key: const ValueKey('pocket-lock-scrim'),
              top: widget.videoBottom,
              left: 0,
              right: 0,
              bottom: 0,
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
            ),
            Align(
              alignment: const Alignment(0, 0.5),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _controller,
                          builder: (_, _) => SizedBox(
                            width: 72,
                            height: 72,
                            child: CircularProgressIndicator(
                              value: _controller.value,
                            ),
                          ),
                        ),
                        const Icon(Icons.lock, color: Colors.white, size: 32),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      currentStrings.pocketLockedHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
