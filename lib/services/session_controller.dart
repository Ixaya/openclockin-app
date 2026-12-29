/// Estado de la app y orquestación: sesión, estado del servidor, cola y
/// desbloqueo. La pantalla no habla con el API: habla con esto.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../core/failures.dart';
import '../data/api_client.dart';
import '../data/punch_queue.dart';
import '../data/session_store.dart';
import '../models/server_status.dart';
import 'biometric_gate.dart';
import 'location_service.dart';
import 'punch_service.dart';

enum AppStage {
  /// Leyendo lo guardado en el teléfono.
  loading,

  /// No hay sesión: pantalla de entrada.
  signedOut,

  /// Hay sesión guardada, pero la app está bloqueada (PIN o biometría).
  locked,

  /// Sesión abierta y desbloqueada.
  ready,
}

/// Normaliza lo que teclea el trabajador en «URL propia».
///
/// Acepta `fichaje.miempresa.mx`, `https://fichaje.miempresa.mx` y con
/// subcarpeta. Rechaza lo que no es http(s) —un `file://` o un `javascript:`
/// no son un servidor— y cualquier cosa sin host.
Uri? normalizeBaseUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;
  final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.hasQuery || uri.hasFragment) return null;
  return uri;
}

class SessionController extends ChangeNotifier {
  SessionController({
    required this.sessionStore,
    required this.queue,
    ApiClient Function(Uri baseUrl)? apiFactory,
    this.locationProvider = const DisabledLocationProvider(),
    this.biometricGate = const AlwaysOpenBiometricGate(),
  }) : _apiFactory = apiFactory ?? ((baseUrl) => ApiClient(baseUrl: baseUrl));

  final SessionStore sessionStore;
  final PunchQueue queue;
  final ApiClient Function(Uri baseUrl) _apiFactory;
  final LocationProvider locationProvider;
  final BiometricGate biometricGate;

  AppStage _stage = AppStage.loading;
  String? _error;
  String? _notice;
  bool _syncing = false;
  bool _locationConsent = false;
  GeofenceConfig? _geofence;
  StoredSession? _session;
  ApiClient? _api;
  PunchService? _punchService;
  ServerStatus? _status;
  Timer? _timer;

  AppStage get stage => _stage;
  String? get error => _error;
  String? get notice => _notice;
  bool get syncing => _syncing;
  bool get locationConsent => _locationConsent;
  GeofenceConfig? get geofence => _geofence;
  StoredSession? get session => _session;
  ApiClient? get api => _api;
  ServerStatus? get status => _status;
  List<QueuedPunch> get pending => queue.pending;
  List<QueuedPunch> get rejected => queue.rejected;
  int get pendingCount => queue.pending.length;
  bool get hasAppLock => _session?.hasAppLock ?? false;

  /// La hora del servidor estimada con el último desvío medido. La que manda
  /// sigue siendo la del servidor; esto sólo la pinta entre peticiones.
  DateTime? get estimatedServerNow {
    final offset = _api?.clockOffset;
    if (offset == null) return _api?.lastServerTime;
    return DateTime.now().toUtc().add(offset);
  }

  Future<void> bootstrap() async {
    await queue.load();
    _locationConsent = await sessionStore.hasLocationConsent();
    _geofence = await sessionStore.readGeofence();
    _session = await sessionStore.read();

    if (_session == null) {
      _stage = AppStage.signedOut;
      notifyListeners();
      return;
    }

    final baseUrl = Uri.tryParse(_session!.baseUrl);
    if (baseUrl == null) {
      _stage = AppStage.signedOut;
      notifyListeners();
      return;
    }

    _buildClient(baseUrl, _session!);
    if (_session!.hasAppLock) {
      _stage = AppStage.locked;
      notifyListeners();
      return;
    }
    await _openSession();
  }

  void _buildClient(Uri baseUrl, StoredSession session) {
    _api?.close();
    final api = _apiFactory(baseUrl);
    _api = api;
    _punchService = PunchService(
      api: api,
      queue: queue,
      captureLocation: _locationConsent ? () => locationProvider.capture() : null,
      geofence: _geofence,
    );
  }

  Future<void> _openSession() async {
    _stage = AppStage.loading;
    _error = null;
    notifyListeners();
    try {
      _status = await _api!.fetchStatus();
      if (_status!.account == null) {
        await _forgetSession();
        return;
      }
      _stage = AppStage.ready;
      _startTimer();
    } on NetworkFailure catch (failure) {
      // Sin red se abre igual: los fichajes se guardan y se entregan después.
      _stage = AppStage.ready;
      _notice = 'Sin conexión con ${_api!.baseUrl.host}. Los fichajes se guardan en el teléfono.';
      _error = failure.detail;
      _startTimer();
    } on ApiFailure catch (failure) {
      _stage = AppStage.ready;
      _notice = serverErrorText(failure.code);
      _startTimer();
    }
    notifyListeners();
    if (_stage == AppStage.ready) {
      await syncNow();
    }
  }

