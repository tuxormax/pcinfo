#!/usr/bin/env bash
# Pruebas de la app Flutter de PCInfo con dos hilos fijos y limpieza de procesos.
#
#   ./herramientas/probar.sh                      # toda la carpeta test/
#   ./herramientas/probar.sh test/a_test.dart ... # solo esos archivos
#
# Si la corrida falla o se interrumpe quedan vivos flutter_tester y
# dart:frontend_s; el trap los mata por nombre exacto (nunca pkill -f).
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$RAIZ/pcinfo"

limpiar() {
    pkill -x flutter_tester 2>/dev/null || true
    pkill -x 'dart:frontend_s' 2>/dev/null || true
}
trap limpiar EXIT INT TERM

flutter test -j 2 "$@"
