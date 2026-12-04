import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../core/format.dart';
import '../core/insights.dart';
import '../core/store.dart';
import 'theme.dart';

class AppScope extends InheritedNotifier<Store> {
  const AppScope({super.key, required Store store, required super.child})
      : super(notifier: store);
  static Store of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

Store storeOf(BuildContext c) => AppScope.of(c);

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 900;

Color mutedOf(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? const Color(0xFF9DB0AE) : Palette.muted;

/// Outlined, flat card used across the app.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final card = Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
    return card;
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label, required this.value, this.color, this.sub, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 20, color: c),
          ),
          const Spacer(),
          if (sub != null) Text(sub!, style: TextStyle(fontSize: 12, color: mutedOf(context))),
        ]),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 13, color: mutedOf(context))),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.hint, this.action});
  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: mutedOf(context)),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: mutedOf(context))),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Palette.good;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
    );
  }
}

class PageShell extends StatelessWidget {
  const PageShell({super.key, required this.title, this.subtitle, required this.child, this.actions, this.fab, this.leading, this.maxWidth = 1100});
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget>? actions;
  final Widget? fab;
  final Widget? leading;
  final double maxWidth;
  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: canPop,
        leading: leading,
        toolbarHeight: subtitle == null ? 64 : 72,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title),
          if (subtitle != null)
            Text(subtitle!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: mutedOf(context))),
        ]),
        actions: [...?actions, const SizedBox(width: 8)],
      ),
      floatingActionButton: fab,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      ),
    );
  }
}

/// Adaptive grid that never overflows (used for KPI tiles).
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.minWidth = 160, this.gap = 12});
  final List<Widget> children;
  final double minWidth;
  final double gap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final cols = math.max(1, ((box.maxWidth + gap) / (minWidth + gap)).floor());
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      });
}

// --------------------------------------------------------------- charts

class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.points, this.height = 150, this.highlightLast = true, this.labelEvery = 1, this.secondary});
  final List<DayPoint> points;
  final double height;
  final bool highlightLast;
  final int labelEvery;
  final List<DayPoint>? secondary; // drawn as lighter forecast bars after points
  @override
  Widget build(BuildContext context) {
    final all = [...points, ...?secondary];
    final maxV = all.fold<int>(1, (a, p) => math.max(a, p.value));
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < all.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (all.length <= 10)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(compact(all[i].value),
                          style: TextStyle(fontSize: 10, color: mutedOf(context))),
                    ),
                  Container(
                    height: math.max(3, (height - 36) * all[i].value / maxV),
                    decoration: BoxDecoration(
                      color: i >= points.length
                          ? cs.secondary.withValues(alpha: 0.35)
                          : (highlightLast && i == points.length - 1 ? cs.secondary : cs.primary.withValues(alpha: 0.85)),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 14,
                    child: (i % labelEvery == 0)
                        ? Text(all[i].day.day.toString().padLeft(2, '0').let(digits),
                            style: TextStyle(fontSize: 10, color: mutedOf(context)))
                        : null,
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// 12.4k style short numbers from cents.
String compact(int cents) {
  final v = cents / 100;
  if (v.abs() >= 1e6) return digits('${(v / 1e6).toStringAsFixed(1)}M');
  if (v.abs() >= 1e3) return digits('${(v / 1e3).toStringAsFixed(v.abs() >= 1e4 ? 0 : 1)}k');
  return digits(v.toStringAsFixed(0));
}

class ShareBars extends StatelessWidget {
  const ShareBars({super.key, required this.items});
  final List<MapEntry<String, int>> items;
  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (a, e) => a + e.value);
    final maxV = items.fold<int>(1, (a, e) => math.max(a, e.value));
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      for (final e in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text(e.key, overflow: TextOverflow.ellipsis)),
              Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(
                width: 52,
                child: Text(total == 0 ? '' : pct(e.value / total * 100),
                    textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: mutedOf(context))),
              ),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: e.value / maxV,
                minHeight: 6,
                backgroundColor: cs.primary.withValues(alpha: 0.08),
                color: cs.primary,
              ),
            ),
          ]),
        ),
    ]);
  }
}

// --------------------------------------------------------------- dialogs

Future<DateTime?> pickDate(BuildContext c, DateTime initial) => showDatePicker(
      context: c,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

void toast(BuildContext c, String msg, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Palette.bad : Palette.tealDark,
    ));
}

Future<bool> confirm(BuildContext c, String title, {String? body, String? yes, bool danger = false}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('إلغاء', 'Cancel'))),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Palette.bad) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes ?? t('تأكيد', 'Confirm')),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Labeled text field with consistent spacing.
class Field extends StatelessWidget {
  const Field(this.label, this.controller, {super.key, this.keyboard, this.hint, this.maxLines = 1, this.onChanged, this.suffix, this.autofocus = false});
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final String? hint;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final bool autofocus;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          onChanged: onChanged,
          autofocus: autofocus,
          decoration: InputDecoration(labelText: label, hintText: hint, suffixIcon: suffix),
        ),
      );
}

bool get isWebBuild => kIsWeb;
