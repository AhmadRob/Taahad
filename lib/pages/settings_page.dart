import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/quran_source.dart';
import '../services/page_fonts.dart';
import 'mushaf_page.dart';
import 'how_it_works_page.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../models/question.dart';
import '../models/parcel.dart';
import '../services/reminder_service.dart';
import 'tests_page.dart';
import '../data/reciters.dart';
import '../state/app_state.dart';
import '../services/home_widget.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'portion_page.dart';
import 'widgets_page.dart';
import '../services/sharing.dart';
import '../services/prayer.dart';
import '../app.dart';
import 'report_pages.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final s = state.settings;
    final p = Palette.of(context);
    final theme = Theme.of(context);

    Widget full(Widget child) => SizedBox(width: double.infinity, child: child);

    return PushedPage(
      title: t.settingsTitle,
      whole: true,
      children: [
        ListGroup(children: [
          ListRow(
            icon: Icons.info_outline_rounded,
            title: t.howTitle,
            subtitle: t.howShort,
            onTap: () => HowItWorksPage.open(context),
          ),
        ]),

        // Appearance
        SectionLabel(t.styleLabel),
        Row(
          children: [
            for (final style in AppStyle.values) ...[
              if (style != AppStyle.values.first) const SizedBox(width: Gap.s),
              Expanded(
                child: _StyleSwatch(
                  style: style,
                  label: t.styleName(style),
                  selected: s.style == style,
                  onTap: () => state.updateSettings(s.copyWith(style: style)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: Gap.m),
        full(SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: ThemeMode.system, label: Text(t.themeAuto)),
            ButtonSegment(value: ThemeMode.light, label: Text(t.themeLight)),
            ButtonSegment(value: ThemeMode.dark, label: Text(t.themeDark)),
          ],
          selected: {s.themeMode},
          onSelectionChanged: (v) =>
              state.updateSettings(s.copyWith(themeMode: v.first)),
        )),
        const SizedBox(height: Gap.m),
        Panel(
          padding: const EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.l, Gap.s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.quranFontSize, style: theme.textTheme.titleMedium),
              Text(t.quranFontSizeHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              // A small question card, as it will look.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(Gap.l),
                decoration: BoxDecoration(
                  color: p.sunken,
                  borderRadius: BorderRadius.circular(Gap.radius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.fontPreviewPrompt,
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: p.muted)),
                    const SizedBox(height: Gap.s),
                    Text(
                        '${QuranSource.verse(67, 1)}${QuranSource.verseEndSymbol(1)}',
                        textDirection: TextDirection.rtl,
                        style: AppTheme.quran(context,
                            size: 22, scale: s.quranFontScale)),
                  ],
                ),
              ),
              Slider(
                value: s.quranFontScale,
                min: 0.8,
                max: 1.6,
                divisions: 8,
                onChanged: (v) => state.updateSettings(
                    s.copyWith(quranFontScale: v),
                    save: false),
                onChangeEnd: (v) =>
                    state.updateSettings(s.copyWith(quranFontScale: v)),
              ),
            ],
          ),
        ),
        if (PageFonts.canSaveOffline) ...[
          const SizedBox(height: Gap.m),
          Panel(
            padding: const EdgeInsets.all(Gap.l),
            child: OfflineMushafRow(color: p.accent),
          ),
        ],

        if (HomeWidget.supported) ...[
          const SizedBox(height: Gap.m),
          ListGroup(children: [
            ListRow(
              icon: Icons.widgets_outlined,
              title: t.widgetsTitle,
              subtitle: t.widgetsRow,
              trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WidgetsPage())),
            ),
          ]),
        ],
        SectionLabel(t.language),
        full(SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'ar', label: Text('العربية')),
            ButtonSegment(value: 'en', label: Text('English')),
          ],
          selected: {s.lang},
          onSelectionChanged: (v) =>
              state.updateSettings(s.copyWith(lang: v.first)),
        )),

        // Revision
        SectionLabel(t.revision),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.dailyGoal, style: theme.textTheme.titleMedium),
              Text(t.aboutQuestions(s.sessionLength),
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              full(SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  for (final n in const [10, 20, 30])
                    ButtonSegment(value: n, label: Text(t.minutes(n ~/ 2))),
                ],
                selected: {
                  const [10, 20, 30].contains(s.sessionLength)
                      ? s.sessionLength
                      : 20
                },
                onSelectionChanged: (v) =>
                    state.updateSettings(s.copyWith(sessionLength: v.first)),
              )),
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.cycleTitle, style: theme.textTheme.titleMedium),
              Text(
                  state.cycleDays == 0
                      ? t.cycleHint
                      : t.cycleOn(state.cycleDays, state.dailyTarget),
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              full(SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 0, label: Text(t.off)),
                  for (final d in const [7, 14, 30])
                    ButtonSegment(value: d, label: Text(t.daysShort(d))),
                ],
                selected: {state.cycleDays},
                onSelectionChanged: (v) => state.setCycleDays(v.first),
              )),
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        ListGroup(children: [
          ListRow(
            icon: Icons.record_voice_over_outlined,
            title: t.reciterTitle,
            subtitle: t.isAr
                ? reciterOf(state.reciter).ar
                : reciterOf(state.reciter).en,
            onTap: () => _pickReciter(context),
          ),
        ]),
        const SizedBox(height: Gap.m),
        ListGroup(children: [
          for (final type in QuestionType.daily)
            SwitchRow(
              title: t.questionTitle(type),
              value: s.questionTypes.contains(type),
              onChanged: (on) {
                final types = {...s.questionTypes};
                if (on) {
                  types.add(type);
                } else {
                  types.remove(type);
                }
                if (types.isEmpty) {
                  notify(ScaffoldMessenger.of(context), t.keepOneType);
                  return;
                }
                state.updateSettings(s.copyWith(questionTypes: types));
              },
            ),
        ]),
        const SizedBox(height: Gap.m),
        ListGroup(children: [
          ListRow(
            icon: Icons.person_outline_rounded,
            title: t.yourNameTitle,
            subtitle: state.userName.isEmpty ? t.yourNameHint : state.userName,
            onTap: () => askName(context),
          ),
          ListRow(
            icon: Icons.bookmark_outline_rounded,
            title: t.yourPortion,
            subtitle: t.portionSummary(state.portion),
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PortionPage())),
          ),
        ]),

        // Reminders
        SectionLabel(t.reminders),
        ListGroup(children: [
          SwitchRow(
            title: t.dailyReminder,
            subtitle: ReminderService.isSupported ? t.dailyReminderHint : t.reminderPhoneOnly,
            value: s.reminderOn,
            onChanged: !ReminderService.isSupported
                ? null
                : (on) async {
                    final ok = await state.setReminder(on: on);
                    if (!ok && context.mounted) {
                      _denied(context, t);
                    }
                  },
          ),
          if (s.reminderOn)
            ListRow(
              title: t.reminderTime,
              trailing: Text(
                MaterialLocalizations.of(context).formatTimeOfDay(
                    TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute)),
                style: theme.textTheme.labelLarge?.copyWith(color: p.accent),
              ),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime:
                      TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
                );
                if (picked != null) {
                  await state.setReminder(
                      on: true, hour: picked.hour, minute: picked.minute);
                }
              },
            ),
          SwitchRow(
            title: t.fridayReminder,
            subtitle: ReminderService.isSupported ? t.fridayReminderHint : t.reminderPhoneOnly,
            value: s.fridayReminder,
            onChanged: !ReminderService.isSupported
                ? null
                : (on) async {
                    final ok = await state.setFridayReminder(on);
                    if (!ok && context.mounted) {
                      _denied(context, t);
                    }
                  },
          ),
        ]),

        if (ReminderService.isSupported &&
            (s.reminderOn || s.fridayReminder || state.prayerReminder))
          const ReminderHealth(),

        // Data and about
        SectionLabel(t.prayerTitle),
        ListGroup(children: [
          ListRow(
            icon: Icons.location_city_rounded,
            title: t.prayerCity,
            subtitle: state.city == null
                ? t.prayerCityHint
                : (t.isAr ? state.city!.ar : state.city!.en),
            onTap: () => _pickCity(context),
          ),
          if (state.city != null && ReminderService.isSupported)
            SwitchRow(
              title: t.beforePrayerReminder(state.prayerLead),
              subtitle: t.beforePrayerReminderHint,
              value: state.prayerReminder,
              onChanged: (on) async {
                final ok = await state.setPrayer(reminder: on);
                if (!ok && context.mounted) _denied(context, t);
              },
            ),
        ]),
        SectionLabel(t.data),
        ListGroup(children: [
          ListRow(
            icon: Icons.cloud_upload_outlined,
            title: t.backupTitle,
            subtitle: t.backupHint,
            onTap: () async =>
                Sharing.shareJson(await Sharing.backup(), 'taahad-backup.json'),
          ),
          ListRow(
            icon: Icons.cloud_download_outlined,
            title: t.restoreTitle,
            subtitle: t.restoreHint,
            onTap: () => openTaahadFile(context),
          ),
          ListRow(
            icon: Icons.school_outlined,
            title: t.teacherFile,
            subtitle: t.teacherFileHint,
            onTap: () => _sendToTeacher(context),
          ),
          ListRow(
            icon: Icons.restart_alt_rounded,
            title: t.resetProgress,
            titleColor: p.bad,
            trailing: const SizedBox.shrink(),
            onTap: () async {
              final yes = await ask(context,
                  title: t.resetTitle,
                  body: t.resetBody,
                  yes: t.reset,
                  no: t.cancel,
                  danger: true);
              if (!yes) return;
              await state.resetProgress();
              if (context.mounted) {
                notify(ScaffoldMessenger.of(context), t.resetDone);
              }
            },
          ),
        ]),
        SectionLabel(t.about),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.aboutText, style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.s),
              const SizedBox(height: Gap.s),
              Wordmark(width: t.isAr ? 92 : 112, latin: !t.isAr),
              const SizedBox(height: Gap.xs),
              Text('${t.version} 1.5.0',
                  style: theme.textTheme.labelMedium),
            ],
          ),
        ),
      ],
    );
  }
}

