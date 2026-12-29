/// Los criterios de aceptación de la tarjeta, medidos aquí: sin red no se
/// pierde nada, al volver la red no se duplica, el doble toque no ficha dos
/// veces y un rechazo no se reintenta para siempre.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:openclockin_mobile/data/api_client.dart';
import 'package:openclockin_mobile/data/punch_queue.dart';
import 'package:openclockin_mobile/data/session_store.dart';
import 'package:openclockin_mobile/services/punch_service.dart';

import 'support/fakes.dart';

const String _csrf = 'csrf-de-prueba-0123456789abcdef';

void main() {
  late FakeServer server;
  late ApiClient api;
  late PunchQueue queue;
  late PunchService service;

  setUp(() async {
    server = FakeServer();
    api = ApiClient(baseUrl: Uri.parse('https://fichaje.prueba.mx'), client: server.client);
    queue = PunchQueue(InMemoryQueueStorage());
    await queue.load();
    service = PunchService(api: api, queue: queue);
  });

  test('fichar sin red guarda el fichaje en el teléfono', () async {
    server.online = false;

    final result = await service.punch(kind: 'entrada', label: 'Fichar entrada');

    expect(result.queuedOnly, isTrue);
    expect(result.delivered, isFalse);
    expect(queue.pending, hasLength(1));
    expect(server.createdCount, 0);
  });

  test('modo avión: al volver la red el fichaje aparece una sola vez', () async {
    server.online = false;
    await service.punch(kind: 'entrada', label: 'Fichar entrada');
    expect(queue.pending, hasLength(1));

    server.online = true;
    final report = await service.sync();

    expect(report.delivered, 1);
    expect(server.createdCount, 1);
    expect(queue.pending, isEmpty);

    // Y una segunda pasada no vuelve a mandar nada.
    await service.sync();
    expect(server.submitCalls, 1);
    expect(server.createdCount, 1);
  });

  test('un reintento de la misma clave no duplica la marca en el servidor', () async {
    // Caso real: el servidor escribió la marca y la respuesta se perdió.
    const idem = 'm.1766000000000.aabbccdd';
    await queue.add(QueuedPunch(
      id: idem,
      kind: 'entrada',
      label: 'Fichar entrada',
      deviceTimeUtc: DateTime.utc(2026, 12, 27, 20, 0),
    ));
    final firstTry = await api.submitPunch(kind: 'entrada', idem: idem, csrf: _csrf);
    expect(firstTry.accepted, isTrue);

    final report = await service.sync();

    expect(report.duplicates, 1);
    expect(server.createdCount, 1);
    expect(queue.pending, isEmpty);
  });

  test('el doble toque no encola ni ficha dos veces', () async {
    final firstTap = service.punch(kind: 'entrada', label: 'Fichar entrada');
    final secondTap = await service.punch(kind: 'entrada', label: 'Fichar entrada');
    final first = await firstTap;

    expect(secondTap.busy, isTrue);
    expect(first.delivered, isTrue);
    expect(server.createdCount, 1);
    expect(queue.items, isEmpty);
  });

  test('un rechazo del servidor queda a la vista y no se reintenta', () async {
    final result = await service.punch(kind: 'inventado', label: 'Fichar algo');

    expect(result.errorCode, 'tipo');
    expect(queue.rejected, hasLength(1));
    expect(queue.rejected.single.rejectionCode, 'tipo');

    final callsBefore = server.submitCalls;
    await service.sync();
    expect(server.submitCalls, callsBefore, reason: 'un rechazo no se reintenta solo');
    expect(queue.rejected, hasLength(1), reason: 'tampoco se borra: el trabajador tiene que verlo');
  });

  test('la clave de idempotencia tiene la forma que el servidor acepta', () {
    final key = service.newIdempotencyKey();
    expect(RegExp(r'^[A-Za-z0-9._:-]{1,128}$').hasMatch(key), isTrue, reason: key);
  });

  group('geocerca', () {
    test('la distancia entre dos puntos de Monterrey es la esperada', () {
      final distance = distanceMeters(25.6866, -100.3161, 25.6900, -100.3161);
      expect(distance, closeTo(378, 15));
    });

    test('fuera del radio avisa; dentro no', () {
      const geofence = GeofenceConfig(latitude: 25.6866, longitude: -100.3161, radiusMeters: 150);
      const inside = PunchLocation(latitude: 25.6870, longitude: -100.3161);
      const outside = PunchLocation(latitude: 25.6900, longitude: -100.3161);

      expect(isOutsideGeofence(geofence, inside), isFalse);
      expect(isOutsideGeofence(geofence, outside), isTrue);
    });

    test('sin geocerca o sin posición no se inventa un aviso', () {
      const location = PunchLocation(latitude: 25.6900, longitude: -100.3161);
      expect(isOutsideGeofence(null, location), isFalse);
      expect(isOutsideGeofence(const GeofenceConfig(latitude: 25.68, longitude: -100.31, radiusMeters: 10), null), isFalse);
    });
  });
}
