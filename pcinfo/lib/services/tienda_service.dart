import '../models/tienda.dart';
import 'backend_http.dart';

/// Fuente de la pestaña "Tienda Windows": el estado de la Store (GET) y la
/// instalación por pasos (POST + sondeo del avance).
abstract class TiendaService {
  Future<TiendaInfo> load();

  /// Arranca un paso de [PasoInstalar].
  Future<TareaTiendaInfo> instala(String paso);

  /// Estado de la instalación en curso (o de la última que terminó).
  Future<TareaTiendaInfo> tarea();

  /// Aborta la instalación en curso.
  Future<void> cancela();
}

class HttpTiendaService implements TiendaService {
  final Uri base;

  HttpTiendaService({String url = 'http://127.0.0.1:51247/tienda'})
      : base = Uri.parse(url);

  Uri _sub(String cola) => base.replace(path: '${base.path}$cola');

  @override
  Future<TiendaInfo> load() async {
    final json = await pideJson(
      base,
      espera: const Duration(seconds: 60),
      que: 'al leer la Tienda Windows',
    );
    return TiendaInfo.fromJson(json);
  }

  @override
  Future<TareaTiendaInfo> instala(String paso) async {
    final json = await enviaJson(
      _sub('/instalar'),
      {'paso': paso},
      espera: const Duration(seconds: 60),
      que: 'al iniciar la instalación',
    );
    return TareaTiendaInfo.fromJson(json);
  }

  @override
  Future<TareaTiendaInfo> tarea() async {
    final json = await pideJson(
      _sub('/tarea'),
      espera: const Duration(seconds: 20),
      que: 'al consultar el avance',
    );
    return TareaTiendaInfo.fromJson(json);
  }

  @override
  Future<void> cancela() async {
    await enviaJson(
      _sub('/cancelar'),
      const {},
      espera: const Duration(seconds: 20),
      que: 'al cancelar la instalación',
    );
  }
}
