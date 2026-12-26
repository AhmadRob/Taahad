import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'aura.dart';
import 'brand.dart';

/// The last icon of a row, with its drawing (not its empty box) on the
/// row's margin. Icons carry blank space around the drawing: an arrow has a
/// third of its width empty, so its side of a card looked wider than the
/// side where the text starts. [blank] is that space, out of 24.
class EndIcon extends StatelessWidget {
  const EndIcon.arrow({super.key, this.size = 22, this.inset = 0})
      : icon = Icons.chevron_right_rounded,
        blank = 8.2;
  const EndIcon.more({super.key, this.size = 24, this.inset = 0})
      : icon = Icons.expand_more_rounded,
        blank = 6.4;
  const EndIcon.less({super.key, this.size = 24, this.inset = 0})
      : icon = Icons.expand_less_rounded,
        blank = 6.4;

  final IconData icon;
  final double blank, size;

  /// Space to keep: 2 where the row starts with an icon of its own.
  final double inset;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1 - blank / 24 + inset / size,
        heightFactor: 1,
        child: Icon(icon, size: size, color: Palette.of(context).muted),
      );
}

/// Moves a button towards the end of its row by [by], to put its drawing on
/// the margin while the area to touch stays large.
class TowardsEnd extends StatelessWidget {
  const TowardsEnd({super.key, required this.by, required this.child});
  final double by;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(
            Directionality.of(context) == TextDirection.rtl ? -by : by, 0),
        child: child,
      );
}

/// Base card: surface, hairline border, no shadow.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.l),
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(Gap.radius);
    return Material(
      // Light mode: slightly translucent so the soft light shows through.
      // Dark mode: solid, with a hairline, for clear contrast.
      color: color ?? (dark ? p.surface : p.surface.withValues(alpha: 0.82)),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
            color: borderColor ??
                (dark ? p.line : Colors.white.withValues(alpha: 0.85))),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Screen title block. Same top spacing on every screen.
class PageHeader extends StatelessWidget {
  const PageHeader(
      {super.key, required this.title, this.eyebrow, this.subtitle, this.trailing});

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.m, bottom: Gap.xl),
      child: Row(
        crossAxisAlignment:
            trailing != null ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null)
                  Text(eyebrow!, style: theme.textTheme.bodySmall),
                Text(title, style: theme.textTheme.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: Gap.xs),
                  Text(subtitle!,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: Palette.of(context).muted)),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Small grey label above a group.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
          start: Gap.xs, end: Gap.xs, top: Gap.xxl, bottom: Gap.s),
      child: Row(
        children: [
          Expanded(
              child: Text(text, style: Theme.of(context).textTheme.labelMedium)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Rows inside one card, separated by hairlines.
class ListGroup extends StatelessWidget {
  const ListGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        // Rows fill the card, so short text starts at the right (RTL)
        // instead of floating in the middle.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(height: 1, indent: Gap.l, endIndent: Gap.l, color: p.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One tappable row: icon, title, optional subtitle and trailing widget.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.end = Gap.l,
  });

  /// Space after the last item; less when that is a button, whose drawing
  /// sits inside its touch area.
  final double end;
  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(Gap.l, Gap.m, end, Gap.m),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 22, color: titleColor ?? p.accent),
                const SizedBox(width: Gap.m),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: titleColor)),
                    if (subtitle != null)
                      Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                EndIcon.arrow(inset: icon == null ? 0 : 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with a switch, its track on the same margin as the text.
class SwitchRow extends StatelessWidget {
  const SwitchRow(
      {super.key,
      required this.title,
      this.subtitle,
      required this.value,
      this.onChanged});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => ListRow(
        title: title,
        subtitle: subtitle,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        trailing: Switch(
            value: value, onChanged: onChanged, padding: EdgeInsets.zero),
      );
}

/// Numbers side by side in one card, split by hairlines.
class StatStrip extends StatelessWidget {
  const StatStrip({super.key, required this.items});

  /// (value, label)
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Gap.l),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, color: p.line),
              Expanded(
                child: Column(
                  children: [
                    Text(items[i].$1, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(items[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small rounded tag.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? p.accentSoft : p.sunken,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: strong ? p.accent : p.muted)),
    );
  }
}

/// Thin rounded progress bar.
class SlimBar extends StatelessWidget {
  const SlimBar({super.key, required this.value, this.color});
  final double value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: 4,
        backgroundColor: p.line,
        color: color ?? p.accent,
      ),
    );
  }
}

