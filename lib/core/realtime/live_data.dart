import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/lineguard_api.dart';
import '../api/models.dart';
import '../config.dart';
import 'plant_hub.dart';

/// Machines + latest telemetry, kept current by SignalR.
class MachinesNotifier extends AsyncNotifier<List<MachineOverview>> {
  @override
  Future<List<MachineOverview>> build() async {
    final hub = ref.watch(plantHubProvider);
    final subs = <StreamSubscription<Object?>>[];
    if (hub != null) {
      subs.add(hub.telemetry.stream.listen(_onTelemetry));
      subs.add(hub.machines.stream.listen(_onMachine));
      subs.add(hub.alerts.stream.listen((_) => _refreshCounts()));
      subs.add(hub.downtimes.stream.listen((_) => _refreshCounts()));
      // Re-sync after reconnect: events may have been missed while offline.
      subs.add(hub.statusStream.where((s) => s == HubStatus.connected).listen((_) => _refreshCounts()));
    }
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return ref.read(apiProvider).machines();
  }

  void _onTelemetry(Telemetry t) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final m in list)
        if (m.machine.id == t.machineId)
          MachineOverview(m.machine.copyWithStatus(t.state), t, m.openAlerts, m.hasOpenDowntime)
        else
          m,
    ]);
  }

  void _onMachine(Machine machine) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final m in list)
        if (m.machine.id == machine.id) MachineOverview(machine, m.latest, m.openAlerts, m.hasOpenDowntime) else m,
    ]);
  }

  Timer? _debounce;
  void _refreshCounts() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        state = AsyncData(await ref.read(apiProvider).machines());
      } catch (_) {
        // keep last known state while offline
      }
    });
  }
}

final machinesProvider = AsyncNotifierProvider<MachinesNotifier, List<MachineOverview>>(MachinesNotifier.new);

/// Rolling 60-second telemetry window per machine for the live charts (FR-3.2).
class TelemetryWindowNotifier extends Notifier<Map<String, List<Telemetry>>> {
  @override
  Map<String, List<Telemetry>> build() {
    final hub = ref.watch(plantHubProvider);
    final sub = hub?.telemetry.stream.listen(_add);
    ref.onDispose(() => sub?.cancel());
    return {};
  }

  Future<void> preload(String machineId) async {
    if ((state[machineId]?.length ?? 0) > 5) return;
    try {
      final history = await ref.read(apiProvider).telemetry(machineId, minutes: 1);
      state = {...state, machineId: _trim([...history, ...?state[machineId]])};
    } catch (_) {}
  }

  void _add(Telemetry t) {
    state = {...state, t.machineId: _trim([...?state[t.machineId], t])};
  }

  static List<Telemetry> _trim(List<Telemetry> list) {
    if (list.isEmpty) return list;
    final cutoff = list.last.recordedAtUtc.subtract(const Duration(seconds: AppConfig.chartWindowSeconds));
    return list.where((t) => !t.recordedAtUtc.isBefore(cutoff)).toList();
  }
}

final telemetryWindowProvider =
    NotifierProvider<TelemetryWindowNotifier, Map<String, List<Telemetry>>>(TelemetryWindowNotifier.new);

/// Live scale readings by machine id.
class ScaleNotifier extends Notifier<Map<String, ScaleReading>> {
  @override
  Map<String, ScaleReading> build() {
    final hub = ref.watch(plantHubProvider);
    final sub = hub?.scale.stream.listen((r) => state = {...state, r.machineId: r});
    ref.onDispose(() => sub?.cancel());
    return {};
  }

  void put(ScaleReading r) => state = {...state, r.machineId: r};
}

final scaleProvider = NotifierProvider<ScaleNotifier, Map<String, ScaleReading>>(ScaleNotifier.new);

/// Unacknowledged alarms (FR-3.3). New alarms trigger an audible alert.
class ActiveAlertsNotifier extends AsyncNotifier<List<AlertEvent>> {
  @override
  Future<List<AlertEvent>> build() async {
    final hub = ref.watch(plantHubProvider);
    final subs = <StreamSubscription<Object?>>[];
    if (hub != null) {
      subs.add(hub.alerts.stream.listen(_onAlert));
      subs.add(hub.statusStream.where((s) => s == HubStatus.connected).listen((_) => ref.invalidateSelf()));
    }
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return ref.read(apiProvider).alerts(unacknowledged: true);
  }

  void _onAlert(AlertEvent a) {
    final list = [...?state.value]..removeWhere((x) => x.id == a.id);
    if (!a.isAcknowledged) {
      list.insert(0, a);
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
    state = AsyncData(list);
  }

  Future<void> acknowledge(String id, String notes) async {
    final acked = await ref.read(apiProvider).acknowledgeAlert(id, notes);
    _onAlert(acked);
  }
}

final activeAlertsProvider = AsyncNotifierProvider<ActiveAlertsNotifier, List<AlertEvent>>(ActiveAlertsNotifier.new);

/// Downtime tickets (open first), updated live.
class DowntimeNotifier extends AsyncNotifier<List<Downtime>> {
  @override
  Future<List<Downtime>> build() async {
    final hub = ref.watch(plantHubProvider);
    final sub = hub?.downtimes.stream.listen(_upsert);
    ref.onDispose(() => sub?.cancel());
    return ref.read(apiProvider).downtimes(take: 50);
  }

  void _upsert(Downtime d) {
    final list = [...?state.value]..removeWhere((x) => x.id == d.id);
    list.insert(0, d);
    state = AsyncData(list);
  }

  Future<void> resolve(String id, DowntimeReason reason, String notes) async {
    _upsert(await ref.read(apiProvider).resolveDowntime(id, reason, notes));
  }
}

final downtimeProvider = AsyncNotifierProvider<DowntimeNotifier, List<Downtime>>(DowntimeNotifier.new);

/// Emits whenever any batch changes (used to refresh order lists and the QC queue without polling).
final batchEventsProvider = StreamProvider<BatchSummary>((ref) {
  final hub = ref.watch(plantHubProvider);
  return hub?.batches.stream ?? const Stream.empty();
});
