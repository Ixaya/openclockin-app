/// La cola local: se escribe antes de la red, sobrevive al cierre y entrega en
/// orden.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:openclockin_mobile/data/punch_queue.dart';

void main() {
  final anchor = DateTime.utc(2026, 12, 27, 20, 0);

  QueuedPunch sample(String id, DateTime at, {QueueState state = QueueState.pending}) => QueuedPunch(
        id: id,
        kind: 'entrada',
        label: 'Fichar entrada',
        deviceTimeUtc: at,
        state: state,
      );

  test('lo que se guarda se vuelve a leer igual', () async {
    final storage = InMemoryQueueStorage();
    final queue = PunchQueue(storage);
    await queue.load();
    await queue.add(sample('m.1.aa', anchor));
    await queue.add(sample('m.2.bb', anchor.add(const Duration(minutes: 5))));

    final reopened = PunchQueue(storage);
    await reopened.load();

    expect(reopened.pending.map((item) => item.id).toList(), ['m.1.aa', 'm.2.bb']);
  });

  test('la entrega va en orden de captura aunque se añada fuera de orden', () async {
    final queue = PunchQueue(InMemoryQueueStorage());
    await queue.load();
    await queue.add(sample('m.2.bb', anchor.add(const Duration(minutes: 5))));
    await queue.add(sample('m.1.aa', anchor));

    expect(queue.pending.map((item) => item.id).toList(), ['m.1.aa', 'm.2.bb']);
  });

  test('entregada se quita; rechazada se queda marcada, no se pierde', () async {
    final queue = PunchQueue(InMemoryQueueStorage());
    await queue.load();
    await queue.add(sample('m.1.aa', anchor));
    await queue.add(sample('m.2.bb', anchor.add(const Duration(minutes: 5))));

    await queue.remove('m.1.aa');
    await queue.markRejected('m.2.bb', 'inactiva');

    expect(queue.pending, isEmpty);
    expect(queue.rejected.single.id, 'm.2.bb');
    expect(queue.rejected.single.rejectionCode, 'inactiva');
  });

  test('una cola ilegible no tumba la app: arranca vacía', () async {
    final queue = PunchQueue(InMemoryQueueStorage('esto no es json'));
    await queue.load();
    expect(queue.items, isEmpty);
  });

  test('la posición y el desvío de reloj viajan con el fichaje', () async {
    final queue = PunchQueue(InMemoryQueueStorage());
    await queue.load();
    await queue.add(QueuedPunch(
      id: 'm.3.cc',
      kind: 'salida',
      label: 'Fichar salida',
      deviceTimeUtc: anchor,
      serverOffsetMs: 1500,
      latitude: 25.6866,
      longitude: -100.3161,
      accuracyMeters: 12.5,
      outsideGeofence: true,
    ));

    final item = queue.items.single;
    expect(item.latitude, 25.6866);
    expect(item.serverOffsetMs, 1500);
    expect(item.outsideGeofence, isTrue);
    expect(item.serverReferenceUtc, anchor.add(const Duration(milliseconds: 1500)));
  });
}
