import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../storage/secure_store.dart';
import 'models.dart';

/// Error returned by the API as RFC 7807 ProblemDetails.
class ApiException implements Exception {
  ApiException(this.statusCode, this.code, this.message, {this.fieldErrors = const {}, this.extensions = const {}, this.correlationId});

  final int? statusCode;
  final String code;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final Map<String, dynamic> extensions;
  final String? correlationId;

  bool get isNetwork => statusCode == null;

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final res = error.response;
      if (res == null) {
        return ApiException(null, 'NETWORK', 'Cannot reach the LineGuard server. Check the network connection.');
      }
      final data = res.data;
      if (data is Map<String, dynamic>) {
        final errors = <String, List<String>>{};
        final raw = data['errors'];
        if (raw is Map) {
          raw.forEach((k, v) => errors['$k'] = (v as List).map((e) => '$e').toList());
        }
        return ApiException(
          res.statusCode,
          (data['code'] as String?) ?? 'HTTP_${res.statusCode}',
          errors.isNotEmpty ? errors.values.expand((e) => e).join('\n') : (data['title'] as String?) ?? 'Request failed',
          fieldErrors: errors,
          extensions: data,
          correlationId: data['correlationId'] as String?,
        );
      }
      return ApiException(res.statusCode, 'HTTP_${res.statusCode}', 'Request failed (${res.statusCode}).');
    }
    return ApiException(null, 'UNKNOWN', error.toString());
  }

  @override
  String toString() => correlationId == null ? message : '$message\n(ref: $correlationId)';
}

/// In-memory access token + persisted refresh token. Single-flight refresh.
class TokenHolder {
  TokenHolder(this._store);
  final SecureStore _store;

  String? accessToken;
  DateTime? accessTokenExpiresAtUtc;
  Future<bool>? _refreshing;

  /// Called when the session can no longer be refreshed (expired, revoked, reuse detected).
  void Function()? onSessionExpired;
  void Function(AuthResponse)? onRefreshed;

  Future<void> save(AuthResponse auth) async {
    accessToken = auth.accessToken;
    accessTokenExpiresAtUtc = auth.accessTokenExpiresAtUtc;
    await _store.writeRefreshToken(auth.refreshToken);
  }

  Future<void> clear() async {
    accessToken = null;
    accessTokenExpiresAtUtc = null;
    await _store.deleteRefreshToken();
  }

  /// Returns a token valid for at least another minute, refreshing first if needed (used by SignalR).
  Future<String?> validAccessToken(Dio bare) async {
    final exp = accessTokenExpiresAtUtc;
    if (accessToken == null || exp == null || exp.difference(DateTime.now().toUtc()) < const Duration(minutes: 1)) {
      await refresh(bare);
    }
    return accessToken;
  }

  Future<bool> refresh(Dio bare) {
    return _refreshing ??= _doRefresh(bare).whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh(Dio bare) async {
    final refresh = await _store.readRefreshToken();
    if (refresh == null) return false;
    try {
      final res = await bare.post<Map<String, dynamic>>('/api/v1/auth/refresh',
          data: {'refreshToken': refresh, 'deviceId': await _store.deviceId()});
      final auth = AuthResponse.fromJson(res.data!);
      await save(auth);
      onRefreshed?.call(auth);
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await clear();
        onSessionExpired?.call();
      }
      return false;
    }
  }
}

final tokenHolderProvider = Provider<TokenHolder>((ref) => TokenHolder(ref.read(secureStoreProvider)));

BaseOptions _options(String baseUrl) => BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 20),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );

Future<void> _addCommonHeaders(SecureStore store, RequestOptions o) async {
  o.headers['X-Device-Id'] = await store.deviceId();
  o.headers['X-Correlation-Id'] = const Uuid().v4().replaceAll('-', '');
}

/// Dio without the auth interceptor, used for token refresh.
final bareDioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(serverUrlProvider).value ?? AppConfig.defaultApiUrl;
  final store = ref.read(secureStoreProvider);
  final bare = Dio(_options(baseUrl));
  bare.interceptors.add(InterceptorsWrapper(onRequest: (o, h) async {
    await _addCommonHeaders(store, o);
    h.next(o);
  }));
  ref.onDispose(bare.close);
  return bare;
});

/// Dio with bearer auth, device/correlation headers and transparent token refresh on 401.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(serverUrlProvider).value ?? AppConfig.defaultApiUrl;
  final bare = ref.watch(bareDioProvider);
  final tokens = ref.read(tokenHolderProvider);
  final store = ref.read(secureStoreProvider);
  final dio = Dio(_options(baseUrl));

  dio.interceptors.add(QueuedInterceptorsWrapper(
    onRequest: (options, handler) async {
      await _addCommonHeaders(store, options);
      final token = tokens.accessToken;
      if (token != null && !options.path.contains('/auth/login')) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    },
    onError: (error, handler) async {
      final req = error.requestOptions;
      final isAuthCall = req.path.contains('/auth/login') || req.path.contains('/auth/refresh');
      if (error.response?.statusCode == 401 && !isAuthCall && req.extra['retried'] != true) {
        if (await tokens.refresh(bare)) {
          req.extra['retried'] = true;
          req.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
          try {
            return handler.resolve(await dio.fetch(req));
          } on DioException catch (e) {
            return handler.next(e);
          }
        }
      }
      handler.next(error);
    },
  ));
  ref.onDispose(dio.close);
  return dio;
});
