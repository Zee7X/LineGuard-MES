import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

typedef ShiftKey = ({ShiftCode? shift, String? date});

final shiftReportProvider = FutureProvider.autoDispose.family<ShiftReport, ShiftKey>(
    (ref, key) => ref.read(apiProvider).shiftReport(shift: key.shift, date: key.date));

/// FR-7.1 / 7.2: shift summary with one-click PDF / CSV export.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  ShiftCode? _shift;
  DateTime? _date;
  bool _exporting = false;

  ShiftKey get _key => (shift: _shift, date: _date == null ? null : DateFormat('yyyy-MM-dd').format(_date!));

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final bytes = await ref.read(apiProvider).exportShiftReport(format, shift: _key.shift, date: _key.date);
      final name = 'shift-report-${_key.date ?? DateFormat('yyyyMMdd').format(DateTime.now())}-${_shift?.name ?? 'current'}.$format';
      final mime = format == 'pdf' ? 'application/pdf' : 'text/csv';
      final file = XFile.fromData(bytes, name: name, mimeType: mime);
      if (kIsWeb) {
        await file.saveTo(name); // browser download
        if (mounted) showOk(context, 'Downloaded $name');
        return;
      }
      String? path;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final loc = await getSaveLocation(suggestedName: name, acceptedTypeGroups: [XTypeGroup(label: format.toUpperCase(), extensions: [format])]);
        path = loc?.path;
      } else {
        final dir = await getApplicationDocumentsDirectory();
        path = '${dir.path}${Platform.pathSeparator}$name';
      }
      if (path == null) return;
      await file.saveTo(path);
      if (mounted) showOk(context, 'Saved $path');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(shiftReportProvider(_key));
    return ListView(padding: const EdgeInsets.all(8), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(_date == null ? 'Current shift date' : DateFormat('yyyy-MM-dd').format(_date!)),
              onPressed: () async {
                final d = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now(), initialDate: _date ?? DateTime.now());
                if (d != null) setState(() => _date = d);
              },
            ),
            DropdownButton<ShiftCode?>(
              value: _shift,
              items: [
                const DropdownMenuItem(value: null, child: Text('Current shift')),
                for (final s in ShiftCode.values) DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _shift = v),
            ),
            FilledButton.icon(onPressed: _exporting ? null : () => _export('pdf'), icon: const Icon(Icons.picture_as_pdf), label: const Text('Export PDF')),
            OutlinedButton.icon(onPressed: _exporting ? null : () => _export('csv'), icon: const Icon(Icons.table_chart), label: const Text('Export CSV')),
            IconButton(onPressed: () => ref.invalidate(shiftReportProvider(_key)), icon: const Icon(Icons.refresh)),
          ]),
        ),
      ),
      AsyncBody(
        value: report,
        builder: (r) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle('Shift ${r.shift.number} · ${r.date}'),
          Wrap(children: [
            _kpi('Batches', '${r.totalBatches}'),
            _kpi('Actual weight', '${r.totalActualWeightKg.toStringAsFixed(1)} kg'),
            _kpi('PASS', '${r.passCount}', LgColors.running),
            _kpi('HOLD', '${r.holdCount}', LgColors.warning),
            _kpi('REJECT', '${r.rejectCount}', LgColors.fault),
            _kpi('Pending QC', '${r.pendingQcCount}', LgColors.maintenance),
            _kpi('Reject %', '${r.rejectPct.toStringAsFixed(2)}%'),
          ]),
          const SectionTitle('OEE'),
          Card(
            child: DataTable(columns: const [
              DataColumn(label: Text('Machine')),
              DataColumn(label: Text('Availability')),
              DataColumn(label: Text('Performance')),
              DataColumn(label: Text('Quality')),
              DataColumn(label: Text('OEE')),
            ], rows: [
              for (final o in r.oee)
                DataRow(cells: [
                  DataCell(Text(o.machineCode)),
                  DataCell(Text(pct(o.availability))),
                  DataCell(Text(pct(o.performance))),
                  DataCell(Text(pct(o.quality))),
                  DataCell(Text(pct(o.oee), style: const TextStyle(fontWeight: FontWeight.bold))),
                ]),
            ]),
          ),
          const SectionTitle('Downtime Pareto'),
          Card(
            child: Column(children: [
              if (r.pareto.isEmpty) const ListTile(title: Text('No downtime')),
              for (final p in r.pareto)
                ListTile(
                  dense: true,
                  title: Text(p.reason?.name ?? 'UNRESOLVED'),
                  subtitle: LinearProgressIndicator(
                    value: r.pareto.first.totalSec == 0 ? 0 : p.totalSec / r.pareto.first.totalSec,
                    color: LgColors.warning,
                  ),
                  trailing: Text('${p.count}× · ${(p.totalSec / 60).toStringAsFixed(1)} min'),
                ),
            ]),
          ),
          const SectionTitle('Critical alarms'),
          Card(
            child: Column(children: [
              if (r.criticalAlerts.isEmpty) const ListTile(title: Text('None')),
              for (final a in r.criticalAlerts)
                ListTile(
                  dense: true,
                  title: Text('${a.machineCode} ${a.metricName} ${a.recordedValue} > ${a.thresholdValue}'),
                  subtitle: Text(fmtTime(a.createdAtUtc)),
                  trailing: Text(a.isAcknowledged ? 'ACK' : 'NOT ACK'),
                ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _kpi(String label, String value, [Color? color]) => SizedBox(
        width: 170,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Colors.white60)),
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            ]),
          ),
        ),
      );
}
