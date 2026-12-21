import 'dart:convert';
import 'dart:io';

import 'backend_http.dart';

/// Resultado de buscar y bajar la última versión publicada.
class VersionDescargada {
  final String version; // ej. "v1.9 Rev 60"
  final String ruta;

  const VersionDescargada(this.version, this.ruta);
}

/// Falló el certificado y la descarga se pasó al navegador: no es un error que
/// se enseñe.
class DescargaEnNavegador implements Exception {
  const DescargaEnNavegador();
}

/// Busca en las releases del repo público de PCInfo en GitHub la última que
/// trae un instalador para este sistema y lo baja a la carpeta de descargas.
class ActualizacionService {
  static const repo = 'tuxormax/pcinfo';

  /// [alAvanzar] recibe el texto de cada etapa ("Buscando…", "Descargando…").
  Future<VersionDescargada> descargaUltima(void Function(String) alAvanzar) async {
    final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      alAvanzar('Buscando la última versión en GitHub…');
      final lista = await _releases(cliente);
      for (final r in lista) {
        if (r['draft'] == true || r['prerelease'] == true) continue;
        final asset = _instaladorDe(r['assets'] as List? ?? const []);
        if (asset == null) continue;
        final nombre = (r['name'] as String?)?.trim();
        final version = (nombre == null || nombre.isEmpty)
            ? (r['tag_name'] as String? ?? '')
            : nombre;
        alAvanzar('Versión $version encontrada. Descargando…');
        final ruta = await _baja(
          cliente,
          asset['browser_download_url'] as String,
          asset['name'] as String,
        );
        return VersionDescargada(version, ruta);
      }
      throw BackendError(
        'No hay ninguna versión publicada con instalador para ${_plataforma()}.',
      );
    } on TlsException {
      // Windows sin el certificado raíz de GitHub: Dart no lo baja solo, el
      // navegador sí. La verificación no se desactiva.
      if (await _abrePaginaDescargas()) throw const DescargaEnNavegador();
      rethrow;
    } on SocketException catch (e) {
      throw BackendError('No se pudo conectar con GitHub. Revisa la conexión.',
          detalle: e.message);
    } finally {
      cliente.close(force: true);
    }
  }

  /// Abre la última release en el navegador para bajarla a mano.
  Future<bool> _abrePaginaDescargas() async {
    final programa = switch (_plataforma()) {
      'Windows' => 'explorer.exe',
      'Linux' => 'xdg-open',
      _ => 'open',
    };
    try {
      await Process.start(programa, ['https://github.com/$repo/releases/latest'],
          mode: ProcessStartMode.detached);
      return true;
    } on ProcessException {
      // Sin navegador que abrir: queda el error del certificado en pantalla.
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> _releases(HttpClient cliente) async {
    final req = await cliente.getUrl(
      Uri.parse('https://api.github.com/repos/$repo/releases?per_page=30'),
    );
    req.headers.set(HttpHeaders.userAgentHeader, 'PCInfo');
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final resp = await req.close().timeout(const Duration(seconds: 30));
    final cuerpo = await resp.transform(utf8.decoder).join();
    if (resp.statusCode != 200) {
      throw BackendError(
        resp.statusCode == 403
            ? 'GitHub limitó las consultas. Intenta de nuevo en unos minutos.'
            : 'GitHub respondió ${resp.statusCode} al buscar versiones.',
        detalle: cuerpo.length > 400 ? cuerpo.substring(0, 400) : cuerpo,
      );
    }
    return (jsonDecode(cuerpo) as List).cast<Map<String, dynamic>>();
  }

  /// El instalador de este sistema entre los archivos de una release.
  Map<String, dynamic>? _instaladorDe(List assets) {
    final ext = switch (_plataforma()) {
      'Windows' => '.exe',
      'Linux' => '.deb',
      _ => '.dmg',
    };
    final propios = assets
        .cast<Map<String, dynamic>>()
        .where((a) => (a['name'] as String).toLowerCase().endsWith(ext))
        .toList();
    if (propios.isEmpty) return null;
    // Con dos .exe (instalador y versionado) se prefiere el versionado.
    propios.sort((a, b) => (b['name'] as String).compareTo(a['name'] as String));
    return propios.firstWhere(
      (a) => (a['name'] as String).startsWith('pcinfo_'),
      orElse: () => propios.first,
    );
  }

  static String _plataforma() => Platform.isWindows
      ? 'Windows'
      : Platform.isLinux
          ? 'Linux'
          : 'macOS';

  Future<String> _baja(HttpClient cliente, String url, String nombre) async {
    final carpeta = _carpetaDescargas();
    await Directory(carpeta).create(recursive: true);
    final destino = '$carpeta${Platform.pathSeparator}$nombre';
    final parcial = File('$destino.part');
    final req = await cliente.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'PCInfo');
    final resp = await req.close();
    if (resp.statusCode != 200) {
      throw BackendError('La descarga falló (HTTP ${resp.statusCode}).');
    }
    final salida = parcial.openWrite();
    try {
      await resp.pipe(salida);
    } catch (e) {
      if (await parcial.exists()) await parcial.delete();
      throw BackendError('Se cortó la descarga.', detalle: '$e');
    }
    await parcial.rename(destino);
    return destino;
  }

  static String _carpetaDescargas() {
    final env = Platform.environment;
    final casa = Platform.isWindows ? env['USERPROFILE'] : env['HOME'];
    if (casa == null || casa.isEmpty) {
      throw const BackendError('No se encontró la carpeta personal del usuario.');
    }
    if (Platform.isLinux) {
      final xdg = Process.runSync('xdg-user-dir', ['DOWNLOAD']);
      final ruta = xdg.exitCode == 0 ? (xdg.stdout as String).trim() : '';
      if (ruta.isNotEmpty && ruta != casa) return ruta;
    }
    return '$casa${Platform.pathSeparator}Downloads';
  }
}
