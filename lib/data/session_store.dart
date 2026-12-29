/// Lo que la app guarda entre arranques.
///
/// Va en el almacén seguro del sistema (Keystore / Keychain): la contraseña y el
/// PIN son credenciales personales del trabajador y no se escriben en
/// `shared_preferences`.
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacén de secretos. Interfaz propia para poder probar sin Keystore.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Implementación real, sobre el almacén seguro del sistema.
class DeviceSecretStore implements SecretStore {
  DeviceSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) =>
      value == null ? _storage.delete(key: key) : _storage.write(key: key, value: value);
}

/// En memoria, para pruebas.
class InMemorySecretStore implements SecretStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }
}

/// Sesión guardada: a qué servidor, con qué código, y cómo se desbloquea.
class StoredSession {
  const StoredSession({
    required this.baseUrl,
    required this.workerCode,
    required this.password,
    this.pinHash,
    this.pinSalt,
    this.biometricsEnabled = false,
  });

  final String baseUrl;
  final String workerCode;
  final String password;
  final String? pinHash;
  final String? pinSalt;
  final bool biometricsEnabled;

  bool get hasPin => pinHash != null && pinSalt != null;
  bool get hasAppLock => hasPin || biometricsEnabled;

  StoredSession withLock({String? pinHash, String? pinSalt, bool? biometricsEnabled}) => StoredSession(
        baseUrl: baseUrl,
        workerCode: workerCode,
        password: password,
        pinHash: pinHash ?? this.pinHash,
        pinSalt: pinSalt ?? this.pinSalt,
        biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      );
}

/// Lectura y escritura de la sesión y de las preferencias de privacidad.
class SessionStore {
  SessionStore(this._store);

  static const String _kBaseUrl = 'openclockin.baseUrl';
  static const String _kWorker = 'openclockin.workerCode';
  static const String _kPassword = 'openclockin.password';
  static const String _kPinHash = 'openclockin.pinHash';
  static const String _kPinSalt = 'openclockin.pinSalt';
  static const String _kBiometrics = 'openclockin.biometrics';
  static const String _kLocationConsent = 'openclockin.locationConsent';
  static const String _kGeofence = 'openclockin.geofence';

  final SecretStore _store;

  Future<StoredSession?> read() async {
    final baseUrl = await _store.read(_kBaseUrl);
    final worker = await _store.read(_kWorker);
    final password = await _store.read(_kPassword);
    if (baseUrl == null || worker == null || password == null) return null;
    return StoredSession(
      baseUrl: baseUrl,
      workerCode: worker,
      password: password,
      pinHash: await _store.read(_kPinHash),
      pinSalt: await _store.read(_kPinSalt),
      biometricsEnabled: await _store.read(_kBiometrics) == '1',
    );
  }

  Future<void> save({required String baseUrl, required String workerCode, required String password}) async {
    await _store.write(_kBaseUrl, baseUrl);
    await _store.write(_kWorker, workerCode);
    await _store.write(_kPassword, password);
  }

  Future<void> clearCredentials() async {
    await _store.write(_kBaseUrl, null);
    await _store.write(_kWorker, null);
    await _store.write(_kPassword, null);
    await _store.write(_kPinHash, null);
    await _store.write(_kPinSalt, null);
    await _store.write(_kBiometrics, null);
  }

  /// Guarda el PIN como sal + SHA-256. No es un KDF caro a propósito: el PIN
  /// sólo abre la app en el teléfono de su dueño, y un KDF lento aquí sólo
  /// haría esperar en la puerta de la fábrica.
  Future<void> setPin(String pin) async {
    final salt = _randomHex(16);
    final hash = _hash(pin, salt);
    await _store.write(_kPinSalt, salt);
    await _store.write(_kPinHash, hash);
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _store.read(_kPinSalt);
    final hash = await _store.read(_kPinHash);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  Future<void> clearPin() async {
    await _store.write(_kPinSalt, null);
    await _store.write(_kPinHash, null);
  }

  Future<void> setBiometricsEnabled(bool enabled) => _store.write(_kBiometrics, enabled ? '1' : '0');

  Future<bool> hasLocationConsent() async => await _store.read(_kLocationConsent) == '1';

  Future<void> setLocationConsent(bool consented) =>
      _store.write(_kLocationConsent, consented ? '1' : '0');

  /// Geocerca configurada en el teléfono (la instancia aún no la publica).
  Future<GeofenceConfig?> readGeofence() async {
    final raw = await _store.read(_kGeofence);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return GeofenceConfig.fromJson(decoded.map((k, v) => MapEntry(k.toString(), v)));
    } on FormatException {
      return null;
    }
  }

  Future<void> writeGeofence(GeofenceConfig? config) =>
      _store.write(_kGeofence, config == null ? null : jsonEncode(config.toJson()));

  static String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  static String _randomHex(int bytes) {
    final random = Random.secure();
    return List<String>.generate(bytes, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}

/// Geocerca del centro, tal como se configura en el teléfono.
class GeofenceConfig {
  const GeofenceConfig({required this.latitude, required this.longitude, required this.radiusMeters});

  final double latitude;
  final double longitude;
  final double radiusMeters;

  Map<String, Object?> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'radiusMeters': radiusMeters,
      };

  static GeofenceConfig? fromJson(Map<String, Object?> json) {
    final lat = json['latitude'];
    final lng = json['longitude'];
    final radius = json['radiusMeters'];
    if (lat is! num || lng is! num || radius is! num) return null;
    return GeofenceConfig(
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      radiusMeters: radius.toDouble(),
    );
  }
}
