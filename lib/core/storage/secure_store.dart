import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// All secrets live in the OS keystore: Windows Credential Manager / DPAPI on desktop, Android Keystore on tablets.
/// Never SharedPreferences or plain files (PRD §3.4).
class SecureStore {
  SecureStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kRefreshToken = 'lg.refresh_token';
  static const _kServerUrl = 'lg.server_url';
  static const _kDeviceId = 'lg.device_id';
  static const _kDraftKey = 'lg.qc_draft_key';

  Future<String?> readRefreshToken() => _storage.read(key: _kRefreshToken);
  Future<void> writeRefreshToken(String token) => _storage.write(key: _kRefreshToken, value: token);
  Future<void> deleteRefreshToken() => _storage.delete(key: _kRefreshToken);

  Future<String?> readServerUrl() => _storage.read(key: _kServerUrl);
  Future<void> writeServerUrl(String url) => _storage.write(key: _kServerUrl, value: url);

  /// Stable per-installation id sent as X-Device-Id (recorded in the audit trail).
  Future<String> deviceId() async {
    final existing = await _storage.read(key: _kDeviceId);
    if (existing != null) return existing;
    final id = 'lg-${const Uuid().v4()}';
    await _storage.write(key: _kDeviceId, value: id);
    return id;
  }

  /// 256-bit key used to encrypt offline QC drafts at rest.
  Future<List<int>> draftEncryptionKey() async {
    final existing = await _storage.read(key: _kDraftKey);
    if (existing != null) return base64Decode(existing);
    final rnd = Random.secure();
    final key = List<int>.generate(32, (_) => rnd.nextInt(256));
    await _storage.write(key: _kDraftKey, value: base64Encode(key));
    return key;
  }
}

final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());
