import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/esign_dialog.dart';

final openOrdersProvider = FutureProvider.autoDispose<List<BatchSummary>>((ref) {
  ref.watch(batchEventsProvider); // reload when any batch changes
  return ref.read(apiProvider).batches(status: BatchStatus.PENDING_WEIGHING);
});

final recentBatchesProvider = FutureProvider.autoDispose<List<BatchSummary>>((ref) async {
  ref.watch(batchEventsProvider);
  final all = await ref.read(apiProvider).batches(take: 30);
  return all.where((b) => b.status != BatchStatus.PENDING_WEIGHING).toList();
});

/// FR-4.1..4.4: production orders, live scale, atomic weight capture with tolerance override.
class WeighingPage extends ConsumerStatefulWidget {
  const WeighingPage({super.key});

  @override
  ConsumerState<WeighingPage> createState() => _WeighingPageState();
}

class _WeighingPageState extends ConsumerState<WeighingPage> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(openOrdersProvider);
    final perms = ref.watch(permissionsProvider);

    return LayoutBuilder(builder: (context, c) {
      final list = ListView(padding: EdgeInsets.zero, children: [
        SectionTitle('Open production orders', trailing: perms.createOrder
            ? FilledButton.icon(onPressed: _createOrder, icon: const Icon(Icons.add), label: const Text('New order'))
            : null),
        AsyncBody(
          value: orders,
          onRetry: () => ref.invalidate(openOrdersProvider),
          builder: (list) => list.isEmpty
              ? const Card(child: ListTile(title: Text('No orders waiting for weighing')))
              : Column(children: [
                  for (final b in list)
                    Card(
                      color: b.id == _selectedId ? Theme.of(context).colorScheme.primaryContainer : null,
                      child: ListTile(
                        onTap: () => setState(() => _selectedId = b.id),
                        title: Text('${b.orderNumber} · ${b.productCode}'),
                        subtitle: Text('${b.machineCode} (${b.lineArea}) · target ${b.targetWeightKg.toStringAsFixed(3)} kg ±${b.tolerancePct}%'),
                        trailing: perms.createOrder
                            ? IconButton(tooltip: 'Cancel draft', icon: const Icon(Icons.delete_outline), onPressed: () => _cancel(b))
                            : const Icon(Icons.chevron_right),
                      ),
                    ),
                ]),
        ),
        const SectionTitle('Recently weighed'),
        AsyncBody(
          value: ref.watch(recentBatchesProvider),
          builder: (list) => Column(children: [
            for (final b in list.take(10))
              Card(
                child: ListTile(
                  dense: true,
                  title: Text(b.batchCode ?? b.orderNumber),
                  subtitle: Text('${b.productCode} · ${b.actualWeightKg?.toStringAsFixed(3)} kg (${b.variancePct?.toStringAsFixed(2)}%)'
                      '${b.weighingResult == 'OUT_OF_TOLERANCE_OVERRIDDEN' ? ' · OVERRIDE' : ''}'),
                  trailing: StatusChip(b.status.name, LgColors.forBatch(b.status)),
                ),
              ),
          ]),
        ),
      ]);

      final selected = orders.value?.where((b) => b.id == _selectedId).firstOrNull;
      final panel = selected == null
          ? const EmptyPane(icon: Icons.scale_outlined, title: 'Select an order to weigh', subtitle: 'Pick a production order on the left, place the material and capture when the scale is STABLE.')
          : _WeighPanel(key: ValueKey(selected.id), batch: selected, onDone: () => setState(() => _selectedId = null));

      if (c.maxWidth > 1000) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 460, child: list),
          const SizedBox(width: 14),
          Expanded(child: PanelCard(child: panel)),
        ]);
      }
      // Phones and portrait tablets: the selected order opens full-width with a back button.
      if (selected == null) return list;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _selectedId = null),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Back to orders'),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(child: PanelCard(child: panel)),
      ]);
    });
  }

  Future<void> _cancel(BatchSummary b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel ${b.orderNumber}?'),
        content: const Text('The draft order is soft-deleted and kept in the audit trail.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).cancelBatch(b.id);
      ref.invalidate(openOrdersProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _createOrder() async {
    final created = await showDialog<BatchSummary>(context: context, builder: (_) => const _CreateOrderDialog());
    if (created != null && mounted) {
      setState(() => _selectedId = created.id);
      ref.invalidate(openOrdersProvider);
      showOk(context, 'Order ${created.orderNumber} created');
    }
  }
}

class _WeighPanel extends ConsumerStatefulWidget {
  const _WeighPanel({super.key, required this.batch, required this.onDone});
  final BatchSummary batch;
  final VoidCallback onDone;

  @override
  ConsumerState<_WeighPanel> createState() => _WeighPanelState();
}

class _WeighPanelState extends ConsumerState<_WeighPanel> {
  bool _busy = false;

  BatchSummary get b => widget.batch;

  Future<void> _placeLoad() async {
    try {
      final r = await ref.read(apiProvider).placeLoad(b.machineId, batchId: b.id);
      ref.read(scaleProvider.notifier).put(r);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _capture({String? signature, String? reason}) async {
    setState(() => _busy = true);
    try {
      final result = await ref.read(apiProvider).captureWeight(b, overrideSignature: signature, overrideReason: reason);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: LgColors.running, size: 48),
          title: Text(result.batchCode ?? ''),
          content: Text('Captured ${result.actualWeightKg?.toStringAsFixed(3)} kg (variance ${result.variancePct?.toStringAsFixed(3)}%).\n'
              'Batch is locked and queued for QC.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
      widget.onDone();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'OUT_OF_TOLERANCE') {
        await _offerOverride(e);
      } else {
        showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offerOverride(ApiException e) async {
    final reason = await showDialog<String>(context: context, builder: (_) => _OverrideDialog(error: e));
    if (reason == null || !mounted) return;
    final isSupervisor = ref.read(currentUserProvider)?.role == UserRole.Supervisor;
    final sig = await showSignatureDialog(
      context,
      purpose: SignaturePurpose.WEIGHT_OVERRIDE,
      meaning: 'Approve out-of-tolerance weight for ${b.orderNumber}',
      coSign: !isSupervisor,
    );
    if (sig == null) return;
    await _capture(signature: sig.token, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final reading = ref.watch(scaleProvider.select((m) => m[b.machineId]));
    final perms = ref.watch(permissionsProvider);
    final weight = reading?.weightKg ?? 0;
    final stable = reading?.isStable ?? false;
    final variance = b.targetWeightKg == 0 ? 0 : (weight - b.targetWeightKg) / b.targetWeightKg * 100;
    final inTol = variance.abs() <= b.tolerancePct;
    final hasLoad = weight > 0;

    final display = Container(
      decoration: BoxDecoration(color: LgColors.ink, borderRadius: BorderRadius.circular(LgRadius.card)),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${weight.toStringAsFixed(3)} kg',
              style: TextStyle(
                fontSize: 64,
                fontWeight: FontWeight.w600,
                // Tabular digits keep the readout from jittering while the scale settles.
                fontFeatures: const [FontFeature.tabularFigures()],
                color: stable ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
              ),
            ),
          ),
          const SizedBox(height: 8),
          StatusChip(!hasLoad ? 'NO LOAD' : (stable ? 'STABLE' : 'SETTLING…'), stable && hasLoad ? LgColors.running : LgColors.warning),
          if (hasLoad) ...[
            const SizedBox(height: 8),
            Text('Variance ${variance.toStringAsFixed(3)}%',
                style: TextStyle(fontSize: 20, color: inTol ? const Color(0xFF4ADE80) : const Color(0xFFF87171))),
            if (!inTol)
              const Text('OUT OF TOLERANCE — supervisor override required',
                  textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFF87171))),
          ],
        ]),
      ),
    );

    final place = OutlinedButton.icon(
      onPressed: _busy ? null : _placeLoad,
      icon: const Icon(Icons.inventory_2_outlined),
      label: const Text('Place material (simulator)', textAlign: TextAlign.center),
    );
    final capture = FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 60)),
      onPressed: _busy || !stable || !hasLoad ? null : () => _capture(),
      icon: const Icon(Icons.scale),
      label: const FittedBox(fit: BoxFit.scaleDown, child: Text('CAPTURE WEIGHT', style: TextStyle(fontSize: 18))),
    );

    return LayoutBuilder(builder: (context, c) {
      final narrow = c.maxWidth < 520;
      final buttons = !perms.productionFloor
          ? const SizedBox.shrink()
          : narrow
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [capture, const SizedBox(height: 10), place])
              : Row(children: [Expanded(child: place), const SizedBox(width: 12), Expanded(flex: 2, child: capture)]);
      final header = [
        Text('${b.orderNumber} · ${b.productName}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 2),
        Text('${b.machineCode} · target ${b.targetWeightKg.toStringAsFixed(3)} kg · tolerance ±${b.tolerancePct}%',
            style: const TextStyle(color: LgColors.inkSoft)),
        const SizedBox(height: 16),
      ];
      // Short panes (phones, landscape tablets): scroll with a fixed-height display instead of squeezing it.
      if (c.maxHeight < 520) {
        return ListView(padding: const EdgeInsets.all(16), children: [
          ...header,
          SizedBox(height: 220, child: display),
          const SizedBox(height: 14),
          buttons,
        ]);
      }
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...header,
          Expanded(child: display),
          const SizedBox(height: 14),
          buttons,
        ]),
      );
    });
  }
}

