import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'theme.dart';

import '../core/api/api_client.dart';
import '../core/api/lineguard_api.dart';
import '../core/api/models.dart';
import '../core/auth/auth_controller.dart';
import '../core/config.dart';

/// FR-1.3: locks the shop-floor HMI after inactivity so nobody can act under the operator's account.
/// Unlocking requires the session owner's password (verified server-side as an e-signature).
class IdleLockGate extends ConsumerStatefulWidget {
  const IdleLockGate({super.key, required this.child, this.timeout});
  final Widget child;
  final Duration? timeout;

  static bool get enabledOnPlatform => !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  ConsumerState<IdleLockGate> createState() => _IdleLockGateState();
}

class _IdleLockGateState extends ConsumerState<IdleLockGate> {
  Timer? _timer;
  bool _locked = false;

  Duration? get _timeout =>
      widget.timeout ?? (AppConfig.idleLockMinutes > 0 && IdleLockGate.enabledOnPlatform ? Duration(minutes: AppConfig.idleLockMinutes) : null);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    _reset();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _timer?.cancel();
    super.dispose();
  }

  bool _onKey(KeyEvent _) {
    _reset();
    return false;
  }

  void _reset() {
    final t = _timeout;
    if (t == null || _locked) return;
    _timer?.cancel();
    _timer = Timer(t, () {
      if (mounted && ref.read(currentUserProvider) != null) setState(() => _locked = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(currentUserProvider) != null;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _reset(),
      onPointerMove: (_) => _reset(),
      onPointerSignal: (_) => _reset(),
      child: Stack(children: [
        widget.child,
        if (_locked && signedIn)
          Positioned.fill(
            child: _LockScreen(onUnlocked: () {
              setState(() => _locked = false);
              _reset();
            }),
          ),
      ]),
    );
  }
}

class _LockScreen extends ConsumerStatefulWidget {
  const _LockScreen({required this.onUnlocked});
  final VoidCallback onUnlocked;

  @override
  ConsumerState<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<_LockScreen> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiProvider).sign(_password.text, SignaturePurpose.SESSION_UNLOCK);
      widget.onUnlocked();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    return Material(
      color: LgColors.background.withValues(alpha: 0.97),
      child: Center(
        child: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock, size: 64),
            const SizedBox(height: 12),
            Text('Station locked', style: Theme.of(context).textTheme.headlineSmall),
            Text('Signed in as ${user?.fullName} (${user?.employeeId})'),
            const SizedBox(height: 24),
            TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Password'),
              onSubmitted: (_) => _unlock(),
            ),
            if (_error != null) Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: _busy ? null : () => ref.read(authControllerProvider.notifier).logout(),
                child: const Text('Switch user'),
              )),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: _busy ? null : _unlock, child: const Text('Unlock'))),
            ]),
          ]),
        ),
      ),
    );
  }
}
