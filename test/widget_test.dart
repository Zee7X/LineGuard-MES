import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lineguard_mes/core/storage/secure_store.dart';
import 'package:lineguard_mes/main.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStore extends SecureStore {
  final _values = <String, String>{};
  @override
  Future<String?> readRefreshToken() async => _values['rt'];
  @override
  Future<void> writeRefreshToken(String token) async => _values['rt'] = token;
  @override
  Future<void> deleteRefreshToken() async => _values.remove('rt');
  @override
  Future<String?> readServerUrl() async => null;
  @override
  Future<void> writeServerUrl(String url) async {}
  @override
  Future<String> deviceId() async => 'test-device';
}

void main() {
  testWidgets('shows the login form and validates required fields', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(ProviderScope(
      overrides: [secureStoreProvider.overrideWithValue(_MemoryStore())],
      child: const LineGuardApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('LineGuard MES'), findsOneWidget);
    expect(find.text('Employee ID / Badge'), findsOneWidget);

    await tester.tap(find.text('Sign in').last); // title + button share the label
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsNWidgets(2));
  });
}
