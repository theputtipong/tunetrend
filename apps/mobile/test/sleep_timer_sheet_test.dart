import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunetrend_mobile/i18n/lang.dart';
import 'package:tunetrend_mobile/services/sleep_timer.dart';
import 'package:tunetrend_mobile/widgets/sleep_timer_sheet.dart';

Widget _host(SleepTimer timer) => MaterialApp(
  home: Scaffold(body: SleepTimerSheet(timer: timer)),
);

void main() {
  late SleepTimer timer;

  setUp(() {
    LangController.instance.value = AppLang.th;
    timer = SleepTimer(clock: () => DateTime(2026));
  });
  tearDown(() => timer.cancel());

  testWidgets('shows six options in Thai', (tester) async {
    await tester.pumpWidget(_host(timer));
    for (final s in [
      'หยุดเล่นหลังจาก',
      'ปิด',
      '15 นาที',
      '30 นาที',
      '45 นาที',
      '60 นาที',
      'จบเพลงนี้',
    ]) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('tapping 30 นาที starts 30 minutes and marks it', (tester) async {
    await tester.pumpWidget(_host(timer));
    await tester.tap(find.text('30 นาที'));
    await tester.pump();
    expect(timer.mode, SleepTimerMode.minutes);
    expect(timer.activeMinutes, 30);
    expect(timer.remaining, const Duration(minutes: 30));
    timer.cancel();
  });

  testWidgets('tapping ปิด cancels', (tester) async {
    timer.start(const Duration(minutes: 15));
    await tester.pumpWidget(_host(timer));
    await tester.tap(find.text('ปิด'));
    await tester.pump();
    expect(timer.mode, SleepTimerMode.off);
  });

  testWidgets('tapping จบเพลงนี้ starts end-of-video', (tester) async {
    await tester.pumpWidget(_host(timer));
    await tester.tap(find.text('จบเพลงนี้'));
    await tester.pump();
    expect(timer.mode, SleepTimerMode.endOfVideo);
  });
}
