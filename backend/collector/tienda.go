package collector

import (
	"bufio"
	"context"
	"fmt"
	"io"
	"os/exec"
	"runtime"
	"strings"
	"sync"
	"time"
)

// Módulo "Tienda Windows": instala la Microsoft Store en equipos que no la
// traen (LTSC), en dos pasos: habilitar sus servicios e instalar sus paquetes.
// Todo el trabajo lo hace tienda/<version>/tienda.ps1.
//
// Contrato:
//
//	GET  /tienda           → TiendaInfo (servicios, componentes, si se puede operar)
//	POST /tienda/instalar  → {paso: "servicios"|"store"} → arranca la tarea
//	GET  /tienda/tarea     → TareaTiendaInfo (avance en vivo)
//	POST /tienda/cancelar  → aborta la tarea en curso
//
// Espejo en pcinfo/lib/models/tienda.dart.
//
// SOLO WINDOWS. ESCRIBE en el sistema: tarea en 2º plano con avance línea a
// línea, una sola a la vez y con administrador.

// PiezaTienda es un servicio o paquete que la Tienda necesita.
type PiezaTienda struct {
	Nombre string `json:"nombre"`
	OK     bool   `json:"ok"`
}

// Pasos que admite POST /tienda/instalar.
const (
	PasoServicios = "servicios"
	PasoStore     = "store"
)

// TiendaInfo es la respuesta de GET /tienda.
type TiendaInfo struct {
	OS          string        `json:"os"`
	Supported   bool          `json:"supported"`
	Elevated    bool          `json:"elevated"`
	Reason      string        `json:"reason"`
	Servicios   []PiezaTienda `json:"servicios"`
	Componentes []PiezaTienda `json:"componentes"`
}

// PasoTiendaTarea es una línea del registro de avance de una instalación.
type PasoTiendaTarea struct {
	When  string `json:"when"`
	Text  string `json:"text"`
	Level string `json:"level"` // info | ok | aviso | error
}

// TareaTiendaInfo es el estado de la instalación en curso (o de la última).
type TareaTiendaInfo struct {
	ID       string            `json:"id"`
	Paso     string            `json:"paso"`
	Running  bool              `json:"running"`
	Done     bool              `json:"done"`
	OK       bool              `json:"ok"`
	Started  string            `json:"started"`
	Finished string            `json:"finished"`
	Error    string            `json:"error"`
	Summary  string            `json:"summary"`
	Omitted  int               `json:"omitted"`
	Steps    []PasoTiendaTarea `json:"steps"`
}

// PeticionInstalar es el cuerpo de POST /tienda/instalar.
type PeticionInstalar struct {
	Paso string `json:"paso"` // servicios | store
}

// CollectTienda arma el estado del módulo.
func CollectTienda() TiendaInfo {
	rep := safe("tienda", estadoTienda)
	if rep.Servicios == nil {
		rep.Servicios = []PiezaTienda{}
	}
	if rep.Componentes == nil {
		rep.Componentes = []PiezaTienda{}
	}
	if rep.OS == "" {
		rep.OS = runtime.GOOS
	}
	return rep
}

// tareaTienda guarda el estado de la única instalación que puede correr a la
// vez (mutex propio: independiente del de Controladores, un técnico podría
// querer respaldar controladores mientras instala apps).
var tareaTienda = struct {
	sync.Mutex
	info   TareaTiendaInfo
	cancel context.CancelFunc
}{}

// IniciaInstalacion arranca la instalación en segundo plano.
func IniciaInstalacion(p PeticionInstalar) (TareaTiendaInfo, error) {
	if p.Paso != PasoServicios && p.Paso != PasoStore {
		return TareaTiendaInfo{}, fmt.Errorf("no se reconoce qué instalar")
	}
	rep := CollectTienda()
	if !rep.Supported {
		return TareaTiendaInfo{}, fmt.Errorf("%s", rep.Reason)
	}
	if !rep.Elevated {
		return TareaTiendaInfo{}, fmt.Errorf(
			"hace falta ejecutar PCInfo como administrador para instalar la Tienda")
	}

	tareaTienda.Lock()
	if tareaTienda.info.Running {
		tareaTienda.Unlock()
		return TareaTiendaInfo{}, fmt.Errorf("ya hay una instalación en curso; espera a que termine")
	}
	ctx, cancel := context.WithTimeout(context.Background(), timeoutTareaTienda)
	tareaTienda.cancel = cancel
	tareaTienda.info = TareaTiendaInfo{
		ID:      fmt.Sprintf("instalar-%d", time.Now().UnixNano()),
		Paso:    p.Paso,
		Running: true,
		Started: time.Now().Format("2006-01-02 15:04:05"),
		Steps:   []PasoTiendaTarea{},
	}
	info := tareaTienda.info
	tareaTienda.Unlock()

	go corretareaTienda(ctx, cancel, p)
	return info, nil
}

