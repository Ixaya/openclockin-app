/// Modelos del estado que publica `GET /api/estado`.
///
/// Las claves del JSON son las del contrato del servidor
/// (`web/docs/API-CONTRACT.md`, en español) y no se tocan: el servidor es la
/// fuente. Los nombres de las clases y de los campos de la app van en inglés.
library;

DateTime? _utc(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}

String? _text(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  return null;
}

int _count(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

Map<String, Object?> _map(Object? value) {
  if (value is Map) return value.map((k, v) => MapEntry(k.toString(), v));
  return const {};
}

/// La cuenta de la sesión (código y rol). Una cuenta sin persona enlazada no
/// ficha: es el caso de administración.
class Account {
  const Account({required this.code, required this.role});

  final String code;
  final String role;

  static Account? fromJson(Object? value) {
    final map = _map(value);
    final code = _text(map['codigo']);
    if (code == null) return null;
    return Account(code: code, role: _text(map['rol']) ?? 'worker');
  }
}

/// La persona identificada: a quién se le apuntan las marcas.
class Worker {
  const Worker({required this.id, required this.name, this.photoPath});

  final String id;
  final String name;
  final String? photoPath;

  /// Iniciales para el avatar cuando no hay foto.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.substring(0, 1).toUpperCase();
    if (parts.length == 1) return first;
    return first + parts[1].substring(0, 1).toUpperCase();
  }

  static Worker? fromJson(Object? value) {
    final map = _map(value);
    final id = _text(map['id']);
    if (id == null) return null;
    return Worker(
      id: id,
      name: _text(map['nombre']) ?? '',
      photoPath: _text(map['foto']),
    );
  }
}

/// El centro de trabajo de la marca.
class Site {
  const Site({required this.id, required this.name, required this.token});

  final String id;
  final String name;
  final String token;

  static Site? fromJson(Object? value) {
    final map = _map(value);
    final token = _text(map['token']);
    if (token == null) return null;
    return Site(id: _text(map['id']) ?? token, name: _text(map['nombre']) ?? '', token: token);
  }
}

/// Turno abierto, calculado por el servidor a partir de las marcas.
class Shift {
  const Shift({
    required this.startedUtc,
    required this.workedSeconds,
    required this.inMeal,
    required this.onBreak,
  });

  final DateTime? startedUtc;
  final int workedSeconds;
  final bool inMeal;
  final bool onBreak;

  static Shift? fromJson(Object? value) {
    final map = _map(value);
    if (map.isEmpty) return null;
    return Shift(
      startedUtc: _utc(map['inicioUtc']),
      workedSeconds: _count(map['trabajadoSeg']),
      inMeal: map['enComida'] == true,
      onBreak: map['enPausa'] == true,
    );
  }
}

/// Sello de una marca: `sellada` con constancia de tiempo, o `en_cola`.
class Seal {
  const Seal({required this.state, this.folio, this.sealedUtc, this.attempts = 0});

  final String state;
  final String? folio;
  final DateTime? sealedUtc;
  final int attempts;

  bool get isSealed => state == 'sellada';

  static Seal fromJson(Object? value) {
    final map = _map(value);
    return Seal(
      state: _text(map['estado']) ?? 'en_cola',
      folio: _text(map['folio']),
      sealedUtc: _utc(map['selloUtc']),
      attempts: _count(map['intentos']),
    );
  }
}

/// Una marca del libro, tal como la publica el servidor.
class PunchMark {
  const PunchMark({
    required this.id,
    required this.kind,
    required this.label,
    required this.serverUtc,
    required this.origin,
    required this.alternative,
    required this.seal,
    this.clockOffsetSeconds,
    this.incorporatedUtc,
    this.correctedBy,
    this.correctionReason,
    this.correctsId,
  });

  /// Identificador de la marca en el libro (`punch_uid`).
  final String id;

  /// Nombre de la interfaz del tipo: `entrada`, `salida`, `comida_inicio`…
  final String kind;

  /// Texto que pinta la interfaz: «salida», «fin de comida».
  final String label;

  /// La hora que manda: la del servidor, no la del teléfono.
  final DateTime? serverUtc;

  /// `web`, `terminal` o `api`.
  final String origin;

  /// Capturada sin red e incorporada después.
  final bool alternative;

  /// Desvío declarado del reloj del aparato (sólo marcas alternativas).
  final int? clockOffsetSeconds;

  /// Cuándo entró al libro (sólo marcas alternativas).
  final DateTime? incorporatedUtc;

  final Seal seal;

  /// Corrección: quién la corrigió, por qué y a cuál sustituye.
  final String? correctedBy;
  final String? correctionReason;
  final String? correctsId;

  bool get isCorrection => correctsId != null;

