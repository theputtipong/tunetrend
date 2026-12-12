import 'package:flutter/material.dart';

import '../constants/theme.dart';
import '../i18n/dictionary.dart';
import '../services/sleep_timer.dart';

const _sleepTimerChoices = [15, 30, 45, 60];

Future<void> showSleepTimerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const SleepTimerSheet(),
  );
}

class SleepTimerSheet extends StatelessWidget {
  final SleepTimer? timer;

  const SleepTimerSheet({super.key, this.timer});

  @override
  Widget build(BuildContext context) {
    final t = currentStrings;
    final timer = this.timer ?? SleepTimer.instance;
    return SafeArea(
      child: ListenableBuilder(
        listenable: timer,
        builder: (context, _) {
          final mode = timer.mode;
          // Only the chosen preset gets a check; match it by remembered value.
          final active = timer.activeMinutes;
          Widget option(String label, bool selected, VoidCallback onTap) {
            return ListTile(
              title: Text(
                label,
                style: TextStyle(color: AppColors.textPrimary),
              ),
              trailing: selected
                  ? const Icon(Icons.check, color: AppColors.accent)
                  : null,
              onTap: () {
                onTap();
                Navigator.of(context).pop();
              },
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    t.sleepTimerTitle,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              option(t.sleepTimerOff, mode == SleepTimerMode.off, timer.cancel),
              for (final m in _sleepTimerChoices)
                option(
                  t.sleepTimerMinutes(m),
                  mode == SleepTimerMode.minutes && active == m,
                  () => timer.start(Duration(minutes: m)),
                ),
              option(
                t.sleepTimerEndOfVideo,
                mode == SleepTimerMode.endOfVideo,
                timer.startEndOfVideo,
              ),
            ],
          );
        },
      ),
    );
  }
}
