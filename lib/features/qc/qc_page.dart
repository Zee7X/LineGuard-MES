import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../core/realtime/plant_hub.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/esign_dialog.dart';
import 'offline_drafts.dart';

final qcPendingProvider = FutureProvider.autoDispose<List<QcPending>>((ref) {
  ref.watch(batchEventsProvider); // FR-6.1: real-time queue
  return ref.read(apiProvider).qcPending();
});

/// FR-6.1..6.3: tablet-friendly QC queue, test entry, signed decision, offline drafts.
class QcPage extends ConsumerStatefulWidget {
  const QcPage({super.key});

  @override
  ConsumerState<QcPage> createState() => _QcPageState();
}

class _QcPageState extends ConsumerState<QcPage> {
  QcPending? _selected;
  DraftView? _draft;

  void _open(QcPending p, [DraftView? draft]) => setState(() {
    _selected = p;
    _draft = draft;
  });

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(qcPendingProvider);
    final drafts = ref.watch(draftsProvider).value ?? const <DraftView>[];
    final online = ref.watch(hubStatusProvider).value == HubStatus.connected;
    final canRelease = ref.watch(permissionsProvider).qcRelease;

    final queue = ListView(
      padding: EdgeInsets.zero,
      children: [
        if (drafts.isNotEmpty)
          Card(
            color: LgColors.warning.withValues(alpha: 0.15),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_upload, color: LgColors.warning),
                  title: Text('${drafts.length} offline draft(s)'),
                  subtitle: Text(
                    online
                        ? 'Connection restored — open each draft, review and sign to submit.'
                        : 'Stored encrypted on this device until the connection returns.',
                  ),
                ),
                for (final d in drafts)
                  ListTile(
                    dense: true,
                    title: Text('${d.batchLabel} · ${d.payload.decision}'),
                    subtitle: Text('Saved ${fmtTime(d.createdAt)}${d.lastError == null ? '' : ' · last error: ${d.lastError}'}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => ref.read(draftRepositoryProvider).delete(d.id)),
                        TextButton(
                          onPressed: () {
                            final match = pending.value?.where((p) => p.batch.id == d.batchId).firstOrNull;
                            if (match == null) {
                              showError(
                                context,
                                ApiException(null, 'DRAFT_STALE', 'Batch is no longer waiting for QC (or the queue is offline).'),
                              );
                            } else {
                              _open(match, d);
                            }
                          },
                          child: const Text('Review'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        SectionTitle(
          'Batches pending QC',
          trailing: IconButton(onPressed: () => ref.invalidate(qcPendingProvider), icon: const Icon(Icons.refresh)),
        ),
        AsyncBody(
          value: pending,
          onRetry: () => ref.invalidate(qcPendingProvider),
          builder: (list) => list.isEmpty
              ? const Card(child: ListTile(title: Text('Queue is empty')))
              : Column(
                  children: [
                    for (final p in list)
                      Card(
                        color: p.batch.id == _selected?.batch.id ? Theme.of(context).colorScheme.primaryContainer : null,
                        child: ListTile(
                          minVerticalPadding: 14,
                          onTap: () => _open(p),
                          title: Text(p.batch.batchCode ?? p.batch.orderNumber, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            '${p.batch.productName}\n${p.batch.machineCode} · ${p.batch.actualWeightKg?.toStringAsFixed(3)} kg · weighed ${fmtTime(p.batch.weighedAtUtc)}',
                          ),
                          isThreeLine: true,
                          trailing: StatusChip(
                            p.inspection.decision == QcDecision.HOLD ? 'HOLD' : 'PENDING',
                            LgColors.forBatch(p.batch.status),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );

    final form = _selected == null
        ? const EmptyPane(
            icon: Icons.science_outlined,
            title: 'Select a batch to inspect',
            subtitle: 'Batches appear here in real time after weighing. Enter results and sign the decision.',
          )
        : _InspectionForm(
            key: ValueKey('${_selected!.batch.id}-${_draft?.id}'),
            item: _selected!,
            draft: _draft,
            canRelease: canRelease,
            onDone: () => setState(() {
              _selected = null;
              _draft = null;
            }),
          );

    return LayoutBuilder(
      builder: (context, c) => c.maxWidth > 900
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 420, child: queue),
                const SizedBox(width: 14),
                Expanded(child: PanelCard(child: form)),
              ],
            )
          : (_selected == null
                ? queue
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _selected = null;
                            _draft = null;
                          }),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Back to queue'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(child: PanelCard(child: form)),
                    ],
                  )),
    );
  }
}

class _InspectionForm extends ConsumerStatefulWidget {
  const _InspectionForm({super.key, required this.item, required this.draft, required this.canRelease, required this.onDone});
  final QcPending item;
  final DraftView? draft;
  final bool canRelease;
  final VoidCallback onDone;

  @override
  ConsumerState<_InspectionForm> createState() => _InspectionFormState();
}

class _InspectionFormState extends ConsumerState<_InspectionForm> {
  final _key = GlobalKey<FormState>();
  late final _ph = TextEditingController(text: widget.draft?.payload.phValue?.toString() ?? '');
  late final _moisture = TextEditingController(text: widget.draft?.payload.moisturePct?.toString() ?? '');
  late final _viscosity = TextEditingController(text: widget.draft?.payload.viscosityCp?.toString() ?? '');
  late final _notes = TextEditingController(text: widget.draft?.payload.notes ?? widget.item.inspection.notes ?? '');
  late bool _visualPass = widget.draft?.payload.visualPass ?? true;
  late QcDecision? _decision = widget.draft == null ? null : QcDecision.values.byName(widget.draft!.payload.decision);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_ph, _moisture, _viscosity, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  QcDraftPayload _payload() => QcDraftPayload(
    phValue: double.tryParse(_ph.text),
    moisturePct: double.tryParse(_moisture.text),
    viscosityCp: double.tryParse(_viscosity.text),
    visualPass: _visualPass,
    decision: _decision!.name,
    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    concurrencyToken: widget.item.inspection.concurrencyToken,
  );

  String get _label => widget.item.batch.batchCode ?? widget.item.batch.orderNumber;

  Future<void> _saveDraft() async {
    if (!_key.currentState!.validate()) return;
    await ref.read(draftRepositoryProvider).save(widget.item.batch.id, _label, _payload());
    if (widget.draft != null) await ref.read(draftRepositoryProvider).delete(widget.draft!.id);
    if (mounted) {
      showOk(context, 'Draft saved encrypted on this device');
      widget.onDone();
    }
  }

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) return;
    final sig = await showSignatureDialog(
      context,
      purpose: SignaturePurpose.QC_DECISION,
      meaning: 'QC decision ${_decision!.name} for $_label',
    );
    if (sig == null || !mounted) return;
    setState(() => _busy = true);
    final payload = _payload();
    try {
      await ref.read(apiProvider).inspect(widget.item.batch.id, {...payload.toJson(), 'signatureToken': sig.token});
      if (widget.draft != null) await ref.read(draftRepositoryProvider).delete(widget.draft!.id);
      ref.invalidate(qcPendingProvider);
      if (mounted) {
        showOk(context, '$_label – ${payload.decision} (signed by ${sig.signerName})');
        widget.onDone();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isNetwork) {
        await ref.read(draftRepositoryProvider).save(widget.item.batch.id, _label, payload);
        if (mounted) {
          showOk(context, 'Server unreachable — saved as encrypted offline draft. Sign again to submit when back online.');
          widget.onDone();
        }
      } else {
        if (widget.draft != null) await ref.read(draftRepositoryProvider).markError(widget.draft!.id, e.message);
        if (mounted) showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _range(String? v, double min, double max, {bool required = false}) {
    if (v == null || v.trim().isEmpty) return required ? 'Required' : null;
    final d = double.tryParse(v);
    if (d == null || d < min || d > max) return 'Between $min and $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.item.batch;
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final big = Theme.of(context).textTheme.titleMedium;

    return Form(
      key: _key,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_label, style: Theme.of(context).textTheme.headlineSmall),
          Text(
            '${b.productName} · ${b.machineCode} · ${b.actualWeightKg?.toStringAsFixed(3)} kg (target ${b.targetWeightKg.toStringAsFixed(3)}, var ${b.variancePct?.toStringAsFixed(2)}%)',
          ),
          if (b.weighingResult == 'OUT_OF_TOLERANCE_OVERRIDDEN')
            const Padding(padding: EdgeInsets.only(top: 4), child: StatusChip('WEIGHT OVERRIDE BY SUPERVISOR', LgColors.warning)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 200,
                child: TextFormField(
                  controller: _ph,
                  style: big,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  decoration: const InputDecoration(labelText: 'pH'),
                  validator: (v) => _range(v, 0, 14),
                ),
              ),
              SizedBox(
                width: 200,
                child: TextFormField(
                  controller: _moisture,
                  style: big,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  decoration: const InputDecoration(labelText: 'Moisture (%)'),
                  validator: (v) => _range(v, 0, 100),
                ),
              ),
              SizedBox(
                width: 200,
                child: TextFormField(
                  controller: _viscosity,
                  style: big,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: numeric,
                  decoration: const InputDecoration(labelText: 'Viscosity (cP)'),
                  validator: (v) => _range(v, 0, 10000000),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            value: _visualPass,
            onChanged: (v) => setState(() => _visualPass = v),
            title: Text('Visual check ${_visualPass ? 'PASS' : 'FAIL'}', style: big),
          ),
          const SizedBox(height: 12),
          Text('Decision', style: big),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) {
              final icons = c.maxWidth >= 420; // phones: text only so REJECT never wraps
              return SegmentedButton<QcDecision>(
                emptySelectionAllowed: true,
                showSelectedIcon: icons,
                segments: [
                  ButtonSegment(value: QcDecision.PASS, label: const Text('PASS'), icon: icons ? const Icon(Icons.check_circle) : null),
                  ButtonSegment(value: QcDecision.HOLD, label: const Text('HOLD'), icon: icons ? const Icon(Icons.pause_circle) : null),
                  ButtonSegment(value: QcDecision.REJECT, label: const Text('REJECT'), icon: icons ? const Icon(Icons.cancel) : null),
                ],
                selected: {?_decision},
                onSelectionChanged: (s) => setState(() => _decision = s.firstOrNull),
              );
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Notes (required for HOLD / REJECT)'),
            validator: (v) {
              if (_decision == null) return 'Select a decision';
              if ((_decision == QcDecision.HOLD || _decision == QcDecision.REJECT) && (v == null || v.trim().isEmpty)) return 'Required';
              return null;
            },
          ),
          const SizedBox(height: 8),
          const Text('PASS and REJECT are final: the batch becomes read-only after signing.', style: TextStyle(color: LgColors.inkSoft)),
          const SizedBox(height: 16),
          if (widget.canRelease)
            LayoutBuilder(
              builder: (context, c) {
                final draft = OutlinedButton.icon(
                  onPressed: _busy ? null : _saveDraft,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save offline draft'),
                );
                final submit = FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: _busy ? null : _submit,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('Sign & submit'),
                );
                // Phones: full-width buttons stacked, primary action first.
                if (c.maxWidth < 480) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [submit, const SizedBox(height: 10), draft]);
                }
                return Row(
                  children: [
                    Expanded(child: draft),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: submit),
                  ],
                );
              },
            )
          else
            const Text('Read-only: only QC inspectors can release batches.'),
          TextButton(onPressed: widget.onDone, child: const Text('Close')),
        ],
      ),
    );
  }
}