class _OverrideDialog extends StatefulWidget {
  const _OverrideDialog({required this.error});
  final ApiException error;

  @override
  State<_OverrideDialog> createState() => _OverrideDialogState();
}

class _OverrideDialogState extends State<_OverrideDialog> {
  final _key = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ext = widget.error.extensions;
    return AlertDialog(
      icon: const Icon(Icons.warning_amber, color: LgColors.fault, size: 48),
      title: const Text('OUT_OF_TOLERANCE'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _key,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.error.message),
            const SizedBox(height: 8),
            Text('Actual: ${ext['actualWeightKg']} kg · variance ${ext['variancePct']}% · tolerance ±${ext['tolerancePct']}%'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _reason,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Written reason for override'),
              validator: (v) => (v == null || v.trim().length < 10) ? 'At least 10 characters' : null,
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Re-weigh')),
        FilledButton(onPressed: () {
          if (_key.currentState!.validate()) Navigator.pop(context, _reason.text.trim());
        }, child: const Text('Supervisor override…')),
      ],
    );
  }
}

class _CreateOrderDialog extends ConsumerStatefulWidget {
  const _CreateOrderDialog();

  @override
  ConsumerState<_CreateOrderDialog> createState() => _CreateOrderDialogState();
}

class _CreateOrderDialogState extends ConsumerState<_CreateOrderDialog> {
  final _key = GlobalKey<FormState>();
  final _target = TextEditingController();
  final _tol = TextEditingController(text: '2');
  String? _machineId;
  String? _product;
  bool _busy = false;
  late final Future<List<Product>> _products = ref.read(apiProvider).products();

