/// El corazón de la app: fichar sin perder ni duplicar.
///
/// Orden de las operaciones, y por qué:
/// 1. Se genera la clave de idempotencia **una vez** para este toque.
/// 2. Se escribe la entrada en la cola local **antes** de tocar la red.
/// 3. Se intenta entregar en orden. Si no hay red, la entrada se queda y el
///    botón de la pantalla dice que el fichaje está guardado en el teléfono.
/// 4. El servidor es quien deduplica: la misma clave reintentada contesta
///    `duplicada=1`; la marca no se crea dos veces.
///
/// El toque doble se corta aquí, no en la pantalla: mientras hay un fichaje en
/// vuelo, un segundo toque devuelve [PunchResult.busy] y no encola nada.
library;

import 'dart:math';

import '../core/failures.dart';
import '../data/api_client.dart';
import '../data/punch_queue.dart';
import '../data/session_store.dart';

/// Posición capturada al fichar.
class PunchLocation {
  const PunchLocation({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
}

/// Lo que devuelve un toque en el botón de fichar.
class PunchResult {
  const PunchResult({
    required this.punch,
    this.delivered = false,
    this.duplicate = false,
    this.busy = false,
    this.errorCode,
    this.queuedOnly = false,
  });

  const PunchResult.busy()
      : punch = null,
        delivered = false,
        duplicate = false,
        busy = true,
        errorCode = null,
        queuedOnly = false;

  final QueuedPunch? punch;

  /// El servidor confirmó la marca.
  final bool delivered;

  /// El servidor ya la tenía (mismo `_idem`, o el mismo tipo en 60 s).
  final bool duplicate;

  /// Se ignoró por doble toque.
  final bool busy;

  /// Rechazo con código del servidor.
  final String? errorCode;

  /// Quedó guardada en el teléfono, sin confirmar por el servidor.
  final bool queuedOnly;
}

/// Resultado de una pasada de entrega.
class SyncReport {
  const SyncReport({
    this.delivered = 0,
    this.duplicates = 0,
    this.rejected = 0,
    this.networkDown = false,
    this.failures = const {},
  });

  final int delivered;
  final int duplicates;
  final int rejected;
  final bool networkDown;

  /// `id` de la entrada → código del servidor (o `red`/`sesion`).
  final Map<String, String> failures;

  bool get touchedServer => delivered > 0 || duplicates > 0 || rejected > 0;
}

class PunchService {
  PunchService({
    required this.api,
    required this.queue,
    this.captureLocation,
    this.geofence,
    DateTime Function()? clock,
    Random? random,
  })  : _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final ApiClient api;
  final PunchQueue queue;

  /// Captura de posición. Se inyecta desde fuera para poder probar sin GPS.
  final Future<PunchLocation?> Function()? captureLocation;

  /// Geocerca configurada en el teléfono, si hay.
  final GeofenceConfig? geofence;

  final DateTime Function() _clock;
  final Random _random;

  bool _inFlight = false;
  bool _syncing = false;

  bool get isBusy => _inFlight;

  /// Ficha. Devuelve en qué quedó: entregado, guardado sin red o rechazado.
  Future<PunchResult> punch({
    required String kind,
    required String label,
    String? siteCode,
  }) async {
    if (_inFlight) {
      return const PunchResult.busy();
    }
    _inFlight = true;
    try {
      PunchLocation? location;
      if (captureLocation != null) {
        try {
          location = await captureLocation!();
        } on Exception {
          // Sin posición se ficha igual: el fichaje no depende del GPS.
          location = null;
        }
      }

      final entry = QueuedPunch(
        id: newIdempotencyKey(),
        kind: kind,
        label: label,
        deviceTimeUtc: _clock().toUtc(),
        serverOffsetMs: api.clockOffset?.inMilliseconds,
        siteCode: siteCode,
        latitude: location?.latitude,
        longitude: location?.longitude,
        accuracyMeters: location?.accuracyMeters,
        outsideGeofence: isOutsideGeofence(geofence, location),
      );

      await queue.add(entry);

      final report = await sync();

      if (!await queue.contains(entry.id)) {
        final failed = report.failures[entry.id];
        if (failed != null) {
          return PunchResult(punch: entry, errorCode: failed);
        }
        return PunchResult(punch: entry, delivered: true, duplicate: report.duplicates > 0);
      }

      final rejected = queue.rejected.where((item) => item.id == entry.id).toList();
      if (rejected.isNotEmpty) {
        return PunchResult(punch: entry, errorCode: rejected.first.rejectionCode);
      }

      return PunchResult(punch: entry, queuedOnly: true);
    } finally {
      _inFlight = false;
    }
  }

  /// Entrega la cola en orden. Una sola pasada a la vez: dos pasadas
  /// simultáneas mandarían la misma entrada dos veces (el servidor la
  /// deduplicaría igual, pero es trabajo tirado y ruido en el registro).
  Future<SyncReport> sync() async {
    if (_syncing) {
      return const SyncReport();
    }
    _syncing = true;
    try {
      final pending = queue.pending;
      if (pending.isEmpty) {
        return const SyncReport();
      }

      final failures = <String, String>{};
      var delivered = 0;
      var duplicates = 0;
      var rejected = 0;
      var networkDown = false;

      for (final entry in pending) {
        try {
          final csrf = await _csrfToken();
          final submission = await api.submitPunch(
            kind: entry.kind,
            idem: entry.id,
            csrf: csrf,
            siteCode: entry.siteCode,
          );

          if (submission.accepted) {
            await queue.remove(entry.id);
            if (submission.duplicate) {
              duplicates++;
            } else {
              delivered++;
            }
            continue;
          }

          final code = submission.errorCode ?? 'desconocido';
          if (submission.sessionExpired) {
            // Se queda en la cola: al volver a entrar se entrega.
            failures[entry.id] = code;
            networkDown = false;
            break;
          }
          await queue.markRejected(entry.id, code);
          rejected++;
          failures[entry.id] = code;
        } on NetworkFailure catch (error) {
          failures[entry.id] = 'red';
          _lastNetworkError = error.detail;
          networkDown = true;
          break;
        } on ApiFailure catch (error) {
          failures[entry.id] = error.code;
          break;
        }
      }

      return SyncReport(
        delivered: delivered,
        duplicates: duplicates,
        rejected: rejected,
        networkDown: networkDown,
        failures: failures,
      );
    } finally {
      _syncing = false;
    }
  }

  String? _lastNetworkError;

  /// Detalle del último fallo de red, para la pantalla de diagnóstico.
  String? get lastNetworkError => _lastNetworkError;

  String? _cachedCsrf;
  DateTime? _cachedCsrfAt;

  /// El CSRF se pide al estado y se reutiliza un rato: pedirlo por cada entrada
  /// de la cola haría N+1 peticiones al volver la red.
  Future<String> _csrfToken() async {
    final cached = _cachedCsrf;
    final at = _cachedCsrfAt;
    if (cached != null && at != null && _clock().difference(at) < const Duration(minutes: 5)) {
      return cached;
    }
    final status = await api.fetchStatus();
    final csrf = status.form?.csrf;
    if (csrf == null) {
      throw ApiFailure('csrf', detail: 'sin token en /api/estado');
    }
    _cachedCsrf = csrf;
    _cachedCsrfAt = _clock();
    return csrf;
  }

  /// Clave de idempotencia: `[A-Za-z0-9._:-]`, 128 caracteres como máximo (el
  /// servidor rechaza otra forma con `?error=idem`).
  String newIdempotencyKey() {
    final epochMs = _clock().toUtc().millisecondsSinceEpoch;
    final random = List<String>.generate(
      8,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'm.$epochMs.$random';
  }
}

/// Distancia en metros entre dos coordenadas (haversine). A mano para no
/// arrastrar un paquete de geometría por una fórmula de diez líneas.
double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000.0;
  const toRadians = pi / 180.0;
  final dLat = (lat2 - lat1) * toRadians;
  final dLon = (lon2 - lon1) * toRadians;
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(lat1 * toRadians) * cos(lat2 * toRadians) * sin(dLon / 2) * sin(dLon / 2);
  return 2 * earthRadius * asin(sqrt(min(1, a)));
}

/// ¿La posición queda fuera de la geocerca? Sin geocerca o sin posición no se
/// afirma nada: devolver `true` inventaría un aviso.
bool isOutsideGeofence(GeofenceConfig? geofence, PunchLocation? location) {
  if (geofence == null || location == null) return false;
  final distance = distanceMeters(geofence.latitude, geofence.longitude, location.latitude, location.longitude);
  return distance > geofence.radiusMeters;
}
