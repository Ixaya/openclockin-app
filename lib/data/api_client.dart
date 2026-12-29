/// Cliente HTTP del producto (`docs/HTTP-API.md`).
///
/// La app habla con el mismo API que la web: formulario de entrada con `_csrf`,
/// cookie de sesión `oci_sesion` y `POST /fichar` con `_idem`. No hay ninguna
/// ruta nueva inventada para móvil; si el servidor cambia, cambia este fichero.
///
/// Dos cosas que este cliente **no** hace a propósito:
/// - no sigue redirecciones: el `303` que contesta `/entrar` y `/fichar` es la
///   respuesta que dice qué pasó (`?marca=`, `?duplicada=1`, `?error=`), y
///   seguirla a ciegas convierte un error en una pantalla en blanco;
/// - no manda la hora: el servidor la pone con `now()` de PostgreSQL y la
///   publica en `X-Hora-Del-Servidor`, que aquí se lee para saber el desvío del
///   teléfono.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../core/failures.dart';
import '../models/server_status.dart';

/// Lo que contesta un fichaje.
class PunchSubmission {
  const PunchSubmission({required this.accepted, required this.duplicate, this.punchId, this.errorCode});

  /// La marca existe en el libro (nueva o la que ya había).
  final bool accepted;

  /// El servidor ya la tenía: mismo `_idem` o mismo tipo dentro de 60 s.
  final bool duplicate;

  final String? punchId;

  /// Código de `?error=` cuando no se aceptó.
  final String? errorCode;

  bool get sessionExpired => errorCode == 'sesion' || errorCode == 'csrf';
}

/// Resultado de entrar.
class LoginOutcome {
  const LoginOutcome({required this.status});

  final ServerStatus status;
}