void _denied(BuildContext context, Strings t) =>
    notify(ScaffoldMessenger.of(context), t.reminderDenied,
        action: t.openSettings,
        onAction: ReminderService.openSettings,
        seconds: 8);

/// Whether reminders will really arrive: allowed, on time, and when the
/// next one is. Looks again whenever the user comes back from the phone's
/// settings.
class ReminderHealth extends StatefulWidget {
  const ReminderHealth({super.key});

  @override
  State<ReminderHealth> createState() => _ReminderHealthState();
}

class _ReminderHealthState extends State<ReminderHealth>
    with WidgetsBindingObserver {
  bool? _allowed, _exact;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _look(changed: true);
  }

  Future<void> _look({bool changed = false}) async {
    final allowed = await ReminderService.allowed();
    final exact = await ReminderService.exact();
    if (!mounted) return;
    if (changed && (allowed != _allowed || exact != _exact)) {
      await context.read<AppState>().rescheduleReminders();
    }
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _exact = exact;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final next = state.nextDailyReminder;
    if (_allowed == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.m),
      child: ListGroup(children: [
        if (_allowed == false)
          ListRow(
            icon: Icons.notifications_off_outlined,
            titleColor: Palette.of(context).bad,
            title: t.remindersBlocked,
            subtitle: t.remindersBlockedHint,
            onTap: ReminderService.openSettings,
          )
        else ...[
          if (state.settings.reminderOn)
            ListRow(
              icon: Icons.notifications_active_outlined,
              title: next == null || ReminderService.lastError != null
                  ? t.noneScheduled
                  : t.nextReminder(
                      next,
                      MaterialLocalizations.of(context)
                          .formatTimeOfDay(TimeOfDay.fromDateTime(next))),
              subtitle: state.doneToday ? t.skipDoneToday : null,
            ),
          if (_exact == false)
            ListRow(
              icon: Icons.schedule_rounded,
              title: t.exactTitle,
              subtitle: t.exactHint,
              onTap: ReminderService.askExact,
            ),
          ListRow(
            icon: Icons.send_outlined,
            title: t.testReminder,
            subtitle: t.testReminderHint,
            onTap: () async {
              final ok =
                  await ReminderService.test(t.reminderTitle, t.testReminderBody);
              if (!ok && context.mounted) _denied(context, t);
            },
          ),
        ],
      ]),
    );
  }
}

