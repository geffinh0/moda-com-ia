import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../tokens.dart';

/// Small uppercase label above editorial headings.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  // Digital Couture: an italic note in the display face, never caps-and-tracking.
  Widget build(BuildContext context) => Text(
    text,
    style: display(17, italic: true, color: color ?? AppColors.accent, height: 1.2),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.eyebrow, this.action, this.onAction});
  final String title;
  final String? eyebrow;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.xl, bottom: Space.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: 4)],
              Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
            ],
          ),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

/// Paper surface with a hairline border — the default content container (no floating shadows).
class Surface extends StatelessWidget {
  const Surface({super.key, required this.child, this.padding = const EdgeInsets.all(Space.lg), this.color, this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radii.md),
      side: BorderSide(color: AppColors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});
  final String? message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Space.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
          if (message != null) ...[
            const SizedBox(height: Space.lg),
            Text(message!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action, this.onAction, this.secondary});
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final Widget? secondary;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.xxl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(color: AppColors.raised, shape: BoxShape.circle),
          child: Icon(icon, color: AppColors.inkStrong, size: 30),
        ),
        const SizedBox(height: Space.lg),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: Space.sm),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
        ),
        if (action != null) ...[const SizedBox(height: Space.xl), FilledButton(onPressed: onAction, child: Text(action!))],
        if (secondary != null) ...[const SizedBox(height: Space.sm), secondary!],
      ],
    ),
  );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final e = ApiClient.toApiException(error);
    return EmptyState(
      icon: e.isOffline ? LucideIcons.wifiOff : LucideIcons.triangleAlert,
      title: e.isOffline ? 'Você está sem conexão' : 'Algo não saiu como esperado',
      message: e.message,
      action: onRetry == null ? null : 'Tentar de novo',
      onAction: onRetry,
    );
  }
}

/// Renders loading / error / data for an AsyncValue with consistent states.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.data, this.onRetry, this.loading});
  final AsyncValue<T> value;
  final Widget Function(T) data;
  final VoidCallback? onRetry;
  final String? loading;
  @override
  Widget build(BuildContext context) => value.when(
    data: data,
    loading: () => LoadingView(message: loading),
    error: (e, _) => ErrorView(error: e, onRetry: onRetry),
    skipLoadingOnRefresh: true,
  );
}

/// Inline notice. Meaning is carried by icon + text, never by color alone.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.kind = NoticeKind.info, this.title});
  final String text;
  final String? title;
  final NoticeKind kind;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      NoticeKind.info => (AppColors.raised, AppColors.inkStrong, LucideIcons.info),
      NoticeKind.warning => (AppColors.warningTint, AppColors.warning, LucideIcons.triangleAlert),
      NoticeKind.error => (AppColors.errorTint, AppColors.error, LucideIcons.circleAlert),
      NoticeKind.success => (AppColors.raised, AppColors.success, LucideIcons.circleCheck),
    };
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radii.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title!,
                    style: ui(14, weight: FontWeight.w700, color: fg),
                  ),
                Text(text, style: ui(14, color: AppColors.ink, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum NoticeKind { info, warning, error, success }

/// "Confiança: média" — text label plus dots (not color-only).
class ConfidenceBadge extends StatelessWidget {
  const ConfidenceBadge(this.level, {super.key});
  final String? level;
  @override
  Widget build(BuildContext context) {
    final n = switch (level) {
      'alta' => 3,
      'media' => 2,
      _ => 1,
    };
    final label = switch (level) {
      'alta' => 'alta',
      'media' => 'média',
      _ => 'baixa',
    };
    return Semantics(
      label: 'Confiança $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.outline),
          borderRadius: const BorderRadius.all(Radii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.only(right: 3),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < n ? AppColors.accent : Colors.transparent,
                  border: Border.all(color: AppColors.accent),
                ),
              ),
            const SizedBox(width: 4),
            Text(
              'Confiança $label',
              style: ui(12, weight: FontWeight.w600, color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Multi- or single-select chip group with accessible labels.
class ChoiceWrap extends StatelessWidget {
  const ChoiceWrap({super.key, required this.options, required this.selected, required this.onChanged, this.single = false});
  final List<(String, String)> options; // (key, label)
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool single;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.sm,
    runSpacing: Space.sm,
    children: [
      for (final (key, label) in options)
        FilterChip(
          label: Text(label),
          selected: selected.contains(key),
          onSelected: (v) {
            final next = single ? <String>{} : {...selected};
            v ? next.add(key) : next.remove(key);
            onChanged(next);
          },
        ),
    ],
  );
}

class ColorDot extends StatelessWidget {
  const ColorDot(this.hex, {super.key, this.size = 18, this.label});
  final String hex;
  final double size;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: hexColor(hex),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.outline, width: 1),
      ),
    ),
  );
}

void showMessage(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<void> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
  } catch (e) {
    if (context.mounted) showMessage(context, ApiClient.toApiException(e).message);
  }
}

/// Close the current screen; if it was opened with `go` (nothing to pop), go to [fallback].
void leave(BuildContext context, [String fallback = '/hoje']) {
  final router = GoRouter.of(context);
  router.canPop() ? router.pop() : router.go(fallback);
}
