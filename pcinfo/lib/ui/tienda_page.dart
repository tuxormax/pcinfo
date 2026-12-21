import 'dart:async';

import 'package:flutter/material.dart';

import '../models/tienda.dart';
import '../services/backend_http.dart';
import '../services/tienda_service.dart';
import '../theme.dart';

const _ambar = Color(0xFFE3A84B);
const _rojo = Color(0xFFF2768D);

const _problemas = [
  'El equipo no arranca o muestra pantalla azul',
  'Pide la clave de recuperación de BitLocker',
  'Borrado de archivos del usuario',
  'Pantalla azul al imprimir',
  'Fallas al imprimir documentos',
  'Teclado y ratón USB sin funcionar en recuperación',
  'Linux deja de arrancar en equipos con arranque dual',
  'Deja de funcionar la activación no original KMS38',
  'Bocinas sin sonido y fallas de audio USB',
  'Cámara web que el equipo deja de reconocer',
  'Wi-Fi que no conecta a algunas redes',
  'Bluetooth: audífonos y manos libres fallan',
  'Touchpad o trackpad sin responder',
];

const _programas = [
  'Windows 10',
  'Windows 11',
  'Microsoft Office',
  'Adobe Photoshop',
  'Adobe Acrobat',
  'Adobe Illustrator',
  'Adobe Premiere Pro',
  'AutoCAD (Autodesk)',
  'CorelDRAW',
  'WinRAR',
];

/// Pestaña "Tienda Windows": instala la Microsoft Store en equipos que no la
/// traen (LTSC), en dos pasos. Escribe en el sistema, necesita administrador y
/// corre en 2º plano con avance en vivo.
class TiendaPage extends StatefulWidget {
  final TiendaInfo data;
  final TiendaService service;
  final Widget? avisoAccion;
  final VoidCallback? onRecargar;

  const TiendaPage({
    super.key,
    required this.data,
    required this.service,
    this.avisoAccion,
    this.onRecargar,
  });

  @override
  State<TiendaPage> createState() => _TiendaPageState();
}