// EstadoTareaTienda devuelve una copia del estado actual (o el de la última).
func EstadoTareaTienda() TareaTiendaInfo {
	tareaTienda.Lock()
	defer tareaTienda.Unlock()
	info := tareaTienda.info
	info.Steps = append([]PasoTiendaTarea{}, tareaTienda.info.Steps...)
	return info
}

// CancelaTareaTienda aborta la instalación en curso, si la hay.
func CancelaTareaTienda() bool {
	tareaTienda.Lock()
	defer tareaTienda.Unlock()
	if !tareaTienda.info.Running || tareaTienda.cancel == nil {
		return false
	}
	tareaTienda.cancel()
	return true
}

// Cada app puede tardar minutos (descarga + instalación + DISM); una lista
// larga del catálogo podría acercarse a la media hora.
const timeoutTareaTienda = 45 * time.Minute

func corretareaTienda(ctx context.Context, cancel context.CancelFunc, p PeticionInstalar) {
	defer cancel()
	cierraTareaTienda(instalaPasoTienda(ctx, p.Paso))
}

func pasoTienda(nivel, texto string) {
	texto = strings.TrimSpace(texto)
	if texto == "" {
		return
	}
	tareaTienda.Lock()
	defer tareaTienda.Unlock()
	if !tareaTienda.info.Running {
		return
	}
	// Mismo tope y mismo criterio que Controladores: se conservan las
	// primeras líneas (qué se empezó a hacer) y las últimas (cómo acabó).
	if len(tareaTienda.info.Steps) >= maxPasosTienda {
		mitad := maxPasosTienda / 2
		tareaTienda.info.Omitted++
		tareaTienda.info.Steps[mitad] = PasoTiendaTarea{
			Text:  fmt.Sprintf("… (%d líneas intermedias omitidas)", tareaTienda.info.Omitted),
			Level: PasoInfo,
		}
		tareaTienda.info.Steps = append(tareaTienda.info.Steps[:mitad+1], tareaTienda.info.Steps[mitad+2:]...)
	}
	tareaTienda.info.Steps = append(tareaTienda.info.Steps, PasoTiendaTarea{
		When:  time.Now().Format("15:04:05"),
		Text:  recorta(texto, 400),
		Level: nivel,
	})
}

const maxPasosTienda = 400

func cierraTareaTienda(err error) {
	tareaTienda.Lock()
	defer tareaTienda.Unlock()
	tareaTienda.info.Running = false
	tareaTienda.info.Done = true
	tareaTienda.info.Finished = time.Now().Format("2006-01-02 15:04:05")
	tareaTienda.info.OK = err == nil
	if err != nil {
		tareaTienda.info.Error = err.Error()
		tareaTienda.info.Summary = "La instalación terminó con errores."
		return
	}
	if tareaTienda.info.Paso == PasoServicios {
		tareaTienda.info.Summary = "Servicios de la Tienda instalados."
		return
	}
	tareaTienda.info.Summary = "Microsoft Store instalada."
}

// correLineasTienda ejecuta un comando informando de CADA línea que imprime,
// en vivo (mismo helper que Controladores, con su propio nombre para no
// mezclar los dos módulos por accidente).
func correLineasTienda(ctx context.Context, cmd *exec.Cmd, linea func(string)) error {
	salida, err := cmd.StdoutPipe()
	if err != nil {
		return err
	}
	cmd.Stderr = cmd.Stdout
	if err := cmd.Start(); err != nil {
		return err
	}
	leeTienda(salida, linea)
	err = cmd.Wait()
	if ctx.Err() == context.DeadlineExceeded {
		return fmt.Errorf("la instalación tardó demasiado y se canceló")
	}
	if ctx.Err() == context.Canceled {
		return fmt.Errorf("la instalación se canceló")
	}
	return err
}

func leeTienda(r io.Reader, linea func(string)) {
	sc := bufio.NewScanner(r)
	sc.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	for sc.Scan() {
		if t := strings.TrimSpace(sc.Text()); t != "" {
			linea(t)
		}
	}
}
