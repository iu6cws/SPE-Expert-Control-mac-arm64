// SPE Expert Control per Windows: finestra WebView2 e porta COM.
package main

import (
	_ "embed"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sort"
	"syscall"
	"unsafe"

	webview2 "github.com/jchv/go-webview2"
	"go.bug.st/serial"
	"go.bug.st/serial/enumerator"
)

//go:embed pagina/index.html
var pagina []byte

const (
	titolo     = "SPE Expert Control"
	kofiURL    = "https://ko-fi.com/iu6cws"
	runtimeURL = "https://go.microsoft.com/fwlink/p/?LinkId=2124703"
)

// La pagina parla con l'app come su macOS: qui se ne crea l'equivalente.
//
//go:embed ponte.js
var ponteJS string

func elencoPorte() []string {
	nomi, err := serial.GetPortsList()
	if err != nil {
		return nil
	}
	usb := map[string]bool{}
	if d, err := enumerator.GetDetailedPortsList(); err == nil {
		for _, p := range d {
			usb[p.Name] = p.IsUSB
		}
	}
	sort.Slice(nomi, func(i, j int) bool { // prima le USB, poi in ordine di numero
		a, b := nomi[i], nomi[j]
		if usb[a] != usb[b] {
			return usb[a]
		}
		if len(a) != len(b) {
			return len(a) < len(b)
		}
		return a < b
	})
	return nomi
}

// DTR/RTS comandano l'accensione dell'amplificatore: la porta si apre con le linee basse.
func apriCOM(nome string, baud int) (porta, error) {
	return serial.Open(nome, &serial.Mode{BaudRate: baud, DataBits: 8, Parity: serial.NoParity,
		StopBits: serial.OneStopBit, InitialStatusBits: &serial.ModemOutputBits{}})
}

func apriBrowser(u string) { exec.Command("rundll32", "url.dll,FileProtocolHandler", u).Start() }

func messaggio(testo string, tipo uintptr) uintptr {
	a, _ := syscall.UTF16PtrFromString(titolo)
	b, _ := syscall.UTF16PtrFromString(testo)
	r, _, _ := syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(b)), uintptr(unsafe.Pointer(a)), tipo)
	return r
}

func main() {
	runtime.LockOSThread()
	base, err := os.UserCacheDir() // %LOCALAPPDATA%
	if err != nil {
		base = os.TempDir()
	}
	dati := filepath.Join(base, titolo)
	file := filepath.Join(dati, "index.html")
	os.MkdirAll(dati, 0o755)
	if err := os.WriteFile(file, pagina, 0o644); err != nil {
		messaggio(err.Error(), 0x10)
		return
	}

	k := uint(96) // con lo schermo ingrandito, ingrandisce anche la finestra
	if p := syscall.NewLazyDLL("user32.dll").NewProc("GetDpiForSystem"); p.Find() == nil {
		if d, _, _ := p.Call(); d >= 96 {
			k = uint(d)
		}
	}
	w := webview2.NewWithOptions(webview2.WebViewOptions{AutoFocus: true, DataPath: filepath.Join(dati, "WebView2"),
		WindowOptions: webview2.WindowOptions{Title: titolo, Width: 1276 * k / 96, Height: 557 * k / 96, IconId: 1, Center: true}})
	if w == nil {
		if messaggio("Manca Microsoft WebView2. Aprire la pagina per scaricarlo?\n\n"+
			"Microsoft WebView2 is missing. Open the download page?", 0x34) == 6 {
			apriBrowser(runtimeURL)
		}
		return
	}
	w.SetSize(int(776*k/96), int(370*k/96), webview2.HintMin)

	b := &ponte{apri: apriCOM, elenco: elencoPorte, kofi: func() { apriBrowser(kofiURL) },
		emetti: func(js string) { w.Dispatch(func() { w.Eval(js) }) }}
	w.Bind("speComando", b.ricevi)
	w.Init(ponteJS)
	w.Navigate((&url.URL{Scheme: "file", Path: "/" + filepath.ToSlash(file)}).String())
	w.Run()
	b.chiudi(nil)
}
