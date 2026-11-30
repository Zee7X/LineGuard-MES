import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/models.dart';
import '../core/auth/auth_controller.dart';
import '../core/realtime/live_data.dart';
import '../features/admin/admin_page.dart';
import '../features/alarms/alarms_page.dart';
import '../features/audit/audit_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/downtime/downtime_page.dart';
import '../features/qc/qc_page.dart';
import '../features/reports/reports_page.dart';
import '../features/weighing/weighing_page.dart';
import 'theme.dart';
import 'widgets/common.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.builder);
  final String label;
  final IconData icon;
  final Widget Function() builder;
}

List<_Destination> _destinationsFor(Permissions p) => [
      _Destination('Dashboard', Icons.grid_view_rounded, () => const DashboardPage()),
      if (p.qcQueue) _Destination('QC', Icons.science_outlined, () => const QcPage()),
      if (p.productionFloor) _Destination('Weighing', Icons.scale_outlined, () => const WeighingPage()),
      _Destination('Alarms', Icons.notifications_none_rounded, () => const AlarmsPage()),
      _Destination('Downtime', Icons.timer_outlined, () => const DowntimePage()),
      if (p.reports) _Destination('Reports', Icons.description_outlined, () => const ReportsPage()),
      if (p.auditRead) _Destination('Audit', Icons.fact_check_outlined, () => const AuditPageView()),
      if (p.userAdmin) _Destination('Admin', Icons.admin_panel_settings_outlined, () => const AdminPage()),
    ];

/// Breakpoints: phone < 600 (bottom navigation), tablet/desktop >= 600 (floating icon sidebar).
class Breakpoints {
  static const phone = 600.0;
  static const desktop = 1100.0;
}

/// Role-aware app shell in the "bento" style: floating icon sidebar, welcome header with search, alarms bell and
/// avatar menu; on phones a floating bottom bar with a "More" sheet.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, this.initialPage});

  /// Destination label to open first (defaults to the role's home page).
  final String? initialPage;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // QC inspectors land on their queue.
    final start = widget.initialPage ?? (ref.read(currentUserProvider)?.role == UserRole.QcInspector ? 'QC' : null);
    if (start != null) {
      final idx = _destinationsFor(ref.read(permissionsProvider)).indexWhere((d) => d.label == start);
      if (idx >= 0) _index = idx;
    }
  }

  void _go(String label) {
    final idx = _destinationsFor(ref.read(permissionsProvider)).indexWhere((d) => d.label == label);
    if (idx >= 0) setState(() => _index = idx);
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinationsFor(ref.watch(permissionsProvider));
    final index = _index.clamp(0, destinations.length - 1);
    final page = destinations[index];

    return LayoutBuilder(builder: (context, c) {
      final phone = c.maxWidth < Breakpoints.phone;
      final pad = phone ? 12.0 : 18.0;

      final content = Padding(
        padding: EdgeInsets.fromLTRB(phone ? pad : 0, pad, pad, phone ? 0 : pad),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _TopBar(
            title: page.label,
            compact: phone || c.maxWidth < Breakpoints.desktop,
            destinations: destinations,
            onNavigate: _go,
          ),
          SizedBox(height: phone ? 10 : 16),
          const ConnectionBanner(),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(LgRadius.card),
              child: KeyedSubtree(key: ValueKey(page.label), child: page.builder()),
            ),
          ),
        ]),
      );

      if (phone) {
        return Scaffold(
          body: SafeArea(bottom: false, child: content),
          bottomNavigationBar: _BottomBar(destinations: destinations, index: index, onSelect: (i) => setState(() => _index = i)),
        );
      }

      return Scaffold(
        body: SafeArea(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: EdgeInsets.all(pad),
              child: _SideBar(destinations: destinations, index: index, onSelect: (i) => setState(() => _index = i)),
            ),
            Expanded(child: content),
          ]),
        ),
      );
    });
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({required this.destinations, required this.index, required this.onSelect});
  final List<_Destination> destinations;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        width: 76,
        decoration: BoxDecoration(color: LgColors.surface, borderRadius: BorderRadius.circular(40)),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          const _Logo(),
          const SizedBox(height: 28),
          Expanded(
            child: SingleChildScrollView(
              child: Column(children: [
                for (var i = 0; i < destinations.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _NavButton(
                      icon: destinations[i].icon,
                      label: destinations[i].label,
                      selected: i == index,
                      onTap: () => onSelect(i),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}

class _Logo extends StatelessWidget {
  const _Logo({this.size = 50});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: LgColors.primary, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(Icons.precision_manufacturing_rounded, color: Colors.white, size: size * 0.55),
      );
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        preferBelow: false,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkResponse(
            onTap: onTap,
            radius: 28,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? LgColors.ink : Colors.transparent,
                border: Border.all(color: selected ? LgColors.ink : LgColors.line),
              ),
              child: Icon(icon, color: selected ? Colors.white : LgColors.ink, size: 22),
            ),
          ),
        ),
      );
}

