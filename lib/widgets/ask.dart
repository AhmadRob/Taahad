import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'brand.dart';
import 'mark.dart';

/// Every question, message and list of choices in the app comes from here,
/// so they all wear the same clothes in every theme.

/// A question with two answers. True when the user says yes.
/// [stay] puts the weight on not going ahead (leaving a session);
/// [danger] colours the answer that deletes something.
Future<bool> ask(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  required String no,
  bool danger = false,
  bool stay = false,
  double? closeness,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final p = Palette.of(ctx);
        final yesButton = stay
            ? TextButton(
                onPressed: () => Navigator.pop(ctx, true), child: Text(yes))
            : FilledButton(
                style: danger
                    ? FilledButton.styleFrom(
                        backgroundColor: p.bad, foregroundColor: p.surface)
                    : null,
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(yes));
        final noButton = stay
            ? FilledButton(
                onPressed: () => Navigator.pop(ctx, false), child: Text(no))
            : TextButton(
                onPressed: () => Navigator.pop(ctx, false), child: Text(no));
        return BrandDialog(
          title: title,
          body: body,
          closeness: closeness,
          actions: stay ? [noButton, yesButton] : [yesButton, noButton],
        );
      },
    ) ??
    false;

/// The box itself: title, a line or a field, and answers one under the
/// other, wide enough for the thumb.
class BrandDialog extends StatelessWidget {
  const BrandDialog(
      {super.key,
      required this.title,
      this.body,
      this.child,
      this.closeness,
      required this.actions});
  final String title;
  final String? body;
  final Widget? child;

  /// Shows the two dots this close (leaving before they have met).
  final double? closeness;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xxl, Gap.xl, Gap.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (closeness != null) ...[
                Center(
                  child: TaahadMark(
                      from: 0, closeness: closeness!, apart: 2.4, width: 120,
                      duration: const Duration(milliseconds: 600)),
                ),
                const SizedBox(height: Gap.l),
              ],
              Text(title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge),
              if (body != null) ...[
                const SizedBox(height: Gap.s),
                Text(body!,
                    textAlign: TextAlign.center,
                    style:
                        theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
              ],
              if (child != null) ...[const SizedBox(height: Gap.l), child!],
              const SizedBox(height: Gap.xl),
              for (final (i, a) in actions.indexed) ...[
                if (i > 0) const SizedBox(height: Gap.xs),
                a,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A short message at the bottom. It always leaves by itself, also when it
/// carries a button, and a new one replaces the old at once.
void notify(ScaffoldMessengerState messenger, String text,
    {String? action, VoidCallback? onAction, int seconds = 4}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: seconds),
      persist: false,
      content: Row(
        children: [
          const DiamondDot(Color(0xFF62BBB0), size: 12),
          const SizedBox(width: Gap.m),
          Expanded(child: Text(text)),
        ],
      ),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}

/// One choice in a list, with the diamond that fills when it is chosen.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow(
      {super.key,
      required this.title,
      this.subtitle,
      required this.selected,
      required this.onTap});
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? p.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(Gap.radiusButton),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (subtitle != null)
                        Text(subtitle!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                DiamondCheck(on: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
