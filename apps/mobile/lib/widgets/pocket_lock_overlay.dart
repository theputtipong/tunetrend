import 'package:flutter/material.dart';

import '../i18n/dictionary.dart';

class PocketLockOverlay extends StatefulWidget {
  const PocketLockOverlay({
    super.key,
    required this.onUnlock,
    this.holdDuration = const Duration(seconds: 2),
  });

  final VoidCallback onUnlock;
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
    _controller = AnimationController(vsync: this, duration: widget.holdDuration)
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
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.5),
          child: Center(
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
      ),
    );
  }
}
