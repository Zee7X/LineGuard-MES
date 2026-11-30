import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/lineguard_api.dart';
import '../api/models.dart';
import '../config.dart';
import '../storage/secure_store.dart';

sealed class AuthState {
  const AuthState();
}

class AuthRestoring extends AuthState {
  const AuthRestoring();
}

class SignedOut extends AuthState {
  const SignedOut({this.reason});
  final String? reason;
}

class SignedIn extends AuthState {
  const SignedIn(this.user);
  final SessionUser user;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final tokens = ref.read(tokenHolderProvider);
    tokens.onSessionExpired = () => state = const SignedOut(reason: 'Session expired or revoked. Please log in again.');
    tokens.onRefreshed = (auth) => state = SignedIn(auth.user);
    Future.microtask(_restore);
    return const AuthRestoring();
  }

  /// Resume an existing shift session after an app restart (refresh token in the OS keystore).
  Future<void> _restore() async {
    final tokens = ref.read(tokenHolderProvider);
    final hasRefresh = await ref.read(secureStoreProvider).readRefreshToken() != null;
    if (!hasRefresh) {
      state = const SignedOut();
      return;
    }
    // Wait for the stored server URL before building the HTTP client.
    await ref.read(serverUrlProvider.future);
    final ok = await tokens.refresh(ref.read(bareDioProvider));
    if (!ok && state is! SignedIn) state = const SignedOut();
  }

  Future<void> login(String employeeId, String password, ShiftCode? shift) async {
    final api = ref.read(apiProvider);
    final auth = await api.login(employeeId.trim(), password, shift, await ref.read(secureStoreProvider).deviceId());
    await ref.read(tokenHolderProvider).save(auth);
    state = SignedIn(auth.user);
  }

  Future<void> logout() async {
    final store = ref.read(secureStoreProvider);
    final refresh = await store.readRefreshToken();
    if (refresh != null) {
      try {
        await ref.read(apiProvider).logout(refresh);
      } on ApiException {
        // Server unreachable: still clear local credentials.
      }
    }
    await ref.read(tokenHolderProvider).clear();
    state = const SignedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

final currentUserProvider = Provider<SessionUser?>((ref) {
  final s = ref.watch(authControllerProvider);
  return s is SignedIn ? s.user : null;
});

/// Client-side mirror of the server RBAC matrix (UI only; the server enforces it).
class Permissions {
  Permissions(this.role);
  final UserRole? role;

  bool _in(List<UserRole> roles) => role != null && roles.contains(role);

  bool get productionFloor => _in([UserRole.Operator, UserRole.Supervisor]);
  bool get createOrder => _in([UserRole.Supervisor]);
  bool get qcRelease => _in([UserRole.QcInspector]);
  bool get qcQueue => _in([UserRole.QcInspector, UserRole.Supervisor]);
  bool get simulator => _in([UserRole.Admin, UserRole.Supervisor]);
  bool get masterData => _in([UserRole.Admin]);
  bool get auditRead => _in([UserRole.Supervisor, UserRole.PlantManager, UserRole.Admin]);
  bool get auditVerify => _in([UserRole.PlantManager, UserRole.Admin]);
  bool get userAdmin => _in([UserRole.Admin]);
  bool get reports => _in([UserRole.Supervisor, UserRole.PlantManager, UserRole.Admin]);
}

final permissionsProvider = Provider<Permissions>((ref) => Permissions(ref.watch(currentUserProvider)?.role));
