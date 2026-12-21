import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcinfo/models/tienda.dart';
import 'package:pcinfo/services/tienda_service.dart';
import 'package:pcinfo/ui/tienda_page.dart';

class _Falso implements TiendaService {
  @override
  Future<TiendaInfo> load() async => const TiendaInfo();
  @override
  Future<TareaTiendaInfo> instala(String paso) async => const TareaTiendaInfo();
  @override
  Future<TareaTiendaInfo> tarea() async => const TareaTiendaInfo();
  @override
  Future<void> cancela() async {}
}

TiendaInfo _info({required bool servicios, bool store = false}) => TiendaInfo(
      os: 'windows',
      supported: true,
      elevated: true,
      servicios: [PiezaTienda(nombre: 'Licencias (ClipSVC)', ok: servicios)],
      componentes: [
        PiezaTienda(nombre: 'Microsoft Store', ok: store),
        PiezaTienda(nombre: 'Compras de la Tienda', ok: store),
      ],
    );

Future<void> _abre(WidgetTester t, TiendaInfo d) async {
  t.view.physicalSize = const Size(1280, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Scaffold(body: TiendaPage(data: d, service: _Falso())),
  ));
}

FilledButton _boton(WidgetTester t, String texto) => t.widget<FilledButton>(
      find.ancestor(of: find.text(texto), matching: find.byType(FilledButton)),
    );

void main() {
  testWidgets('sin servicios: solo el paso 1 está habilitado', (t) async {
    await _abre(t, _info(servicios: false));
    expect(_boton(t, 'Instalar servicios de la Tienda').onPressed, isNotNull);
    expect(_boton(t, 'Instalar Windows Store').onPressed, isNull);
    expect(find.text('Primero instala los servicios (paso 1).'), findsOneWidget);
    expect(find.text('Catálogo'), findsNothing);
    expect(find.textContaining('ADVERTENCIA'), findsWidgets);
  });

  testWidgets('con servicios listos se habilita el paso 2', (t) async {
    await _abre(t, _info(servicios: true));
    expect(_boton(t, 'Servicios instalados').onPressed, isNull);
    expect(_boton(t, 'Instalar Windows Store').onPressed, isNotNull);
  });

  testWidgets('con la Store instalada ambos pasos quedan hechos', (t) async {
    await _abre(t, _info(servicios: true, store: true));
    expect(_boton(t, 'Windows Store instalada').onPressed, isNull);
    expect(find.text('La Microsoft Store ya está instalada en este equipo.'),
        findsOneWidget);
  });
}
