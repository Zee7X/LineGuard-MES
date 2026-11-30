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
      _Destination('Dashboard', Icons.dashboard, () => const DashboardPage()),
      _Destination('Alarms', Icons.notifications, () => const AlarmsPage()),
      if (p.productionFloor) _Destination('Weighing', Icons.scale, () => const WeighingPage()),
      _Destination('Downtime', Icons.timer, () => const DowntimePage()),
      if (p.qcQueue) _Destination('QC', Icons.science, () => const QcPage()),
      if (p.reports) _Destination('Reports', Icons.summarize, () => const ReportsPage()),
      if (p.auditRead) _Destination('Audit', Icons.fact_check, () => const AuditPageView()),
      if (p.userAdmin) _Destination('Admin', Icons.admin_panel_settings, () => const AdminPage()),
    ];

/// Role-aware navigation: rail on desktop / landscape tablet, drawer on narrow screens.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // QC inspectors land on their queue.
    final role = ref.read(currentUserProvider)?.role;
    if (role == UserRole.QcInspector) {
      final idx = _destinationsFor(ref.read(permissionsProvider)).indexWhere((d) => d.label == 'QC');
      if (idx >= 0) _index = idx;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider)!;
    final destinations = _destinationsFor(ref.watch(permissionsProvider));
    final index = _index.clamp(0, destinations.length - 1);
    final alarms = ref.watch(activeAlertsProvider).value ?? const [];
    final critical = alarms.any((a) => a.severity == AlertSeverity.CRITICAL);
    final alarmsIndex = destinations.indexWhere((d) => d.label == 'Alarms');

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 720;
      final body = Column(children: [
        const ConnectionBanner(),
        Expanded(child: destinations[index].builder()),
      ]);

      return Scaffold(
        appBar: AppBar(
          title: Text('LineGuard MES · ${destinations[index].label}'),
          actions: [
            Badge(
              isLabelVisible: alarms.isNotEmpty,
              label: Text('${alarms.length}'),
              backgroundColor: critical ? LgColors.fault : LgColors.warning,
              child: IconButton(
                tooltip: 'Active alarms',
                icon: Icon(alarms.isEmpty ? Icons.notifications_none : Icons.notification_important,
                    color: alarms.isEmpty ? null : (critical ? LgColors.fault : LgColors.warning)),
                onPressed: () => setState(() => _index = alarmsIndex),
              ),
            ),
            const SizedBox(width: 12),
            Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${user.fullName} (${user.employeeId})', style: const TextStyle(fontSize: 13)),
              Text('${user.role.label}${user.shift == null ? '' : ' · Shift ${user.shift!.number}'}', style: const TextStyle(fontSize: 11, color: Colors.white60)),
            ]),
            IconButton(
              tooltip: 'Log out',
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
        drawer: wide
            ? null
            : Drawer(
                child: ListView(children: [
                  const DrawerHeader(child: Text('LineGuard MES')),
                  for (var i = 0; i < destinations.length; i++)
                    ListTile(
                      selected: i == index,
                      leading: Icon(destinations[i].icon),
                      title: Text(destinations[i].label),
                      onTap: () {
                        setState(() => _index = i);
                        Navigator.pop(context);
                      },
                    ),
                ]),
              ),
        body: wide
            ? Row(children: [
                NavigationRail(
                  selectedIndex: index,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    for (final d in destinations) NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ])
            : body,
      );
    });
  }
}
