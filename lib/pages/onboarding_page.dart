import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/portion.dart';
import '../state/app_state.dart';
import '../widgets/portion_picker.dart';

/// First launch: a short welcome, then choose the memorized portion.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.startStep = 0});
  final int startStep;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late int _step = widget.startStep;
  Portion _portion = const Portion();

  Future<void> _finish(AppState state) async {
    if (_portion.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(state.t.pickSomething)));
      return;
    }
    await state.setPortion(_portion);
    await state.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final p = Palette.of(context);
    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _step == 0
              ? _Welcome(key: const ValueKey(0), state: state)
              : Column(
                  key: const ValueKey(1),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                          Gap.page - 8, Gap.s, Gap.page, 0),
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: InkResponse(
                          onTap: () => setState(() => _step = 0),
                          radius: 22,
                          child: Icon(Icons.arrow_back_rounded, color: p.ink),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          Gap.page, Gap.m, Gap.page, Gap.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.whatMemorized,
                              style: theme.textTheme.headlineMedium),
                          const SizedBox(height: Gap.xs),
                          Text(t.whatMemorizedHint,
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: p.muted)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PortionPicker(
                        initial: _portion,
                        onChanged: (v) => _portion = v,
                      ),
                    ),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: FilledButton(
            onPressed:
                _step == 0 ? () => setState(() => _step = 1) : () => _finish(state),
            child: Text(_step == 0 ? t.getStarted : t.startRevising),
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final isAr = state.settings.lang == 'ar';
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => state.updateSettings(
                state.settings.copyWith(lang: isAr ? 'en' : 'ar')),
            child: Text(isAr ? 'English' : 'العربية'),
          ),
        ),
        const SizedBox(height: Gap.xxl * 1.5),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset('assets/icon-1024.png', width: 64, height: 64),
          ),
        ),
        const SizedBox(height: Gap.xl),
        Text(t.appName, style: theme.textTheme.headlineMedium?.copyWith(fontSize: 36)),
        const SizedBox(height: Gap.s),
        Text(t.tagline,
            style: theme.textTheme.bodyLarge?.copyWith(color: p.muted)),
        const SizedBox(height: Gap.xxl * 1.5),
        for (final (icon, text) in [
          (Icons.bookmark_outline_rounded, t.featurePortion),
          (Icons.quiz_outlined, t.featureQuiz),
          (Icons.grid_view_outlined, t.featureSchedule),
          (Icons.compare_arrows_rounded, t.featureSimilar),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.l),
            child: Row(
              children: [
                Icon(icon, size: 22, color: p.accent),
                const SizedBox(width: Gap.m),
                Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}
