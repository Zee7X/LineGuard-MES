import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';

/// Electronic signature (21 CFR Part 11 style): re-enter password to obtain a single-use token for one action.
/// With [coSign] another user (e.g. the supervisor) signs at this station by entering their own Employee ID.
Future<SignatureResult?> showSignatureDialog(
  BuildContext context, {
  required SignaturePurpose purpose,
  required String meaning,
  bool coSign = false,
}) {
  return showDialog<SignatureResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SignatureDialog(purpose: purpose, meaning: meaning, coSign: coSign),
  );
}

class _SignatureDialog extends ConsumerStatefulWidget {
  const _SignatureDialog({required this.purpose, required this.meaning, required this.coSign});
  final SignaturePurpose purpose;
  final String meaning;
  final bool coSign;

  @override
  ConsumerState<_SignatureDialog> createState() => _SignatureDialogState();
}

class _SignatureDialogState extends ConsumerState<_SignatureDialog> {
  final _employee = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _employee.dispose();
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty || (widget.coSign && _employee.text.trim().isEmpty)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(apiProvider)
          .sign(_password.text, widget.purpose, employeeId: widget.coSign ? _employee.text.trim() : null);
      if (mounted) Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(children: [Icon(Icons.verified_user), SizedBox(width: 8), Text('Electronic signature')]),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Meaning of signature: ${widget.meaning}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('Your name, the time and this action are permanently recorded in the audit trail.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 16),
          if (widget.coSign) ...[
            TextField(
              controller: _employee,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Signer Employee ID (supervisor)'),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _password,
            autofocus: !widget.coSign,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Password'),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _submit, child: const Text('Sign')),
      ],
    );
  }
}
