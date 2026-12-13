import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/question.dart';
import '../services/reminder_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'portion_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final s = state.settings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(t.navSettings,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700)),

        // Language
        SectionLabel(t.language),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'ar', label: Text('العربية')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {s.lang},
            onSelectionChanged: (v) =>
                state.updateSettings(s.copyWith(lang: v.first)),
          ),
        ),

        // Appearance
        SectionLabel(t.appearance),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(t.themeAuto)),
              ButtonSegment(value: ThemeMode.light, label: Text(t.themeLight)),
              ButtonSegment(value: ThemeMode.dark, label: Text(t.themeDark)),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) =>
                state.updateSettings(s.copyWith(themeMode: v.first)),
          ),
        ),
        const SizedBox(height: 10),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.quranFontSize,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: AppTheme.quran(context,
                      size: 22, scale: s.quranFontScale)),
              Slider(
                value: s.quranFontScale,
                min: 0.8,
                max: 1.6,
                divisions: 8,
                onChanged: (v) =>
                    state.updateSettings(s.copyWith(quranFontScale: v)),
              ),
            ],
          ),
        ),

        // Revision
        SectionLabel(t.revision),
        Panel(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.questionsPerSession,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (final n in const [5, 10, 20])
                      ButtonSegment(value: n, label: Text(t.number(n))),
                  ],
                  selected: {s.sessionLength},
                  onSelectionChanged: (v) =>
                      state.updateSettings(s.copyWith(sessionLength: v.first)),
                ),
              ),
              const SizedBox(height: 16),
              Text(t.questionTypes,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
              for (final type in QuestionType.values)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.questionTitle(type)),
                  value: s.questionTypes.contains(type),
                  onChanged: (on) {
                    final types = {...s.questionTypes};
                    if (on) {
                      types.add(type);
                    } else {
                      types.remove(type);
                    }
                    if (types.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(t.keepOneType)));
                      return;
                    }
                    state.updateSettings(s.copyWith(questionTypes: types));
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Panel(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PortionPage())),
          child: Row(
            children: [
              Icon(Icons.bookmark_outline_rounded, color: scheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.yourPortion,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text(t.portionSummary(state.portion),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Text(t.edit,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.primary)),
            ],
          ),
        ),

        // Reminder
        SectionLabel(t.reminder),
        Panel(
          padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.dailyReminder),
                subtitle: ReminderService.isSupported
                    ? null
                    : Text(t.reminderPhoneOnly),
                value: s.reminderOn,
                onChanged: !ReminderService.isSupported
                    ? null
                    : (on) async {
                        final ok = await state.setReminder(on: on);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(t.reminderDenied)));
                        }
                      },
              ),
              if (s.reminderOn)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.reminderTime),
                  trailing: Text(
                    MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay(
                            hour: s.reminderHour, minute: s.reminderMinute)),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: scheme.primary),
                  ),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                          hour: s.reminderHour, minute: s.reminderMinute),
                    );
                    if (picked != null) {
                      await state.setReminder(
                          on: true,
                          hour: picked.hour,
                          minute: picked.minute);
                    }
                  },
                ),
            ],
          ),
        ),

        // Data
        SectionLabel(t.data),
        Panel(
          onTap: () async {
            final yes = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(t.resetTitle),
                content: Text(t.resetBody),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(t.cancel)),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: TextButton.styleFrom(
                          foregroundColor: AppColors.wrong),
                      child: Text(t.reset)),
                ],
              ),
            );
            if (yes == true) await state.resetProgress();
          },
          child: Row(
            children: [
              const Icon(Icons.restart_alt_rounded, color: AppColors.wrong),
              const SizedBox(width: 14),
              Text(t.resetProgress,
                  style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.wrong, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text('${t.appName} · ${t.version} 1.0.0',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant)),
        ),
      ],
    );
  }
}