  static PunchMark? fromJson(Object? value) {
    final map = _map(value);
    final id = _text(map['id']);
    if (id == null) return null;
    final kind = _text(map['tipo']) ?? '';
    return PunchMark(
      id: id,
      kind: kind,
      label: _text(map['etiqueta']) ?? kind,
      serverUtc: _utc(map['servidorUtc']),
      origin: _text(map['origen']) ?? 'web',
      alternative: map['alternativa'] == true,
      clockOffsetSeconds: map['desvioRelojSegundos'] == null ? null : _count(map['desvioRelojSegundos']),
      incorporatedUtc: _utc(map['incorporadoEn']),
      seal: Seal.fromJson(map['sello']),
      correctedBy: _text(map['autor']),
      correctionReason: _text(map['motivo']),
      correctsId: _text(map['corrigeA']),
    );
  }

  static List<PunchMark> listFromJson(Object? value) {
    if (value is! List) return const [];
    return value.map(PunchMark.fromJson).whereType<PunchMark>().toList();
  }
}

/// Un botón de fichaje que propone el servidor, con sus palabras.
class PunchAction {
  const PunchAction({
    required this.kind,
    required this.label,
    required this.what,
    required this.detail,
    required this.primary,
  });

  /// `entrada`, `salida`, `comida_inicio`…
  final String kind;

  /// Texto del botón: «Fichar salida».
  final String label;

  /// «la salida» → «Vas a fichar la salida.»
  final String what;

  final String detail;
  final bool primary;

  static PunchAction? fromJson(Object? value) {
    final map = _map(value);
    final kind = _text(map['tipo']);
    if (kind == null) return null;
    return PunchAction(
      kind: kind,
      label: _text(map['etiqueta']) ?? kind,
      what: _text(map['que']) ?? '',
      detail: _text(map['detalle']) ?? '',
      primary: map['principal'] == true,
    );
  }
}

/// Los botones disponibles ahora según el servidor.
class PunchActions {
  const PunchActions({this.primary, this.secondary = const []});

  final PunchAction? primary;
  final List<PunchAction> secondary;

  bool get isEmpty => primary == null && secondary.isEmpty;

  static PunchActions fromJson(Object? value) {
    final map = _map(value);
    final secondary = map['secundarias'];
    return PunchActions(
      primary: PunchAction.fromJson(map['principal']),
      secondary: secondary is List
          ? secondary.map(PunchAction.fromJson).whereType<PunchAction>().toList()
          : const [],
    );
  }
}

/// `formulario`: el CSRF y la clave de idempotencia que hay que mandar.
class FormToken {
  const FormToken({required this.csrf, required this.idem, required this.target});

  final String csrf;
  final String idem;

  /// `action` del formulario: `/fichar` en web, `/t/<token>/fichar` en terminal.
  final String target;

  static FormToken? fromJson(Object? value) {
    final map = _map(value);
    final csrf = _text(map['csrf']);
    if (csrf == null) return null;
    return FormToken(
      csrf: csrf,
      idem: _text(map['idem']) ?? '',
      target: _text(map['destino']) ?? '/fichar',
    );
  }
}

/// `sellado`: si la instalación tiene PSC y cuántas marcas esperan constancia.
class Sealing {
  const Sealing({required this.active, required this.queued});

  final bool active;
  final int queued;

  static Sealing fromJson(Object? value) {
    final map = _map(value);
    return Sealing(active: map['activo'] == true, queued: _count(map['enCola']));
  }
}

/// Todo lo que pinta una pantalla, en una respuesta.
class ServerStatus {
  const ServerStatus({
    required this.serverNowUtc,
    required this.zone,
    required this.workDay,
    required this.mode,
    required this.account,
    required this.worker,
    required this.site,
    required this.shift,
    required this.actions,
    required this.form,
    required this.sealing,
    required this.period,
    this.lastPunch,
  });

  /// `now()` de PostgreSQL. Es la hora que se pinta y la que decide una marca.
  final DateTime? serverNowUtc;

  /// Zona IANA del centro (`America/Mexico_City`).
  final String zone;

  /// Día de trabajo del calendario del centro (`AAAA-MM-DD`).
  final String workDay;

  final String mode;
  final Account? account;
  final Worker? worker;
  final Site? site;
  final Shift? shift;
  final PunchMark? lastPunch;
  final PunchActions actions;
  final FormToken? form;
  final Sealing sealing;

  /// Las 40 marcas más recientes de la persona: el historial.
  final List<PunchMark> period;

  bool get hasWorker => worker != null;

  static ServerStatus fromJson(Map<String, Object?> json) {
    final server = _map(json['servidor']);
    final header = _map(json['acciones']);
    return ServerStatus(
      serverNowUtc: _utc(server['ahoraUtc']),
      zone: _text(server['zona']) ?? 'America/Mexico_City',
      workDay: _text(server['dia']) ?? '',
      mode: _text(json['modo']) ?? 'web',
      account: Account.fromJson(json['cuenta']),
      worker: Worker.fromJson(json['trabajador']),
      site: Site.fromJson(json['centro']),
      shift: Shift.fromJson(json['turno']),
      lastPunch: PunchMark.fromJson(json['ultima']),
      actions: PunchActions.fromJson(header),
      form: FormToken.fromJson(json['formulario']),
      sealing: Sealing.fromJson(json['sellado']),
      period: PunchMark.listFromJson(json['periodo']),
    );
  }
}
