import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/i18n/dictionary.dart';
import 'package:tunetrend_mobile/widgets/pocket_lock_overlay.dart';

Widget _host({required VoidCallback onUnlock, VoidCallback? onUnder}) {
  return MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          Center(
            child: ElevatedButton(
              onPressed: onUnder ?? () {},
              child: const Text('under'),
            ),
          ),
          Positioned.fill(child: PocketLockOverlay(onUnlock: onUnlock)),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('shows locked hint', (tester) async {
    await tester.pumpWidget(_host(onUnlock: () {}));
    expect(find.text(currentStrings.pocketLockedHint), findsOneWidget);
  });

  testWidgets('hold 2s unlocks', (tester) async {
    var n = 0;
    await tester.pumpWidget(_host(onUnlock: () => n++));
    final g = await tester.startGesture(
      tester.getCenter(find.byType(PocketLockOverlay)),
    );
    await tester.pump(); // ticker takes its start time on the first frame
    await tester.pump(const Duration(milliseconds: 2100));
    await g.up();
    expect(n, 1);
  });

  testWidgets('release before 2s does not unlock', (tester) async {
    var n = 0;
    await tester.pumpWidget(_host(onUnlock: () => n++));
    final g = await tester.startGesture(
      tester.getCenter(find.byType(PocketLockOverlay)),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    await g.up();
    await tester.pump();
    expect(n, 0);
    expect(
      tester
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value,
      0,
    );
  });

  testWidgets('blocks taps underneath', (tester) async {
    var under = 0;
    await tester.pumpWidget(_host(onUnlock: () {}, onUnder: () => under++));
    await tester.tap(find.text('under'), warnIfMissed: false);
    expect(under, 0);
  });

  testWidgets('back is blocked', (tester) async {
    await tester.pumpWidget(_host(onUnlock: () {}));
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, false);
  });

  testWidgets('as an OverlayEntry above the route it blocks taps below', (
    tester,
  ) async {
    var taps = 0;
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => taps++,
                  child: const Text('under'),
                ),
              ),
            );
          },
        ),
      ),
    );
    final entry = OverlayEntry(
      builder: (_) => Material(
        type: MaterialType.transparency,
        child: PocketLockOverlay(onUnlock: () {}),
      ),
    );
    Overlay.of(ctx, rootOverlay: true).insert(entry);
    await tester.pump();
    await tester.tap(find.text('under'), warnIfMissed: false);
    expect(taps, 0);
    entry.remove();
    entry.dispose();
  });
}
