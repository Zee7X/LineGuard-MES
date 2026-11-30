import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/auth/auth_controller.dart';
import 'features/login/login_page.dart';
import 'ui/home_shell.dart';
import 'ui/idle_lock.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: LineGuardApp()));
}

class LineGuardApp extends ConsumerWidget {
  const LineGuardApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return MaterialApp(
      title: 'LineGuard MES',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) => IdleLockGate(child: child!),
      home: switch (auth) {
        AuthRestoring() => const Scaffold(body: Center(child: CircularProgressIndicator())),
        SignedOut() => const LoginPage(),
        SignedIn() => const HomeShell(),
      },
    );
  }
}