/// A small preview of one style: its background, a card and the accent.
class _StyleSwatch extends StatelessWidget {
  const _StyleSwatch({
    required this.style,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppStyle style;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final current = Palette.of(context);
    final s = Palette.forStyle(style, Theme.of(context).brightness);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(Gap.s),
        decoration: BoxDecoration(
          color: s.bg,
          borderRadius: BorderRadius.circular(Gap.radius),
          border: Border.all(
              color: selected ? current.accent : current.line,
              width: selected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.all(Gap.s),
              decoration: BoxDecoration(
                color: s.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: s.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                      height: 4,
                      width: 34,
                      decoration: BoxDecoration(
                          color: s.muted.withAlpha(110),
                          borderRadius: BorderRadius.circular(2))),
                  Container(
                      height: 10,
                      decoration: BoxDecoration(
                          color: s.accent,
                          borderRadius: BorderRadius.circular(4))),
                ],
              ),
            ),
            const SizedBox(height: Gap.s),
            Text(label,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: s.ink)),
          ],
        ),
      ),
    );
  }
}

/// The same settings icon at the top of every tab.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    return HeaderIconButton(
      icon: Icons.tune_rounded,
      label: t.settingsTitle,
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const SettingsPage())),
    );
  }
}


void _pickReciter(BuildContext context) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
        children: [
          Text(t.reciterTitle, style: Theme.of(ctx).textTheme.titleMedium),
          Text(t.reciterHint, style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: Gap.s),
          for (final r in reciters)
            ChoiceRow(
              selected: state.reciter == r.folder,
              title: t.isAr ? r.ar : r.en,
              onTap: () {
                state.setReciter(r.folder);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    ),
  );
}


