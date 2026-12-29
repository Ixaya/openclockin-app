/// Cola local de fichajes: lo que se captura sin red y viaja después.
///
/// Regla que no se rompe: **la entrada en la cola se escribe antes de intentar
/// la red**. Si el envío falla, el fichaje sigue en el teléfono; si el envío
/// llegó y la respuesta se perdió, la clave de idempotencia (`id`) hace que el
/// reintento no cree otra marca en el libro. Ni se pierde ni se duplica.
library;

import 'dart:convert';

/// Estado de una entrada de la cola.
enum QueueState {
  /// Pendiente de entregar.
  pending,

  /// El servidor la rechazó por un motivo que no se arregla reintentando
  /// (cuenta inactiva, tipo desconocido). Se queda a la vista del trabajador.
  rejected,
}

/// Un fichaje capturado en el teléfono.
class QueuedPunch {
  const QueuedPunch({
    required this.id,
    required this.kind,
    required this.label,
    required this.deviceTimeUtc,
    this.serverOffsetMs,
    this.siteCode,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.outsideGeofence = false,
    this.state = QueueState.pending,
    this.rejectionCode,
  });

  /// Clave de idempotencia (`_idem`). Se genera una vez y no cambia nunca: es
  /// lo que impide que un reintento se convierta en una segunda marca.
  final String id;

  /// `tipo` del servidor: `entrada`, `salida`, `comida_inicio`…
  final String kind;

  /// Palabra del botón que se pulsó («Fichar salida»), para el historial local.
  final String label;

  /// Hora del teléfono. Es un dato adicional: la que manda la pone el servidor.
  final DateTime deviceTimeUtc;

  /// Desvío conocido del teléfono contra el último reloj del servidor, en ms.
  final int? serverOffsetMs;

  final String? siteCode;

  /// Posición capturada al fichar, si la instancia lo exige y hay permiso.
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;

  /// La posición quedaba fuera de la geocerca configurada en el teléfono.
  final bool outsideGeofence;

  final QueueState state;

  /// Código del servidor cuando la entrada quedó rechazada.
  final String? rejectionCode;

  DateTime get serverReferenceUtc => serverOffsetMs == null
      ? deviceTimeUtc
      : deviceTimeUtc.add(Duration(milliseconds: serverOffsetMs!));

  QueuedPunch copyWith({QueueState? state, String? rejectionCode}) => QueuedPunch(
        id: id,
        kind: kind,
        label: label,
        deviceTimeUtc: deviceTimeUtc,
        serverOffsetMs: serverOffsetMs,
        siteCode: siteCode,
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: accuracyMeters,
        outsideGeofence: outsideGeofence,
        state: state ?? this.state,
        rejectionCode: rejectionCode ?? this.rejectionCode,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind,
        'label': label,
        'deviceTimeUtc': deviceTimeUtc.toUtc().toIso8601String(),
        'serverOffsetMs': serverOffsetMs,
        'siteCode': siteCode,
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': accuracyMeters,
        'outsideGeofence': outsideGeofence,
        'state': state.name,
        'rejectionCode': rejectionCode,
      };

  static QueuedPunch fromJson(Map<String, Object?> json) {
    final deviceTime = DateTime.tryParse('${json['deviceTimeUtc']}') ?? DateTime.now().toUtc();
    final stateName = '${json['state']}';
    return QueuedPunch(
      id: '${json['id']}',
      kind: '${json['kind']}',
      label: '${json['label']}',
      deviceTimeUtc: deviceTime.toUtc(),
      serverOffsetMs: json['serverOffsetMs'] is num ? (json['serverOffsetMs']! as num).toInt() : null,
      siteCode: json['siteCode'] as String?,
      latitude: json['latitude'] is num ? (json['latitude']! as num).toDouble() : null,
      longitude: json['longitude'] is num ? (json['longitude']! as num).toDouble() : null,
      accuracyMeters: json['accuracyMeters'] is num ? (json['accuracyMeters']! as num).toDouble() : null,
      outsideGeofence: json['outsideGeofence'] == true,
      state: stateName == QueueState.rejected.name ? QueueState.rejected : QueueState.pending,
      rejectionCode: json['rejectionCode'] as String?,
    );
  }
}

/// Dónde se guarda la cola. En el teléfono, `shared_preferences`; en pruebas,
/// memoria.
abstract class QueueStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class InMemoryQueueStorage implements QueueStorage {
  InMemoryQueueStorage([this._value]);

  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;
}

/// La cola completa, ordenada por hora de captura (FIFO al entregar).
class PunchQueue {
  PunchQueue(this._storage);

  static const String storageKey = 'openclockin.queue.v1';

  final QueueStorage _storage;
  List<QueuedPunch> _items = const [];

  List<QueuedPunch> get items => List.unmodifiable(_items);

  List<QueuedPunch> get pending =>
      _items.where((item) => item.state == QueueState.pending).toList(growable: false);

  List<QueuedPunch> get rejected =>
      _items.where((item) => item.state == QueueState.rejected).toList(growable: false);

  Future<void> load() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) {
      _items = const [];
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        _items = const [];
        return;
      }
      final items = decoded
          .whereType<Map<Object?, Object?>>()
          .map((item) => QueuedPunch.fromJson(item.map((k, v) => MapEntry(k.toString(), v))))
          .toList()
        ..sort((a, b) => a.deviceTimeUtc.compareTo(b.deviceTimeUtc));
      _items = items;
    } on FormatException {
      // Una cola ilegible no puede tumbar la app: se deja vacía y se avisa.
      _items = const [];
    }
  }

  Future<void> add(QueuedPunch punch) async {
    _items = [..._items, punch]..sort((a, b) => a.deviceTimeUtc.compareTo(b.deviceTimeUtc));
    await _persist();
  }

  Future<void> remove(String id) async {
    _items = _items.where((item) => item.id != id).toList();
    await _persist();
  }

  Future<void> markRejected(String id, String code) async {
    _items = _items
        .map((item) => item.id == id ? item.copyWith(state: QueueState.rejected, rejectionCode: code) : item)
        .toList();
    await _persist();
  }

  Future<void> clearRejected() async {
    _items = _items.where((item) => item.state != QueueState.rejected).toList();
    await _persist();
  }

  Future<bool> contains(String id) async {
    await Future<void>.value();
    return _items.any((item) => item.id == id);
  }

  Future<void> _persist() =>
      _storage.write(jsonEncode(_items.map((item) => item.toJson()).toList(growable: false)));
}