class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client, this.timeout = requestTimeout})
      : _client = client ?? http.Client();

  /// Origen + ruta base de la instancia (`https://host` o `https://host/cliente`).
  final Uri baseUrl;

  final http.Client _client;
  final Duration timeout;

  final Map<String, String> _cookies = <String, String>{};

  /// `horaDelServidor - horaDelTeléfono`. Positivo: el teléfono va atrasado.
  Duration? clockOffset;

  /// La última hora de servidor vista (`X-Hora-Del-Servidor`).
  DateTime? lastServerTime;

  /// Se lee en las pruebas y en el diagnóstico de la pantalla de entrada.
  Map<String, String> get cookies => Map.unmodifiable(_cookies);

  void close() => _client.close();

  /// Resuelve una ruta del API sobre la URL base, respetando una subcarpeta.
  Uri endpoint(String path, [Map<String, String>? query]) {
    var prefix = baseUrl.path;
    while (prefix.endsWith('/')) {
      prefix = prefix.substring(0, prefix.length - 1);
    }
    final normalised = path.startsWith('/') ? path : '/$path';
    final base = Uri(
      scheme: baseUrl.scheme,
      userInfo: baseUrl.userInfo,
      host: baseUrl.host,
      port: baseUrl.hasPort ? baseUrl.port : null,
      path: '$prefix$normalised',
    );
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: query);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, String>? form,
    Map<String, String>? headers,
  }) async {
    final request = http.Request(method, endpoint(path, query))
      ..followRedirects = false
      ..headers['accept'] = 'application/json, text/html;q=0.9'
      ..headers['user-agent'] = 'OpenClockInMobile/$appVersion';
    if (_cookies.isNotEmpty) {
      request.headers['cookie'] = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    }
    if (form != null) {
      request.headers['content-type'] = 'application/x-www-form-urlencoded';
      request.body = Uri(queryParameters: form).query;
    }
    if (headers != null) {
      request.headers.addAll(headers);
    }

    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      _absorbCookies(response.headers);
      _readServerClock(response.headers);
      return response;
    } on TimeoutException {
      throw NetworkFailure('tiempo agotado en $method $path');
    } on SocketException catch (error) {
      throw NetworkFailure('sin red: ${error.message}');
    } on HandshakeException catch (error) {
      throw NetworkFailure('TLS: ${error.message}');
    } on http.ClientException catch (error) {
      throw NetworkFailure('conexión: ${error.message}');
    }
  }

  void _readServerClock(Map<String, String> headers) {
    final raw = headers['x-hora-del-servidor'];
    if (raw == null) return;
    final server = DateTime.tryParse(raw)?.toUtc();
    if (server == null) return;
    lastServerTime = server;
    clockOffset = server.difference(DateTime.now().toUtc());
  }

  static final RegExp _cookieSplit = RegExp(r',(?=\s*[^;,=\s]+=)');

  void _absorbCookies(Map<String, String> headers) {
    final raw = headers['set-cookie'];
    if (raw == null) return;
    for (final chunk in raw.split(_cookieSplit)) {
      final pair = chunk.split(';').first.trim();
      final equals = pair.indexOf('=');
      if (equals <= 0) continue;
      final name = pair.substring(0, equals).trim();
      final value = pair.substring(equals + 1).trim();
      if (value.isEmpty) {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
    }
  }

  /// `GET /api/estado`: todo lo que pinta una pantalla, incluido el CSRF.
  Future<ServerStatus> fetchStatus({String? punchId}) async {
    final response = await _send(
      'GET',
      '/api/estado',
      query: punchId == null ? null : {'marca': punchId},
    );
    if (response.statusCode != 200) {
      throw ApiFailure('respuesta', detail: 'GET /api/estado → ${response.statusCode}');
    }
    final decoded = _jsonObject(response.body);
    return ServerStatus.fromJson(decoded);
  }

  /// `POST /entrar`. Antes pide el CSRF con `GET /api/estado` (el servidor lo
  /// emite también sin identidad, que es justo para esto).
  Future<LoginOutcome> login({required String code, required String password}) async {
    final status = await fetchStatus();
    final form = status.form;
    if (form == null) {
      throw ApiFailure('csrf', detail: 'sin token en /api/estado');
    }

    final response = await _send('POST', '/entrar', form: {
      '_csrf': form.csrf,
      'codigo': code,
      'contrasena': password,
    });
    if (response.statusCode != 303) {
      throw ApiFailure('respuesta', detail: 'POST /entrar → ${response.statusCode}');
    }
    final reason = _rejectionOf(response.headers['location']);
    if (reason != null) {
      throw LoginFailure(reason);
    }

    // Al entrar se estrena token y CSRF: el estado se vuelve a pedir.
    final after = await fetchStatus();
    if (after.account == null) {
      throw LoginFailure('credenciales');
    }
    return LoginOutcome(status: after);
  }

  /// `POST /fichar`. [idem] es la clave que impide duplicar: la misma clave
  /// reintentada contesta `duplicada=1` en vez de crear otra marca.
  Future<PunchSubmission> submitPunch({
    required String kind,
    required String idem,
    required String csrf,
    String target = '/fichar',
    String? siteCode,
  }) async {
    final form = <String, String>{
      '_csrf': csrf,
      '_idem': idem,
      'tipo': kind,
    };
    if (siteCode != null && siteCode.isNotEmpty) {
      form['centro'] = siteCode;
    }

    final response = await _send('POST', target, form: form);
    if (response.statusCode != 303) {
      throw ApiFailure('respuesta', detail: 'POST $target → ${response.statusCode}');
    }

    final location = response.headers['location'] ?? '';
    final rejection = _rejectionOf(location);
    if (rejection != null) {
      return PunchSubmission(accepted: false, duplicate: false, errorCode: rejection);
    }

    final uri = Uri.tryParse(location);
    final punchId = uri?.queryParameters['marca'];
    return PunchSubmission(
      accepted: punchId != null,
      duplicate: uri?.queryParameters['duplicada'] == '1',
      punchId: punchId,
      errorCode: punchId == null ? 'respuesta' : null,
    );
  }

  /// `POST /salir`: borra la sesión en la base y la cookie.
  Future<void> logout() async {
    final status = await fetchStatus();
    final csrf = status.form?.csrf;
    if (csrf == null) return;
    await _send('POST', '/salir', form: {'_csrf': csrf});
    _cookies.clear();
  }

  /// Del `Location` del `303` saca el motivo del rechazo, si lo hay.
  String? _rejectionOf(String? location) {
    if (location == null || location.isEmpty) return null;
    final uri = Uri.tryParse(location);
    final query = uri?.queryParameters ?? const <String, String>{};
    final error = query['error'];
    if (error != null) return error;
    final motive = query['motivo'];
    if (motive != null) return motive;
    return null;
  }

  Map<String, Object?> _jsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) return decoded;
      if (decoded is Map) return decoded.map((k, v) => MapEntry(k.toString(), v));
    } on FormatException catch (error) {
      throw ApiFailure('respuesta', detail: 'JSON inválido: ${error.message}');
    }
    throw ApiFailure('respuesta', detail: 'el cuerpo no es un objeto JSON');
  }
}
