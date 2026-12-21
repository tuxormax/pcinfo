//go:build windows

package collector

import (
	"context"
	_ "embed"
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"time"

	"golang.org/x/sys/windows"
)

//go:embed tienda/win10/tienda.ps1
var scriptTiendaWin10 []byte

//go:embed tienda/win11/tienda.ps1
var scriptTiendaWin11 []byte

// Windows 11 empieza en la build 22000. Cada versión tiene su script COMPLETO
// en su carpeta (tienda/win10, tienda/win11); no comparten nada.
const buildWin11 = 22000

var scriptTienda = func() []byte {
	if v := windows.RtlGetVersion(); v != nil && v.BuildNumber >= buildWin11 {
		return scriptTiendaWin11
	}
	return scriptTiendaWin10
}()

const timeoutEstadoTienda = 40 * time.Second

func estadoTienda() TiendaInfo {
	rep := TiendaInfo{OS: "windows", Supported: true, Elevated: isElevated()}
	if err := leeEstadoTienda(&rep); err != nil {
		rep.Reason = "No se pudo comprobar la Tienda: " + err.Error()
	}
	return rep
}

func leeEstadoTienda(rep *TiendaInfo) error {
	salida, err := os.CreateTemp("", "pcinfo-tienda-*.json")
	if err != nil {
		return err
	}
	salida.Close()
	defer os.Remove(salida.Name())

	if _, err := correPS("tienda", scriptTienda, timeoutEstadoTienda,
		"-Accion", "Estado", "-Salida", salida.Name()); err != nil {
		return err
	}
	datos, err := os.ReadFile(salida.Name())
	if err != nil {
		return err
	}
	return json.Unmarshal([]byte(strings.TrimPrefix(string(datos), "\ufeff")), rep)
}

func instalaPasoTienda(ctx context.Context, paso string) error {
	accion := "Servicios"
	if paso == PasoStore {
		accion = "Store"
	}
	return correTareaTiendaPS(ctx, "-Accion", accion)
}

// correTareaTiendaPS ejecuta el script publicando cada línea como un paso de
// la tarea. Mismo prefijo de nivel que Controladores (OK:, AVISO:, ERROR:,
// INFO:) — parteNivel() ya sabe leerlo.
func correTareaTiendaPS(ctx context.Context, args ...string) error {
	var ultimo string
	err := correPSFlujo(ctx, "tienda", scriptTienda, func(linea string) {
		nivel, texto := parteNivel(linea)
		ultimo = texto
		pasoTienda(nivel, texto)
	}, args...)
	if err != nil {
		if ultimo != "" {
			return fmt.Errorf("%s", ultimo)
		}
		return err
	}
	return nil
}
