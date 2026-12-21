import 'package:flutter/material.dart';

import '../services/actualizacion_service.dart';
import '../services/backend_http.dart';
import '../theme.dart';
import '../version.dart';

/// Pestaña "Acerca de": identidad de la app y botón para bajar la última
/// versión publicada en el repo público de GitHub.
class AcercaPage extends StatefulWidget {
  final ActualizacionService servicio;

  AcercaPage({super.key, ActualizacionService? servicio})
      : servicio = servicio ?? ActualizacionService();

  @override
  State<AcercaPage> createState() => _AcercaPageState();
}

class _AcercaPageState extends State<AcercaPage> {
  bool _trabajando = false;
  String _mensaje = '';
  bool _fallo = false;

  Future<void> _descarga() async {
    setState(() {
      _trabajando = true;
      _fallo = false;
      _mensaje = 'Buscando la última versión en GitHub…';
    });
    try {
      final r = await widget.servicio.descargaUltima((t) {
        if (mounted) setState(() => _mensaje = t);
      });
      if (!mounted) return;
      setState(() => _mensaje = '✓ ${r.version} descargada en:\n${r.ruta}');
    } on DescargaEnNavegador {
      if (mounted) setState(() => _mensaje = '');
    } on BackendError catch (e) {
      if (!mounted) return;
      setState(() {
        _fallo = true;
        _mensaje = e.toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fallo = true;
        _mensaje = 'No se pudo descargar la última versión.\n\n$e';
      });
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(appName,
                    style: TextStyle(
                        color: AppColors.accent,
                        fontSize: 24,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _texto('Versión $appVersion Rev $appRevision'),
                _texto('Fecha de la revisión: $appFechaRevision'),
                _texto('Información, diagnóstico e inventario del equipo.'),
                _texto('Creado por $appAuthor'),
                const SizedBox(height: 14),
                Image.asset('assets/logo_seis_pie.png', width: 180),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _trabajando ? null : _descarga,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textMid,
                    backgroundColor: AppColors.surfaceAlt,
                    side: BorderSide(
                        color: _trabajando ? AppColors.border : AppColors.accent),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9)),
                  ),
                  icon: _trabajando
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.accent))
                      : const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Descargar última versión',
                      style: TextStyle(
                          fontSize: kFont, fontWeight: FontWeight.w600)),
                ),
                if (_mensaje.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SelectableText(
                    _mensaje,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: _fallo
                            ? const Color(0xFFF2768D)
                            : AppColors.textMid,
                        fontSize: kFont,
                        height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _texto(String t) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMid, fontSize: kFont)),
      );
}
