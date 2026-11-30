import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:signalr_netcore/iretry_policy.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../config.dart';

enum HubStatus { connecting, connected, reconnecting, offline }

/// Exponential backoff with jitter, capped at 30 s, never gives up (NFR "Resiliensi Koneksi").
class BackoffRetryPolicy implements IRetryPolicy {
  final _random = Random();

  static Duration delayFor(int attempt, [double jitter = 0]) {
    final base = min(30000, 1000 * pow(2, min(attempt, 5)).toInt());
    return Duration(milliseconds: (base * (0.8 + 0.4 * jitter)).round());
  }

  @override
  int? nextRetryDelayInMilliseconds(RetryContext retryContext) =>
      delayFor(retryContext.previousRetryCount, _random.nextDouble()).inMilliseconds;
}

/// Client for /hubs/plant. Exposes typed broadcast streams and the connection status.
class PlantHubClient {
  PlantHubClient(this._baseUrl, this._tokens, this._tokenFactory);

  final String _baseUrl;
  final TokenHolder _tokens;
  final Future<String> Function() _tokenFactory;

  HubConnection? _connection;
  Timer? _restartTimer;
  int _restartAttempt = 0;
  bool _disposed = false;

  final _status = StreamController<HubStatus>.broadcast();
  final telemetry = StreamController<Telemetry>.broadcast();
  final scale = StreamController<ScaleReading>.broadcast();
  final alerts = StreamController<AlertEvent>.broadcast();
  final batches = StreamController<BatchSummary>.broadcast();
  final machines = StreamController<Machine>.broadcast();
  final downtimes = StreamController<Downtime>.broadcast();

  HubStatus _current = HubStatus.connecting;
  HubStatus get status => _current;
  Stream<HubStatus> get statusStream => _status.stream;

  void _setStatus(HubStatus s) {
    _current = s;
    if (!_status.isClosed) _status.add(s);
  }

  Future<void> start() async {
    if (_disposed) return;
    final connection = HubConnectionBuilder()
        .withUrl('$_baseUrl/hubs/plant',
            options: HttpConnectionOptions(
              accessTokenFactory: _tokenFactory,
              transport: HttpTransportType.WebSockets,
              skipNegotiation: false,
              requestTimeout: 10000,
            ))
        .withAutomaticReconnect(reconnectPolicy: BackoffRetryPolicy())
        .build();

    void bind<T>(String method, StreamController<T> sink, T Function(Map<String, dynamic>) parse) {
      connection.on(method, (args) {
        final payload = args?.isNotEmpty == true ? args!.first : null;
        if (payload is Map<String, dynamic>) {
          try {
            sink.add(parse(payload));
          } catch (e) {
            debugPrint('Bad $method payload: $e');
          }
        }
      });
    }

    bind('ReceiveTelemetry', telemetry, Telemetry.fromJson);
    bind('ReceiveScaleReading', scale, ScaleReading.fromJson);
    bind('ReceiveAlert', alerts, AlertEvent.fromJson);
    bind('BatchStatusUpdated', batches, BatchSummary.fromJson);
    bind('MachineStatusChanged', machines, Machine.fromJson);
    bind('DowntimeUpdated', downtimes, Downtime.fromJson);

    connection.onreconnecting(({error}) => _setStatus(HubStatus.reconnecting));
    connection.onreconnected(({connectionId}) async {
      _setStatus(HubStatus.connected);
      await _subscribe(connection);
    });
    connection.onclose(({error}) {
      _setStatus(HubStatus.offline);
      _scheduleRestart();
    });

    _connection = connection;
    _setStatus(HubStatus.connecting);
    try {
      await connection.start();
      _restartAttempt = 0;
      _setStatus(HubStatus.connected);
      await _subscribe(connection);
    } catch (e) {
      debugPrint('Hub start failed: $e');
      _setStatus(HubStatus.offline);
      _scheduleRestart();
    }
  }

  Future<void> _subscribe(HubConnection c) async {
    try {
      await c.invoke('SubscribeLineGroup', args: ['ALL']);
    } catch (e) {
      debugPrint('Subscribe failed: $e');
    }
  }

  /// Automatic reconnect only covers a dropped connection; a failed start/close is retried here with backoff.
  void _scheduleRestart() {
    if (_disposed || _restartTimer?.isActive == true || _tokens.accessToken == null) return;
    final delay = BackoffRetryPolicy.delayFor(_restartAttempt++, Random().nextDouble());
    _restartTimer = Timer(delay, () async {
      final old = _connection;
      _connection = null;
      try {
        await old?.stop();
      } catch (_) {}
      await start();
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    _restartTimer?.cancel();
    try {
      await _connection?.stop();
    } catch (_) {}
    for (final c in [_status, telemetry, scale, alerts, batches, machines, downtimes]) {
      await c.close();
    }
  }
}

/// Lives while a user is signed in; torn down on logout or server URL change.
final plantHubProvider = Provider<PlantHubClient?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final baseUrl = ref.watch(serverUrlProvider).value ?? AppConfig.defaultApiUrl;
  final tokens = ref.read(tokenHolderProvider);
  final bare = ref.read(bareDioProvider);
  final client = PlantHubClient(baseUrl, tokens, () async => await tokens.validAccessToken(bare) ?? '');
  client.start();
  ref.onDispose(client.dispose);
  return client;
});

final hubStatusProvider = StreamProvider<HubStatus>((ref) {
  final hub = ref.watch(plantHubProvider);
  if (hub == null) return Stream.value(HubStatus.offline);
  return (() async* {
    yield hub.status;
    yield* hub.statusStream;
  })();
});