class _TiendaPageState extends State<TiendaPage> {
  TareaTiendaInfo? _tarea;
  Timer? _reloj;
  String _fallo = '';

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  bool get _instalando => _tarea?.running ?? false;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    if (!d.supported) return _noDisponible(d);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!d.elevated) ...[_avisoAdmin(d), const SizedBox(height: 14)],
          if (_fallo.isNotEmpty || d.reason.isNotEmpty) ...[
            _caja(_rojo, Icons.error_outline_rounded,
                _fallo.isNotEmpty ? _fallo : d.reason),
            const SizedBox(height: 14),
          ],
          _tarjetaStore(d),
          if (_tarea != null && _tarea!.existe) ...[
            const SizedBox(height: 14),
            _panelTarea(_tarea!),
          ],
          const SizedBox(height: 14),
          _advertencia(),
          const SizedBox(height: 14),
          _enColumnas(
            _lista('Problemas conocidos de las actualizaciones de Windows',
                _problemas),
            _lista('Programas que podrían dejar de funcionar o dañarse',
                _programas),
          ),
          const SizedBox(height: 14),
          _caja(
            AppColors.textLow,
            Icons.info_outline_rounded,
            'Los paquetes los sirve Microsoft; los enlaces de descarga los '
            'resuelve store.rg-adguard.net (terceros, solo recibe el ProductId).',
          ),
        ],
      ),
    );
  }

  // ---- Estados especiales ----

  Widget _noDisponible(TiendaInfo d) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.block_rounded, size: 40, color: AppColors.textLow),
            const SizedBox(height: 14),
            Text(
              d.reason.isEmpty
                  ? 'Esta función solo está disponible en Windows.'
                  : d.reason,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMid, fontSize: kFont),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avisoAdmin(TiendaInfo d) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _ambar.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _ambar.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.admin_panel_settings_rounded, size: 18, color: _ambar),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Instalar apps de la Tienda necesita permisos de administrador.',
              style: TextStyle(color: AppColors.textHi, fontSize: kFont),
            ),
          ),
          if (widget.avisoAccion != null) ...[
            const SizedBox(width: 12),
            widget.avisoAccion!,
          ],
        ],
      ),
    );
  }

  Widget _caja(Color color, IconData icono, String texto) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 17, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: SelectableText(texto,
                style: const TextStyle(color: AppColors.textHi, fontSize: kFont)),
          ),
        ],
      ),
    );
  }

  // ---- Tarjeta de la Store ----

  BoxDecoration get _marco => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      );

  /// Dos bloques lado a lado; en ventana estrecha, uno debajo del otro.
  Widget _enColumnas(Widget a, Widget b) => LayoutBuilder(
        builder: (context, c) => c.maxWidth < 760
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [a, const SizedBox(height: 15), b],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: a),
                    const SizedBox(width: 15),
                    Expanded(child: b),
                  ],
                ),
              ),
      );

  Widget _tarjetaStore(TiendaInfo d) {
    final libre = d.puedeOperar && !_instalando;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: _marco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Microsoft Store en este equipo',
              style: TextStyle(
                  color: AppColors.textHi,
                  fontSize: kFont,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            d.tieneStore
                ? 'La Microsoft Store ya está instalada en este equipo.'
                : 'Este equipo no tiene la Microsoft Store (Windows LTSC). '
                    'Sigue los dos pasos en orden.',
            style: const TextStyle(color: AppColors.textLow, fontSize: kFont),
          ),
          const SizedBox(height: 14),
          _enColumnas(
            _paso(
              '1 · Servicios que necesita la Tienda',
              d.servicios,
              null,
              d.serviciosListos
                  ? 'Servicios instalados'
                  : 'Instalar servicios de la Tienda',
              d.serviciosListos ? Icons.check_rounded : Icons.settings_rounded,
              libre && !d.serviciosListos
                  ? () => _instala(PasoInstalar.servicios,
                      'Se instalarán los servicios de la Tienda en ESTE equipo.')
                  : null,
            ),
            _paso(
              '2 · Microsoft Store',
              d.componentes,
              d.storeCompleta
                  ? null
                  : d.serviciosListos
                      ? 'Listo para instalar.'
                      : 'Primero instala los servicios (paso 1).',
              d.storeCompleta
                  ? 'Windows Store instalada'
                  : 'Instalar Windows Store',
              d.storeCompleta ? Icons.check_rounded : Icons.download_rounded,
              libre && d.serviciosListos && !d.storeCompleta
                  ? () => _instala(PasoInstalar.store,
                      'Se instalará la Microsoft Store en ESTE equipo.')
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _paso(String titulo, List<PiezaTienda> piezas, String? nota,
      String boton, IconData icono, VoidCallback? accion) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titulo,
                  style: const TextStyle(
                      color: AppColors.textHi,
                      fontSize: kFont,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 18,
                runSpacing: 6,
                children: [
                  for (final p in piezas)
                    Text('${p.ok ? '✓' : '✕'} ${p.nombre}',
                        style: TextStyle(
                            color: p.ok ? AppColors.accent : AppColors.textMid,
                            fontSize: kFont)),
                ],
              ),
              if (nota != null) ...[
                const SizedBox(height: 10),
                Text(nota,
                    style: const TextStyle(
                        color: AppColors.textLow, fontSize: kFont)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: accion,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentDim,
              foregroundColor: AppColors.textHi,
              disabledBackgroundColor: AppColors.surfaceAlt,
              side: BorderSide(
                  color: accion != null ? AppColors.accent : AppColors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9)),
            ),
            icon: Icon(icono, size: 16),
            label: Text(boton,
                style: const TextStyle(
                    fontSize: kFont, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  // ---- Advertencia y listas ----

  Widget _advertencia() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _ambar.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _ambar),
        ),
        child: const Column(
          children: [
            Text('⚠ ADVERTENCIA',
                style: TextStyle(
                    color: _ambar,
                    fontSize: kFont * 2,
                    fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(
              'HABILITAR LAS ACTUALIZACIONES AUTOMÁTICAS PUEDE DAÑAR SU EQUIPO '
              'Y DESACTIVAR LOS PROGRAMAS NO ORIGINALES QUE TENGA INSTALADOS',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: _ambar, fontSize: kFont, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );

  Widget _lista(String titulo, List<String> renglones) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: _marco,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo,
                style: const TextStyle(
                    color: AppColors.textHi,
                    fontSize: kFont + 2,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final r in renglones)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('• $r',
                    style: const TextStyle(
                        color: AppColors.textMid, fontSize: kFont + 2)),
              ),
          ],
        ),
      );

  // ---- Instalación ----

  Future<void> _instala(String paso, String pregunta) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Microsoft Store',
            style: TextStyle(
                color: AppColors.textHi,
                fontSize: kFont,
                fontWeight: FontWeight.w700)),
        content: Text(pregunta,
            style: const TextStyle(
                color: AppColors.textMid, fontSize: kFont, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar',
                style: TextStyle(color: AppColors.textMid, fontSize: kFont)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Instalar',
                style: TextStyle(
                    color: AppColors.accent,
                    fontSize: kFont,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _fallo = '');
    try {
      final t = await widget.service.instala(paso);
      if (!mounted) return;
      setState(() => _tarea = t);
      _sondea();
    } on BackendError catch (e) {
      if (!mounted) return;
      setState(() => _fallo = e.toString());
    }
  }

  void _sondea() {
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) {
        t.cancel();
        return;
      }
      try {
        final info = await widget.service.tarea();
        if (!mounted) return;
        setState(() => _tarea = info);
        if (!info.running) {
          t.cancel();
          widget.onRecargar?.call();
        }
      } on BackendError catch (e) {
        t.cancel();
        if (!mounted) return;
        setState(() => _fallo = e.toString());
      }
    });
  }

  Future<void> _cancela() async {
    try {
      await widget.service.cancela();
    } on BackendError catch (e) {
      if (!mounted) return;
      setState(() => _fallo = e.toString());
    }
  }

  // ---- Panel de avance ----

  Widget _panelTarea(TareaTiendaInfo t) {
    final color = t.running
        ? AppColors.accent
        : t.ok
            ? AppColors.accent
            : _rojo;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (t.running)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.accent),
                )
              else
                Icon(t.ok ? Icons.check_circle_rounded : Icons.error_rounded,
                    size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.running
                      ? 'Instalando…'
                      : t.ok
                          ? t.summary
                          : (t.error.isEmpty ? 'La instalación falló.' : t.error),
                  style: TextStyle(
                      color: color, fontSize: kFont, fontWeight: FontWeight.w600),
                ),
              ),
              if (t.running)
                TextButton(
                  onPressed: _cancela,
                  child: const Text('Cancelar',
                      style: TextStyle(color: AppColors.textMid, fontSize: kFont)),
                ),
            ],
          ),
          if (t.steps.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 260),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: SingleChildScrollView(
                reverse: true,
                child: SelectableText(
                  t.steps
                      .map((p) => p.when.isEmpty ? p.text : '${p.when}  ${p.text}')
                      .join('\n'),
                  style: const TextStyle(
                      color: AppColors.textMid, fontSize: kFont, height: 1.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