void _pickCity(BuildContext context) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (ctx, c) => ListView(
        controller: c,
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
        children: [
          Text(t.prayerCity, style: Theme.of(ctx).textTheme.titleMedium),
          Text(t.prayerMethodNote, style: Theme.of(ctx).textTheme.bodySmall),
          for (var i = 0; i < prayerCities.length; i++)
            ChoiceRow(
              selected: state.prayerCity == i,
              title: t.isAr ? prayerCities[i].ar : prayerCities[i].en,
              onTap: () {
                state.setPrayer(city: i);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    ),
  );
}

Future<void> _sendToTeacher(BuildContext context) async {
  final state = context.read<AppState>();
  final t = state.t;
  final ctrl = TextEditingController(text: state.userName);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => BrandDialog(
      title: t.teacherFile,
      child: TextField(
        controller: ctrl,
        autofocus: true,
        textAlign: TextAlign.center,
        decoration: InputDecoration(hintText: t.yourName),
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(t.send)),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
      ],
    ),
  );
  if (name == null) return;
  await Sharing.shareJson(state.studentReport(name),
      'taahad-${name.isEmpty ? 'student' : name.replaceAll(' ', '-')}.json',
      text: t.teacherShareText);
}

/// Opens a Taahad file: a backup to restore, or a student's file.
Future<void> openTaahadFile(BuildContext context) async {
  final (chosen, f) = await Sharing.pick();
  if (!context.mounted || !chosen) return; // closed without choosing
  await openTaahadData(context, f);
}

/// Opens what a Taahad file holds, wherever it came from.
Future<void> openTaahadData(
    BuildContext context, Map<String, dynamic>? f) async {
  final t = context.read<AppState>().t;
  final messenger = ScaffoldMessenger.of(context);
  if (f == null) {
    notify(messenger, t.notTaahadFile);
    return;
  }
  if (f['kind'] == 'test') {
    final p = Parcel.fromJson(f);
    if (p == null) return notify(messenger, t.notTaahadFile);
    await context.read<AppState>().keepParcel(p);
    if (!context.mounted) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ParcelPage(parcel: p)));
    return;
  }
  if (f['kind'] == 'student') {
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => StudentReportPage(data: f)));
    return;
  }
  final yes = await ask(context,
      title: t.restoreTitle,
      body: t.restoreConfirm,
      yes: t.restoreTitle,
      no: t.cancel,
      danger: true);
  if (!yes) return;
  if (await Sharing.restore(f)) await restartApp();
}