  /// Entra con el modo elegido en la pantalla de acceso.
  Future<void> signIn({
    required String baseUrlInput,
    required String workerCode,
    required String password,
  }) async {
    _error = null;
    _notice = null;
    final baseUrl = normalizeBaseUrl(baseUrlInput);
    if (baseUrl == null) {
      _error = serverErrorText('url');
      notifyListeners();
      return;
    }

    _stage = AppStage.loading;
    notifyListeners();

    final api = _apiFactory(baseUrl);
    final session = StoredSession(
      baseUrl: baseUrl.toString(),
      workerCode: workerCode.trim(),
      password: password,
    );

    try {
      final outcome = await api.login(code: workerCode.trim(), password: password);
      if (outcome.status.account == null) {
        throw LoginFailure('credenciales');
      }
      _api?.close();
      _api = api;
      _session = session;
      _status = outcome.status;
      _punchService = PunchService(
        api: api,
        queue: queue,
        captureLocation: _locationConsent ? () => locationProvider.capture() : null,
        geofence: _geofence,
      );
      await sessionStore.save(baseUrl: baseUrl.toString(), workerCode: workerCode.trim(), password: password);
      _stage = AppStage.ready;
      _startTimer();
      notifyListeners();
      await syncNow();
    } on LoginFailure catch (failure) {
      api.close();
      _stage = AppStage.signedOut;
      _error = serverErrorText(failure.code);
      notifyListeners();
    } on NetworkFailure catch (failure) {
      api.close();
      _stage = AppStage.signedOut;
      _error = 'No se pudo llegar a ${baseUrl.host}. Revisa la dirección y tu conexión.';
      _notice = failure.detail;
      notifyListeners();
    } on ApiFailure catch (failure) {
      api.close();
      _stage = AppStage.signedOut;
      _error = serverErrorText(failure.code);
      notifyListeners();
    }
  }

  /// Desbloqueo con PIN.
  Future<bool> unlockWithPin(String pin) async {
    if (!await sessionStore.verifyPin(pin)) return false;
    await _openSession();
    return _stage == AppStage.ready;
  }

  /// Desbloqueo con biometría del teléfono.
  Future<UnlockOutcome> unlockWithBiometrics() async {
    if (!(_session?.biometricsEnabled ?? false)) return UnlockOutcome.unavailable;
    final outcome = await biometricGate.authenticate('Desbloquea OpenClockIn para fichar');
    if (outcome == UnlockOutcome.success) {
      await _openSession();
    }
    return outcome;
  }

  Future<void> lock() async {
    _stopTimer();
    _stage = hasAppLock ? AppStage.locked : AppStage.signedOut;
    notifyListeners();
  }

  Future<void> signOut() async {
    _stopTimer();
    try {
      await _api?.logout();
    } on Exception {
      // Cerrar sesión en el teléfono no puede depender de que haya red.
    }
    await _forgetSession();
  }

  Future<void> _forgetSession() async {
    _stopTimer();
    await sessionStore.clearCredentials();
    _api?.close();
    _api = null;
    _punchService = null;
    _status = null;
    _session = null;
    _stage = AppStage.signedOut;
    notifyListeners();
  }

  /// Vuelve a pedir el estado (acciones, turno, historial, hora del servidor).
  Future<void> refresh() async {
    final api = _api;
    if (api == null || _stage != AppStage.ready) return;
    try {
      _status = await api.fetchStatus();
      _notice = null;
      if (_status!.account == null) {
        await _forgetSession();
        return;
      }
    } on NetworkFailure {
      _notice = 'Sin conexión. Los fichajes se guardan en el teléfono.';
    } on ApiFailure catch (failure) {
      _notice = serverErrorText(failure.code);
    }
    notifyListeners();
  }

  /// Ficha la acción que propuso el servidor.
  Future<PunchResult> punch(PunchAction action) async {
    final service = _punchService;
    if (service == null) {
      return const PunchResult(punch: null, errorCode: 'sesion');
    }
    final result = await service.punch(
      kind: action.kind,
      label: action.label,
      siteCode: _status?.site?.token,
    );
    await refresh();
    if (result.queuedOnly) {
      _notice = 'Fichaje guardado en el teléfono. Se enviará al volver la conexión.';
    } else if (result.delivered || result.duplicate) {
      _notice = 'Fichaje registrado con la hora del servidor.';
    } else if (result.errorCode != null) {
      _notice = serverErrorText(result.errorCode!);
    }
    _refreshQueue();
    notifyListeners();
    return result;
  }

  /// Reintenta la cola a mano (botón «Reintentar») o por temporizador.
  Future<SyncReport> syncNow() async {
    final service = _punchService;
    if (service == null || _syncing) return const SyncReport();
    _syncing = true;
    notifyListeners();
    try {
      final report = await service.sync();
      if (report.delivered > 0 || report.duplicates > 0) {
        _notice = 'Se enviaron los fichajes guardados.';
        unawaited(refresh());
      }
      return report;
    } finally {
      _syncing = false;
      _refreshQueue();
      notifyListeners();
    }
  }

  void _refreshQueue() {
    // `queue` es la única fuente; esto sólo avisa a quien escucha.
  }

  Future<void> setLocationConsent(bool consented) async {
    _locationConsent = consented;
    await sessionStore.setLocationConsent(consented);
    if (_api != null && _session != null) {
      _buildClient(Uri.parse(_session!.baseUrl), _session!);
    }
    notifyListeners();
  }

  Future<void> saveGeofence(GeofenceConfig? config) async {
    _geofence = config;
    await sessionStore.writeGeofence(config);
    if (_api != null && _session != null) {
      _buildClient(Uri.parse(_session!.baseUrl), _session!);
    }
    notifyListeners();
  }

  Future<void> setPin(String pin) async {
    await sessionStore.setPin(pin);
    _session = _session?.withLock(pinHash: 'set', pinSalt: 'set');
    notifyListeners();
  }

  Future<void> setBiometrics(bool enabled) async {
    await sessionStore.setBiometricsEnabled(enabled);
    _session = _session?.withLock(biometricsEnabled: enabled);
    notifyListeners();
  }

  Future<bool> biometricsAvailable() => biometricGate.isAvailable();

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(syncInterval, (_) {
      if (queue.pending.isEmpty) return;
      unawaited(syncNow());
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void clearNotice() {
    _notice = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTimer();
    _api?.close();
    super.dispose();
  }
}