class NavItem {
  final BrandIcon icon;
  final String label;
  const NavItem(this.icon, this.label);
}

/// The bar of the four tabs: icon and name, the open one on mist.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar(
      {super.key, required this.items, required this.index, required this.onTap});

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      minimum: const EdgeInsets.only(bottom: Gap.m),
      child: Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          margin: const EdgeInsets.symmetric(horizontal: Gap.l),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: dark ? p.line : p.surface),
            boxShadow: dark
                ? null
                : [
                    BoxShadow(
                      color: p.headline.withAlpha(28),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    item: items[i],
                    active: i == index,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton(
      {required this.item, required this.active, required this.onTap});
  final NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = active ? p.headline : p.muted;
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.accentSoft.withAlpha(0),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandGlyph(item.icon, color: color),
              const SizedBox(height: 3),
              Text(item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.15),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                      height: 1.3,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The back arrow of a pushed screen, in line with the page's own margin.
class PageBack extends StatelessWidget {
  const PageBack({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Gap.s),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Transform.translate(
            // The arrow sits 12px inside its tap area; line it up.
            offset: Offset(
                Directionality.of(context) == TextDirection.rtl ? 12 : -12, 0),
            child: SizedBox(
              width: 40,
              height: 40,
              child: InkResponse(
                onTap: () => Navigator.of(context).maybePop(),
                radius: 22,
                child: Icon(Icons.arrow_back_rounded,
                    color: Palette.of(context).ink),
              ),
            ),
          ),
        ),
      );
}

/// A screen opened on top of the tabs: back button, title, scrolling body.
class PushedPage extends StatelessWidget {
  const PushedPage(
      {super.key,
      required this.title,
      this.subtitle,
      this.whole = false,
      required this.children});
  final String title;
  final String? subtitle;

  /// Keeps every row built. For a page whose rows look something up first: in
  /// a list they are thrown away off the screen, come back empty, then grow,
  /// and the page jumps under a fast scroll.
  final bool whole;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Aura(
      strength: 0.6,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: whole
            ? SingleChildScrollView(
                padding: _padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  // Each row is painted by itself, as in a list.
                  children: [for (final w in _rows) RepaintBoundary(child: w)],
                ),
              )
            : ListView(padding: _padding, children: _rows),
      ),
    ),
    );
  }

  static const _padding = EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl);

  List<Widget> get _rows => [
        const PageBack(),
        PageHeader(title: title, subtitle: subtitle),
        ...children,
      ];
}

/// Round icon button used in a tab header (Settings).
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton(
      {super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: p.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 21, color: p.ink),
          ),
        ),
      ),
    );
  }
}

/// One step of the first-time guide: a dark note placed right under or
/// above the thing it explains.
class GuideBubble extends StatelessWidget {
  const GuideBubble({
    super.key,
    required this.step,
    required this.text,
    required this.onNext,
    required this.onSkip,
    this.nextLabel,
  });
  final String step;
  final String text;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  final String? nextLabel;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final bg = p.deep;
    final fg = p.onDeep;
    return Container(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.s),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Gap.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text,
              style: theme.textTheme.bodyMedium?.copyWith(color: fg, height: 1.6)),
          Row(
            children: [
              Text(step,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: fg.withAlpha(170))),
              const Spacer(),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(foregroundColor: fg.withAlpha(190)),
                child: Text(_skip(context)),
              ),
              TextButton(
                onPressed: onNext,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(nextLabel ?? _next(context),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _skip(BuildContext c) =>
      Directionality.of(c) == TextDirection.rtl ? 'تخطَّ الجولة' : 'Skip the tour';
  static String _next(BuildContext c) =>
      Directionality.of(c) == TextDirection.rtl ? 'التالي' : 'Next';
}
