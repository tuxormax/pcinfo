// Modelos de la pestaña "Tienda Windows" — espejo del JSON de
// GET /tienda y GET /tienda/tarea
// (backend/collector/tienda.go).

/// Nivel de cada línea del registro de avance (igual que Controladores).
class PasoTiendaNivel {
  static const info = 'info';
  static const ok = 'ok';
  static const aviso = 'aviso';
  static const error = 'error';
}

/// Un servicio o paquete que la Microsoft Store necesita.
class PiezaTienda {
  final String nombre;
  final bool ok;

  const PiezaTienda({this.nombre = '', this.ok = false});

  factory PiezaTienda.fromJson(Map<String, dynamic> j) =>
      PiezaTienda(nombre: j['nombre'] ?? '', ok: j['ok'] ?? false);
}

List<PiezaTienda> _piezas(dynamic v) => (v as List? ?? const [])
    .map((e) => PiezaTienda.fromJson(e as Map<String, dynamic>))
    .toList();

/// Pasos que admite la instalación de la Tienda.
class PasoInstalar {
  static const servicios = 'servicios';
  static const store = 'store';
}

/// TiendaInfo es la respuesta de GET /tienda.
class TiendaInfo {
  final String os;
  final bool supported; // ¿el módulo existe en este sistema? (solo Windows)
  final bool elevated; // ¿el backend corre como administrador?
  final String reason;
  final List<PiezaTienda> servicios;
  final List<PiezaTienda> componentes; // el primero es la Store

  const TiendaInfo({
    this.os = '',
    this.supported = false,
    this.elevated = false,
    this.reason = '',
    this.servicios = const [],
    this.componentes = const [],
  });

  factory TiendaInfo.fromJson(Map<String, dynamic> j) => TiendaInfo(
        os: j['os'] ?? '',
        supported: j['supported'] ?? false,
        elevated: j['elevated'] ?? false,
        reason: j['reason'] ?? '',
        servicios: _piezas(j['servicios']),
        componentes: _piezas(j['componentes']),
      );

  /// Todo el módulo escribe en el sistema y necesita administrador.
  bool get puedeOperar => supported && elevated;

  bool get serviciosListos =>
      servicios.isNotEmpty && servicios.every((p) => p.ok);

  bool get tieneStore => componentes.isNotEmpty && componentes.first.ok;

  bool get storeCompleta =>
      componentes.isNotEmpty && componentes.every((p) => p.ok);
}

class PasoTienda {
  final String when;
  final String text;
  final String level; // ver PasoTiendaNivel

  const PasoTienda({this.when = '', this.text = '', this.level = ''});

  factory PasoTienda.fromJson(Map<String, dynamic> j) => PasoTienda(
        when: j['when'] ?? '',
        text: j['text'] ?? '',
        level: j['level'] ?? '',
      );
}

class TareaTiendaInfo {
  final String id;
  final String paso;
  final bool running;
  final bool done;
  final bool ok;
  final String started;
  final String finished;
  final String error;
  final String summary;
  final int omitted;
  final List<PasoTienda> steps;

  const TareaTiendaInfo({
    this.id = '',
    this.paso = '',
    this.running = false,
    this.done = false,
    this.ok = false,
    this.started = '',
    this.finished = '',
    this.error = '',
    this.summary = '',
    this.omitted = 0,
    this.steps = const [],
  });

  factory TareaTiendaInfo.fromJson(Map<String, dynamic> j) => TareaTiendaInfo(
        id: j['id'] ?? '',
        paso: j['paso'] ?? '',
        running: j['running'] ?? false,
        done: j['done'] ?? false,
        ok: j['ok'] ?? false,
        started: j['started'] ?? '',
        finished: j['finished'] ?? '',
        error: j['error'] ?? '',
        summary: j['summary'] ?? '',
        omitted: (j['omitted'] ?? 0) as int,
        steps: (j['steps'] as List?)
                ?.map((e) => PasoTienda.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );

  bool get existe => id.isNotEmpty;
}