  @override
  void dispose() {
    _target.dispose();
    _tol.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final created = await ref.read(apiProvider).createBatch(_machineId!, _product!, double.parse(_target.text), double.parse(_tol.text));
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _positive(String? v, double max) {
    final d = double.tryParse(v ?? '');
    if (d == null || d <= 0) return 'Enter a positive number';
    if (d > max) return 'Maximum $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final machines = ref.watch(machinesProvider).value ?? const [];
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return AlertDialog(
      title: const Text('New production order'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _key,
          child: FutureBuilder<List<Product>>(
            future: _products,
            builder: (context, snap) => Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _machineId,
                decoration: const InputDecoration(labelText: 'Machine / line'),
                items: [for (final m in machines) DropdownMenuItem(value: m.machine.id, child: Text('${m.machine.code} · ${m.machine.name} (${m.machine.lineArea})'))],
                onChanged: (v) => setState(() => _machineId = v),
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _product,
                decoration: const InputDecoration(labelText: 'Product'),
                items: [
                  for (final p in snap.data ?? const <Product>[])
                    DropdownMenuItem(value: p.code, child: Text('${p.code} · ${p.name} (WIP ${p.wipStockKg.toStringAsFixed(0)} kg)')),
                ],
                onChanged: (v) => setState(() => _product = v),
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _target, inputFormatters: numeric, decoration: const InputDecoration(labelText: 'Target weight (kg)'), validator: (v) => _positive(v, 100000)),
              const SizedBox(height: 12),
              TextFormField(controller: _tol, inputFormatters: numeric, decoration: const InputDecoration(labelText: 'Tolerance (± %)'), validator: (v) => _positive(v, 20)),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _submit, child: const Text('Create')),
      ],
    );
  }
}