/// Phone navigation: floating pill bar with the first four destinations and a "More" sheet.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.destinations, required this.index, required this.onSelect});
  final List<_Destination> destinations;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final primary = destinations.length <= 5 ? destinations.length : 4;
    final hasMore = destinations.length > primary;
    final inMore = index >= primary;

    Widget item(IconData icon, String label, bool selected, VoidCallback onTap) => Expanded(
          child: InkResponse(
            onTap: onTap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(color: selected ? LgColors.ink : Colors.transparent, borderRadius: BorderRadius.circular(LgRadius.pill)),
                child: Icon(icon, size: 22, color: selected ? Colors.white : LgColors.ink),
              ),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w400), overflow: TextOverflow.ellipsis),
            ]),
          ),
        );

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: LgColors.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: Row(children: [
          for (var i = 0; i < primary; i++) item(destinations[i].icon, destinations[i].label, i == index, () => onSelect(i)),
          if (hasMore)
            item(inMore ? destinations[index].icon : Icons.more_horiz_rounded, inMore ? destinations[index].label : 'More', inMore, () async {
              final picked = await showModalBottomSheet<int>(
                context: context,
                showDragHandle: true,
                backgroundColor: LgColors.surface,
                builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = primary; i < destinations.length; i++)
                      ListTile(
                        leading: Icon(destinations[i].icon),
                        title: Text(destinations[i].label),
                        selected: i == index,
                        onTap: () => Navigator.pop(ctx, i),
                      ),
                    const SizedBox(height: 8),
                  ]),
                ),
              );
              if (picked != null) onSelect(picked);
            }),
        ]),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.title, required this.compact, required this.destinations, required this.onNavigate});
  final String title;
  final bool compact;
  final List<_Destination> destinations;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    final alarms = ref.watch(activeAlertsProvider).value ?? const [];
    final critical = alarms.any((a) => a.severity == AlertSeverity.CRITICAL);
    final firstName = user.fullName.split(' ').first;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.phone;

    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title == 'Dashboard' ? (phone ? 'Hi, $firstName' : 'Welcome back, ${user.fullName}') : title,
          style: TextStyle(fontSize: phone ? 20 : 26, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
      Text('${user.role.label}${user.shift == null ? '' : ' · Shift ${user.shift!.number}'} · ${user.employeeId}',
          style: const TextStyle(color: LgColors.inkSoft, fontSize: 13)),
    ]);

    return Row(children: [
      if (phone) ...[const _Logo(size: 40), const SizedBox(width: 12)],
      Expanded(child: heading),
      if (!phone) ...[
        _SearchBox(compact: compact, destinations: destinations, onNavigate: onNavigate),
        const SizedBox(width: 10),
      ],
      _CircleButton(
        tooltip: 'Active alarms',
        badge: alarms.isEmpty ? null : '${alarms.length}',
        badgeColor: critical ? LgColors.fault : LgColors.warning,
        icon: alarms.isEmpty ? Icons.notifications_none_rounded : Icons.notifications_active_outlined,
        onTap: () => onNavigate('Alarms'),
      ),
      const SizedBox(width: 10),
      _Avatar(user: user),
    ]);
  }
}

class _SearchBox extends ConsumerWidget {
  const _SearchBox({required this.compact, required this.destinations, required this.onNavigate});
  final bool compact;
  final List<_Destination> destinations;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SearchAnchor(
      viewBackgroundColor: LgColors.surface,
      viewShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.card)),
      viewHintText: 'Search pages or machines (e.g. MX-01)',
      builder: (context, controller) => compact
          ? _CircleButton(tooltip: 'Search', icon: Icons.search_rounded, onTap: controller.openView)
          : InkWell(
              borderRadius: BorderRadius.circular(LgRadius.pill),
              onTap: controller.openView,
              child: Container(
                width: 260,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: LgColors.surface, borderRadius: BorderRadius.circular(LgRadius.pill)),
                child: const Row(children: [
                  Icon(Icons.search_rounded, color: LgColors.inkSoft, size: 20),
                  SizedBox(width: 10),
                  Text('Search', style: TextStyle(color: LgColors.inkSoft)),
                ]),
              ),
            ),
      suggestionsBuilder: (context, controller) {
        final q = controller.text.trim().toLowerCase();
        final machines = ref.read(machinesProvider).value ?? const [];
        return [
          for (final d in destinations)
            if (q.isEmpty || d.label.toLowerCase().contains(q))
              ListTile(
                leading: Icon(d.icon),
                title: Text(d.label),
                onTap: () {
                  controller.closeView(null);
                  onNavigate(d.label);
                },
              ),
          for (final m in machines)
            if (q.isNotEmpty && ('${m.machine.code} ${m.machine.name} ${m.machine.lineArea}').toLowerCase().contains(q))
              ListTile(
                leading: Icon(Icons.precision_manufacturing_outlined, color: LgColors.forState(m.machine.status)),
                title: Text('${m.machine.code} · ${m.machine.name}'),
                subtitle: Text('Line ${m.machine.lineArea} · ${m.machine.status.name}'),
                onTap: () {
                  controller.closeView(null);
                  ref.read(selectedMachineProvider.notifier).select(m.machine.id);
                  onNavigate('Dashboard');
                },
              ),
        ];
      },
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.tooltip, required this.icon, required this.onTap, this.badge, this.badgeColor});
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Badge(
          isLabelVisible: badge != null,
          label: Text(badge ?? ''),
          backgroundColor: badgeColor,
          offset: const Offset(-2, 2),
          child: Material(
            color: LgColors.surface,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 48, height: 48, child: Icon(icon, color: badge != null ? badgeColor : LgColors.ink)),
            ),
          ),
        ),
      );
}

class _Avatar extends ConsumerWidget {
  const _Avatar({required this.user});
  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initials = user.fullName.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0]).join().toUpperCase();
    return PopupMenuButton<String>(
      tooltip: 'Account',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: LgColors.surface,
      onSelected: (v) {
        if (v == 'logout') ref.read(authControllerProvider.notifier).logout();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w600, color: LgColors.ink)),
            Text('${user.employeeId} · ${user.role.label}${user.shift == null ? '' : ' · Shift ${user.shift!.number}'}',
                style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout_rounded, size: 18), SizedBox(width: 10), Text('Log out')])),
      ],
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: [Color(0xFFFFB86B), Color(0xFFFF7A59)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
