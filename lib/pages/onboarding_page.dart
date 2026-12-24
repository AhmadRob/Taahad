import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/parcel.dart';
import '../models/portion.dart';
import '../services/reminder_service.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';
import '../widgets/portion_picker.dart';
import '../widgets/aura.dart';

/// First launch: welcome → what you know → daily goal → first revision
/// (with a three-step guide on the real screens).
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.startStep = 0});
  final int startStep;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late int _step = widget.startStep;
  Portion _portion = const Portion();
  int _length = 20;
  bool _remind = false;

  late final _name =
      TextEditingController(text: context.read<AppState>().userName);

  bool _finishing = false;

  /// Saves the choices and opens Today. A reminder problem never blocks
  /// this: the reminder is set up after, and failures only show a note.
  Future<void> _finish(AppState state) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final messenger = ScaffoldMessenger.of(context);
    final t = state.t;
    try {
      await state.setPortion(_portion);
      await state
          .updateSettings(state.settings.copyWith(sessionLength: _length));
    } finally {
      await state.completeOnboarding();
    }
    if (_remind) {
      try {
        final ok = await state.setReminder(on: true, hour: 20, minute: 30);
        if (!ok) {
          notify(messenger, t.reminderDenied);
        }
      } catch (e) {
        notify(messenger, t.reminderFailed);
      }
    }
    try {
      await state.refreshToday();
    } catch (_) {}
  }

  void _next(AppState state) {
    if (_step == 1) {
      state.setUserName(_name.text);
      FocusScope.of(context).unfocus();
    }
    if (_step == 2 && _portion.isEmpty) {
      notify(ScaffoldMessenger.of(context), state.t.pickSomething);
      return;
    }
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _finish(state);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final p = Palette.of(context);

    Widget stepHeader(int i, String title, String hint) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.stepOf(i, 3), style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.xs),
              Text(title, style: theme.textTheme.headlineMedium),
              const SizedBox(height: Gap.xs),
              Text(hint,
                  style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
            ],
          ),
        );

    Widget backButton() => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              Gap.page - 8, Gap.s, Gap.page, 0),
          child: SizedBox(
            width: 40,
            height: 40,
            child: InkResponse(
              onTap: () => setState(() => _step--),
              radius: 22,
              child: Icon(Icons.arrow_back_rounded, color: p.ink),
            ),
          ),
        );

    final Widget body = switch (_step) {
      1 => Column(
          key: const ValueKey('name'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            backButton(),
            stepHeader(1, t.nameTitle, t.nameHint),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: TextField(
                controller: _name,
                maxLength: Parcel.nameMax,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _next(state),
                onChanged: (_) => setState(() {}),
                decoration:
                    InputDecoration(hintText: t.yourName, counterText: ''),
              ),
            ),
          ],
        ),
      2 => Column(
          key: const ValueKey(1),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            backButton(),
            stepHeader(2, t.whatMemorized, t.whatMemorizedHint),
            Expanded(
              child: PortionPicker(
                initial: _portion,
                onChanged: (v) => setState(() => _portion = v),
              ),
            ),
          ],
        ),
      _ => Column(
          key: const ValueKey(2),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            backButton(),
            stepHeader(3, t.goalTitle, t.goalHint),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                children: [
                  for (final n in const [10, 20, 30])
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.s),
                      child: Panel(
                        onTap: () => setState(() => _length = n),
                        color: _length == n ? p.accentSoft : null,
                        borderColor: _length == n ? p.accent : null,
                        padding: const EdgeInsets.all(Gap.l),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t.minutes(n ~/ 2),
                                      style: theme.textTheme.titleMedium),
                                  Text(
                                      n == 20
                                          ? '${t.aboutQuestions(n)}${t.isAr ? '، ' : ', '}${t.goalBeginner}'
                                          : t.aboutQuestions(n),
                                      style: theme.textTheme.bodySmall),
                                ],
                              ),
                            ),
                            DiamondCheck(on: _length == n),
                          ],
                        ),
                      ),
                    ),
                  if (ReminderService.isSupported) ...[
                    const SizedBox(height: Gap.m),
                    Panel(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Gap.l, vertical: Gap.s),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _remind,
                        onChanged: (v) => setState(() => _remind = v),
                        title: Text(t.remindMeDaily),
                        subtitle: Text(t.reminderAt(20, 30)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
    };

    final label = switch (_step) {
      1 => _name.text.trim().isEmpty ? t.skipName : t.next,
      2 => _portion.isEmpty
          ? t.next
          : '${t.next} · ${t.verseCountLabel(_portion.expand().length)}',
      _ => t.startFirst,
    };

    if (_step == 0) {
      return BrandCover(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _Welcome(state: state)),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
              child: FilledButton(
                style: coverButton,
                onPressed: () => _next(state),
                child: Text(t.getStarted),
              ),
            ),
          ),
        ),
      );
    }

    return Aura(
      strength: 1.0,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250), child: body),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: FilledButton(
            onPressed: _finishing ? null : () => _next(state),
            child: Text(label),
          ),
        ),
      ),
    ),
    );
  }
}

/// Welcome, on the brand's green: the name, what the app is, and the
/// three things it does.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final theme = Theme.of(context);
    final isAr = state.settings.lang == 'ar';
    const on = Color(0xFFEAF6F4);
    final steps = [
      (t.step1Title, t.step1Body),
      (t.step2Title, t.step2Body),
      (t.step3Title, t.step3Body),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xxl, Gap.s, Gap.xxl, Gap.xxl),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: on),
            onPressed: () => state.updateSettings(
                state.settings.copyWith(lang: isAr ? 'en' : 'ar')),
            child: Text(isAr ? 'English' : 'العربية'),
          ),
        ),
        const SizedBox(height: Gap.xxl * 1.6),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeInOutCubic,
            builder: (_, v, __) => Wordmark(
                width: isAr ? 200 : 236,
                latin: !isAr,
                color: Colors.white,
                ink: MarkInk.reverse,
                closeness: v),
          ),
        ),
        const SizedBox(height: Gap.xl),
        Text(t.tagline13,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: on, fontSize: 17)),
        const SizedBox(height: Gap.xxl * 1.6),
        for (final (title, body) in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.xl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: DiamondDot(Color(0xFF3C9A8E), size: 18),
                ),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: Colors.white)),
                      Text(body,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: on.withAlpha(205))),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
