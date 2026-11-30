import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'storage/secure_store.dart';

/// Build-time defaults (override with --dart-define).
class AppConfig {
  /// Base URL of the LineGuard API, e.g. https://mes-server.plant.local:7080
  static const defaultApiUrl = String.fromEnvironment('LINEGUARD_API', defaultValue: 'https://localhost:7080');

  /// Plain HTTP is refused unless explicitly allowed for local development builds.
  static const allowInsecureHttp = bool.fromEnvironment('LINEGUARD_ALLOW_INSECURE');

  /// FR-1.3 idle auto-lock for the shop-floor HMI (minutes). 0 disables it.
  static const idleLockMinutes = int.fromEnvironment('LINEGUARD_IDLE_LOCK_MINUTES', defaultValue: 15);

  /// Live chart rolling window (FR-3.2).
  static const chartWindowSeconds = 60;

  static String? validateServerUrl(String? value) {
    final uri = Uri.tryParse((value ?? '').trim());
    if (uri == null || !uri.hasAuthority) return 'Enter a full URL, e.g. https://mes-server:7080';
    if (uri.scheme != 'https' && !(allowInsecureHttp && uri.scheme == 'http')) {
      return 'Only HTTPS is allowed';
    }
    return null;
  }
}

class ServerUrlNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final stored = await ref.read(secureStoreProvider).readServerUrl();
    return (stored != null && AppConfig.validateServerUrl(stored) == null) ? stored : AppConfig.defaultApiUrl;
  }

  Future<void> set(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (AppConfig.validateServerUrl(normalized) != null) throw ArgumentError('Invalid server URL');
    await ref.read(secureStoreProvider).writeServerUrl(normalized);
    state = AsyncData(normalized);
  }
}

final serverUrlProvider = AsyncNotifierProvider<ServerUrlNotifier, String>(ServerUrlNotifier.new);
