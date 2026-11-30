import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/realtime/plant_hub.dart';
import '../theme.dart';
import 'cards.dart';

final _local = DateFormat('yyyy-MM-dd HH:mm:ss');
String fmtTime(DateTime? utc) => utc == null ? '-' : _local.format(utc.toLocal());
String fmtDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '${h}h ${m}m' : '${m}m ${s.toString().padLeft(2, '0')}s';
}

String pct(double v) => '${(v * 100).toStringAsFixed(1)}%';

void showError(BuildContext context, Object error) {
  final e = ApiException.from(error);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    backgroundColor: LgColors.fault,
    content: Text(e.toString(), style: const TextStyle(color: Colors.white)),
  ));
}

void showOk(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Renders loading / error / data for an AsyncValue with a retry button.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.builder, this.onRetry});
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => value.when(
        data: builder,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 8),
            Text(ApiException.from(e).toString(), textAlign: TextAlign.center),
            if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
          ]),
        ),
      );
}

/// Clear OFFLINE MODE banner when the real-time link is down (NFR resilience).
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(hubStatusProvider).value ?? HubStatus.connecting;
    if (status == HubStatus.connected) return const SizedBox.shrink();
    final (color, text) = switch (status) {
      HubStatus.offline => (LgColors.fault, 'OFFLINE MODE — server unreachable, retrying automatically. Live data is paused.'),
      HubStatus.reconnecting => (LgColors.warning, 'Reconnecting to the LineGuard server…'),
      _ => (LgColors.inkSoft, 'Connecting to live data…'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(status == HubStatus.offline ? Icons.wifi_off : Icons.sync, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: Color.lerp(color, Colors.black, 0.3), fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}

/// Status badge (kept for existing call sites); same look as [StatusPill].
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => StatusPill(label, color, dense: true);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          ?trailing,
        ]),
      );
}

/// White rounded container for the detail side of master/detail pages.
class PanelCard extends StatelessWidget {
  const PanelCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: LgColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.card)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}

/// Friendly empty state (icon chip + title + hint).
class EmptyPane extends StatelessWidget {
  const EmptyPane({super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconChip(icon, size: 64, color: LgColors.primary),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: LgColors.inkSoft)),
            ],
          ]),
        ),
      );
}

/// List row card with actions. On wide cards the actions sit on the right; on narrow cards they move below the
/// text so titles never get squeezed (ListTile.trailing would shrink the title to a few characters per line).
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.badge,
    this.actions = const [],
    this.color,
    this.onTap,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? badge;
  final List<Widget> actions;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 560;
              final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                DefaultTextStyle.merge(style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600), child: title),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  DefaultTextStyle.merge(style: const TextStyle(fontSize: 13, color: LgColors.inkSoft), child: subtitle!),
                ],
              ]);
              final head = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (leading != null) ...[Padding(padding: const EdgeInsets.only(top: 2), child: leading), const SizedBox(width: 12)],
                Expanded(child: text),
                if (badge != null) ...[const SizedBox(width: 8), badge!],
                if (wide && actions.isNotEmpty) ...[const SizedBox(width: 12), ...actions],
              ]);
              if (wide || actions.isEmpty) return head;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                head,
                const SizedBox(height: 12),
                Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
              ]);
            }),
          ),
        ),
      );
}
