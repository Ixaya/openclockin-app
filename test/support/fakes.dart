/// Dobles de prueba: un servidor de mentira que se comporta como el de verdad
/// (CSRF, `303` con `?marca=`, idempotencia por `_idem`) y una caída de red.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openclockin_mobile/core/failures.dart';
import 'package:openclockin_mobile/data/api_client.dart';
import 'package:openclockin_mobile/models/server_status.dart';

import 'fixtures.dart';

/// Servidor falso con la misma semántica que `POST /fichar`: un `_idem`
/// repetido contesta `duplicada=1` y no crea una marca nueva.
class FakeServer {
  FakeServer({this.online = true, this.authError});

  bool online;

  /// Si viene, `/entrar` contesta ese motivo (`credenciales`, `bloqueo`…).
  String? authError;

  final Map<String, String> _idemToPunch = {};
  final List<String> createdKinds = [];
  final List<String> seenIdem = [];
  int submitCalls = 0;
  int statusCalls = 0;
  String serverClock = '2026-12-27T20:15:30.123456Z';

  int get createdCount => createdKinds.length;

  http.Client get client => MockClient((request) async {
        if (!online) {
          throw http.ClientException('sin red', request.url);
        }
        final path = request.url.path;

        if (path.endsWith('/api/estado')) {
          statusCalls++;
          return http.Response(
            jsonEncode(statusJson()),
            200,
            headers: {
              'content-type': 'application/json',
              'x-hora-del-servidor': serverClock,
              // El servidor abre sesión anónima en la primera petición: así la
              // app aprende a guardar la cookie antes de entrar.
              'set-cookie': 'oci_sesion=${'a' * 64}; Path=/; HttpOnly; SameSite=Lax',
            },
          );
        }

        if (path.endsWith('/entrar')) {
          final form = Uri.splitQueryString(request.body);
          if (form['_csrf'] != 'csrf-de-prueba-0123456789abcdef') {
            return _redirect('/entrar?error=csrf');
          }
          if (authError != null) {
            return _redirect('/entrar?error=$authError');
          }
          if (form['codigo'] == null || form['contrasena'] == null || form['codigo']!.isEmpty) {
            return _redirect('/entrar?error=credenciales');
          }
          return _redirect('/panel');
        }

        if (path.endsWith('/fichar')) {
          submitCalls++;
          final form = Uri.splitQueryString(request.body);
          final idem = form['_idem'] ?? '';
          seenIdem.add(idem);
          final existing = _idemToPunch[idem];
          if (existing != null) {
            return _redirect('/fichar?marca=$existing&duplicada=1');
          }
          final kind = form['tipo'] ?? '';
          if (!const {'entrada', 'salida'}.contains(kind)) {
            return _redirect('/fichar?error=tipo');
          }
          final uid = 'uid-${createdKinds.length + 1}';
          _idemToPunch[idem] = uid;
          createdKinds.add(kind);
          return _redirect('/fichar?marca=$uid');
        }

        if (path.endsWith('/salir')) {
          return _redirect('/entrar');
        }

        return http.Response('no encontrado', 404);
      });

  static http.Response _redirect(String location) =>
      http.Response('', 303, headers: {'location': location});
}

/// Cliente para pruebas de pantalla: no sale a la red, devuelve el estado que
/// se le diga.
class FakeApiClient extends ApiClient {
  FakeApiClient({required super.baseUrl, this.status, this.offline = false})
      : super(client: MockClient((_) async => http.Response('', 500)));

  ServerStatus? status;
  bool offline;
  final List<String> submittedKinds = [];
  int loginCalls = 0;

  @override
  Future<ServerStatus> fetchStatus({String? punchId}) async {
    if (offline) throw NetworkFailure('sin red (doble de prueba)');
    return status ?? ServerStatus.fromJson(statusJson());
  }

  @override
  Future<LoginOutcome> login({required String code, required String password}) async {
    loginCalls++;
    if (offline) throw NetworkFailure('sin red (doble de prueba)');
    return LoginOutcome(status: status ?? ServerStatus.fromJson(statusJson()));
  }

  @override
  Future<PunchSubmission> submitPunch({
    required String kind,
    required String idem,
    required String csrf,
    String target = '/fichar',
    String? siteCode,
  }) async {
    if (offline) throw NetworkFailure('sin red (doble de prueba)');
    submittedKinds.add(kind);
    return const PunchSubmission(accepted: true, duplicate: false, punchId: 'uid-1');
  }

  @override
  Future<void> logout() async {}
}
