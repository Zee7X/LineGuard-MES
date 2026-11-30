import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/theme.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';

/// FR-1.1 / FR-1.2: Employee ID + password, and the active shift for operators/supervisors.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _employee = TextEditingController();
  final _password = TextEditingController();
  ShiftCode? _shift = _currentShift();
  String? _error;
  bool _busy = false;

  static ShiftCode _currentShift() {
    final h = DateTime.now().hour;
    if (h >= 7 && h < 15) return ShiftCode.Shift1;
    if (h >= 15 && h < 23) return ShiftCode.Shift2;
    return ShiftCode.Shift3;
  }

  @override
  void dispose() {
    _employee.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_employee.text, _password.text, _shift);
    } on ApiException catch (e) {
      setState(
        () => _error = e.code == 'ACCOUNT_LOCKED'
            ? 'Account locked after repeated failures. Try again in 15 minutes or contact an administrator.'
            : e.message,
      );
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editServer() async {
    final current = ref.read(serverUrlProvider).value ?? AppConfig.defaultApiUrl;
    final ctrl = TextEditingController(text: current);
    final key = GlobalKey<FormState>();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server address'),
        content: Form(
          key: key,
          child: TextFormField(
            controller: ctrl,
            decoration: const InputDecoration(labelText: 'LineGuard API URL'),
            validator: AppConfig.validateServerUrl,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (url != null) await ref.read(serverUrlProvider.notifier).set(url);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final reason = auth is SignedOut ? auth.reason : null;
    final server = ref.watch(serverUrlProvider).value ?? '';

    final formCard = Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(color: LgColors.surface, borderRadius: BorderRadius.circular(LgRadius.card)),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: LgColors.primary, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.precision_manufacturing_rounded, color: Colors.white, size: 30),
              ),
            ),
            const SizedBox(height: 8),
            Text('Sign in', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text(
              'Use your employee badge ID',
              textAlign: TextAlign.center,
              style: TextStyle(color: LgColors.inkSoft),
            ),
            const SizedBox(height: 24),
            if (reason != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(reason, style: const TextStyle(color: LgColors.warning)),
              ),
            TextFormField(
              controller: _employee,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Employee ID / Badge', prefixIcon: Icon(Icons.badge)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock)),
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              onFieldSubmitted: (_) => _login(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ShiftCode?>(
              isExpanded: true,
              initialValue: _shift,
              decoration: const InputDecoration(labelText: 'Active shift (operators & supervisors)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('No shift (QC / manager / admin)')),
                for (final s in ShiftCode.values) DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _shift = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _login,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.login),
              label: const Text('Sign in'),
            ),
            const SizedBox(height: 12),
            TextButton.icon(onPressed: _editServer, icon: const Icon(Icons.dns, size: 16), label: Text(server)),
          ],
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth >= 960;
            final formPane = Center(
              child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: formCard),
            );
            if (!wide) return formPane;
            return Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Expanded(child: _HeroPanel()),
                  const SizedBox(width: 18),
                  Expanded(child: formPane),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel();

  @override
  Widget build(BuildContext context) {
    Widget bullet(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15)),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LgRadius.card),
        gradient: const LinearGradient(
          colors: [Color(0xFF2F6BFF), Color(0xFF1E3FAF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.precision_manufacturing_rounded, color: LgColors.primary, size: 30),
          ),
          const Spacer(),
          const Text(
            'LineGuard MES',
            style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Manufacturing execution & live monitoring for the shop floor.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 18),
          ),
          const SizedBox(height: 28),
          bullet(Icons.monitor_heart_outlined, 'Real-time machine telemetry, alarms and OEE'),
          bullet(Icons.scale_outlined, 'Batch weighing with lot traceability'),
          bullet(Icons.verified_user_outlined, 'QC release with electronic signatures and audit trail'),
          const Spacer(),
        ],
      ),
    );
  }
}
