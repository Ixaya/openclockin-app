/// Contrato con el servidor: entrada, CSRF, cookie, `303` y desvío de reloj.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:openclockin_mobile/core/failures.dart';
import 'package:openclockin_mobile/data/api_client.dart';
import 'package:openclockin_mobile/services/session_controller.dart';

import 'support/fakes.dart';

void main() {
  group('entrada', () {
    test('el CSRF se pide antes de entrar y la cookie viaja en la segunda petición', () async {
      final server = FakeServer();
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      final outcome = await api.login(code: 'EMP-001', password: 'clave-de-prueba');

      expect(outcome.status.account?.code, 'EMP-001');
      expect(server.statusCalls, greaterThanOrEqualTo(2), reason: 'antes y después de entrar');
      expect(api.cookies, isNotEmpty, reason: 'la cookie de sesión se guarda para las siguientes');
    });

    test('credenciales malas se distinguen de un fallo de red', () async {
      final server = FakeServer(authError: 'credenciales');
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      await expectLater(
        api.login(code: 'EMP-001', password: 'mala'),
        throwsA(isA<LoginFailure>().having((failure) => failure.code, 'code', 'credenciales')),
      );
    });

    test('sin red el login falla con NetworkFailure, no con un código del servidor', () async {
      final server = FakeServer(online: false);
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      await expectLater(
        api.login(code: 'EMP-001', password: 'clave'),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });

  group('fichaje', () {
    test('una marca nueva contesta 303 con su uid', () async {
      final server = FakeServer();
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      final submission = await api.submitPunch(kind: 'entrada', idem: 'm.1.ab', csrf: 'csrf-de-prueba-0123456789abcdef');

      expect(submission.accepted, isTrue);
      expect(submission.duplicate, isFalse);
      expect(submission.punchId, 'uid-1');
    });

    test('la misma clave de idempotencia contesta duplicada=1 y no crea otra marca', () async {
      final server = FakeServer();
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      final first = await api.submitPunch(kind: 'entrada', idem: 'm.1.repetida', csrf: 'csrf-de-prueba-0123456789abcdef');
      final second = await api.submitPunch(kind: 'entrada', idem: 'm.1.repetida', csrf: 'csrf-de-prueba-0123456789abcdef');

      expect(first.accepted, isTrue);
      expect(second.accepted, isTrue);
      expect(second.duplicate, isTrue);
      expect(second.punchId, first.punchId);
      expect(server.createdCount, 1);
    });

    test('un tipo que el servidor no conoce vuelve como error y no como éxito', () async {
      final server = FakeServer();
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      final submission = await api.submitPunch(kind: 'inventado', idem: 'm.1.tipo', csrf: 'csrf-de-prueba-0123456789abcdef');

      expect(submission.accepted, isFalse);
      expect(submission.errorCode, 'tipo');
      expect(server.createdCount, 0);
    });
  });

  group('hora del servidor', () {
    test('la cabecera X-Hora-Del-Servidor fija el desvío del teléfono', () async {
      final server = FakeServer()..serverClock = '2026-12-27T20:15:30.000000Z';
      final api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);

      await api.fetchStatus();

      expect(api.lastServerTime, DateTime.parse('2026-12-27T20:15:30Z'));
      expect(api.clockOffset, isNotNull);
    });
  });

  group('dirección del servidor', () {
    test('sin esquema se asume https', () {
      expect(normalizeBaseUrl('fichaje.miempresa.mx')?.toString(), 'https://fichaje.miempresa.mx');
    });

    test('acepta una instancia en subcarpeta y conserva la ruta', () {
      final api = ApiClient(baseUrl: Uri.parse('https://miempresa.mx/fichaje/'));
      expect(api.endpoint('/api/estado').toString(), 'https://miempresa.mx/fichaje/api/estado');
    });

    test('rechaza esquemas que no son http(s) y direcciones sin host', () {
      expect(normalizeBaseUrl('file:///etc/passwd'), isNull);
      expect(normalizeBaseUrl('javascript:alert(1)'), isNull);
      expect(normalizeBaseUrl('   '), isNull);
      expect(normalizeBaseUrl('http://fichaje.miempresa.mx'), isNotNull);
    });
  });
}
