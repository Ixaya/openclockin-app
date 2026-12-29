/// Datos de prueba con la forma exacta del contrato (`GET /api/estado`).
/// Nada de personas reales: el trabajador es de mentira.
library;

import 'package:openclockin_mobile/models/server_status.dart';

Map<String, Object?> statusJson({
  String accountCode = 'EMP-001',
  String workerName = 'Trabajador de Prueba',
  bool withShift = false,
  List<Map<String, Object?>> period = const [],
}) {
  return {
    'servidor': {
      'ahoraUtc': '2026-12-27T20:15:30.123456Z',
      'zona': 'America/Mexico_City',
      'dia': '2026-12-27',
    },
    'modo': 'web',
    'cuenta': {'codigo': accountCode, 'rol': 'worker'},
    'trabajador': {'id': '11111111-1111-4111-8111-111111111111', 'nombre': workerName, 'foto': null},
    'centro': {'id': '22222222-2222-4222-8222-222222222222', 'nombre': 'Centro de Prueba', 'token': 'MTY-01'},
    'turno': withShift
        ? {'inicioUtc': '2026-12-27T14:00:00.000000Z', 'trabajadoSeg': 3661, 'enComida': false, 'enPausa': false}
        : null,
    'ultima': period.isEmpty ? null : period.last,
    'acciones': {
      'principal': {
        'tipo': 'entrada',
        'etiqueta': 'Fichar entrada',
        'que': 'la entrada',
        'detalle': 'Abre el turno con la hora del servidor.',
        'principal': true,
      },
      'secundarias': const <Map<String, Object?>>[],
    },
    'formulario': {
      'csrf': 'csrf-de-prueba-0123456789abcdef',
      'idem': 'idem-de-prueba',
      'destino': '/fichar',
    },
    'confirmacion': null,
    'sellado': {'activo': false, 'enCola': 0},
    'periodo': period,
  };
}

Map<String, Object?> markJson({
  String id = '33333333-3333-4333-8333-333333333333',
  String kind = 'entrada',
  String label = 'entrada',
  String serverUtc = '2026-12-27T14:00:00.123456Z',
  String origin = 'web',
  bool alternative = false,
  bool sealed = false,
}) {
  return {
    'id': id,
    'tipo': kind,
    'etiqueta': label,
    'servidorUtc': serverUtc,
    'origen': origin,
    'alternativa': alternative,
    'desvioRelojSegundos': null,
    'incorporadoEn': null,
    'hash': 'a' * 64,
    'sello': {
      'estado': sealed ? 'sellada' : 'en_cola',
      'folio': sealed ? 'FOLIO-1' : null,
      'politica': sealed ? '1.2.3.4.1' : null,
      'selloUtc': sealed ? '2026-12-27T14:05:00.000000Z' : null,
      'intentos': 0,
    },
  };
}

ServerStatus statusWithShift() => ServerStatus.fromJson(statusJson(withShift: true, period: [markJson()]));
