import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
                      padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                      child: IconButton(
                        onPressed: () => setState(() => _step = 0),
                        icon: const BackButtonIcon(),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                      child: Text(t.whatMemorized,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: Text(t.whatMemorizedHint,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant)),
                    ),
                    Expanded(
                      child: PortionPicker(
                        initial: _portion,
                        onChanged: (p) => _portion = p,
                      ),
                    ),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _step == 0
                ? () => setState(() => _step = 1)
                : () => _finish(state),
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
    final scheme = theme.colorScheme;
    final isAr = state.settings.lang == 'ar';
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => state.updateSettings(
                state.settings.copyWith(lang: isAr ? 'en' : 'ar')),
            child: Text(isAr ? 'English' : 'العربية'),
          ),
        ),
        const SizedBox(height: 40),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Icon(Icons.menu_book_rounded,
              color: scheme.onPrimary, size: 34),
          ),
        ),
        const SizedBox(height: 28),
        Text(t.appName,
            style: theme.textTheme.displaySmall
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(t.tagline,
            style: theme.textTheme.titleMedium
                ?.copyWith(color: scheme.onSurfaceVariant, height: 1.6)),
        const SizedBox(height: 40),
        _Feature(icon: Icons.bookmark_added_outlined, text: t.featurePortion),
        _Feature(icon: Icons.quiz_outlined, text: t.featureQuiz),
        _Feature(icon: Icons.event_repeat_outlined, text: t.featureSchedule),
        _Feature(icon: Icons.insights_outlined, text: t.featureProgress),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon,
                size: 20, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}
