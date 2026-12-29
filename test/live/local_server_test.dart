/// Medición contra el producto de verdad (PHP + PostgreSQL), no dobles.
///
/// Se ejecuta sólo cuando hay un servidor levantado:
///
///   OPENCLOCKIN_TEST_URL=http://127.0.0.1:8089 \
///   OPENCLOCKIN_TEST_CODE=EMP-001 OPENCLOCKIN_TEST_PASSWORD=... \
///   flutter test test/live/local_server_test.dart
///
/// Sin esas variables las pruebas se saltan: no se inventa un resultado.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openclockin_mobile/core/failures.dart';
import 'package:openclockin_mobile/data/api_client.dart';
import 'package:openclockin_mobile/data/punch_queue.dart';
import 'package:openclockin_mobile/services/punch_service.dart';

void main() {
  final base = Platform.environment['OPENCLOCKIN_TEST_URL'];
  final code = Platform.environment['OPENCLOCKIN_TEST_CODE'] ?? 'EMP-001';
  final password = Platform.environment['OPENCLOCKIN_TEST_PASSWORD'];
  final skip = base == null || password == null ? 'sin OPENCLOCKIN_TEST_URL / OPENCLOCKIN_TEST_PASSWORD' : null;

  ApiClient newClient([String? url]) =>
      ApiClient(baseUrl: Uri.parse(url ?? base!), timeout: const Duration(seconds: 10));

  test('la entrada por el API real: CSRF, cookie de sesión y estado del trabajador', () async {
    final api = newClient();
    addTearDown(api.close);

    final outcome = await api.login(code: code, password: password!);

    expect(outcome.status.account?.code, code);
    expect(outcome.status.worker?.name, isNotEmpty);
    expect(outcome.status.site?.token, isNotEmpty);
    expect(outcome.status.form?.csrf, isNotEmpty);
    expect(api.lastServerTime, isNotNull);
  }, skip: skip);

  test('credenciales malas contra el servidor real no abren sesión', () async {
    final api = newClient();
    addTearDown(api.close);

    await expectLater(
      api.login(code: code, password: 'no-es-la-clave'),
      throwsA(isA<LoginFailure>()),
    );
  }, skip: skip);

  test('fichar en línea escribe una marca con la hora del servidor', () async {
    final api = newClient();
    addTearDown(api.close);
    await api.login(code: code, password: password!);
    final status = await api.fetchStatus();
    final action = status.actions.primary;
    expect(action, isNotNull, reason: 'el servidor propone qué fichar');

    final before = DateTime.now().toUtc();
    final submission = await api.submitPunch(kind: action!.kind, idem: 'live.${before.microsecondsSinceEpoch}', csrf: status.form!.csrf);

    expect(submission.accepted, isTrue);
    expect(submission.duplicate, isFalse);
    expect(submission.punchId, isNotNull);

    final after = await api.fetchStatus(punchId: submission.punchId);
    final mark = after.period.firstWhere((item) => item.id == submission.punchId);
    expect(mark.serverUtc!.isAfter(before.subtract(const Duration(seconds: 5))), isTrue);
    expect(mark.origin, 'web');
    expect(mark.seal.state, anyOf('en_cola', 'sellada'));
  }, skip: skip);

  test('modo avión contra el servidor real: se guarda, se entrega una vez y no duplica', () async {
    // Primero se entra con red.
    final online = newClient();
    addTearDown(online.close);
    await online.login(code: code, password: password!);
    final status = await online.fetchStatus();
    final kind = status.actions.primary!.kind;
    final marksBefore = status.period.where((mark) => mark.kind == kind).length;

    // La cola y el servicio, con un cliente que apunta a un puerto cerrado
    // (modo avión: el paquete no sale).
    final queue = PunchQueue(InMemoryQueueStorage());
    await queue.load();
    final offlineApi = newClient('http://127.0.0.1:9');
    final offlineService = PunchService(api: offlineApi, queue: queue);

    final offlineResult = await offlineService.punch(kind: kind, label: 'Fichar $kind');

    expect(offlineResult.queuedOnly, isTrue, reason: 'sin red queda guardado');
    expect(queue.pending, hasLength(1));
    final idem = queue.pending.single.id;

    // Vuelve la red: el mismo servicio apuntando al servidor real.
    final recoveredService = PunchService(api: online, queue: queue);
    final report = await recoveredService.sync();

    expect(report.delivered, 1);
    expect(queue.pending, isEmpty);

    // El servidor tiene una marca más, no dos.
    final after = await online.fetchStatus();
    final marksAfter = after.period.where((mark) => mark.kind == kind).length;
    expect(marksAfter, marksBefore + 1, reason: 'una sola marca nueva');

    // Y reintentar el mismo _idem no crea otra.
    final repeat = await online.submitPunch(kind: kind, idem: idem, csrf: after.form!.csrf);
    expect(repeat.duplicate, isTrue);
    final third = await online.fetchStatus();
    expect(third.period.where((mark) => mark.kind == kind).length, marksAfter);
  }, skip: skip);
}
