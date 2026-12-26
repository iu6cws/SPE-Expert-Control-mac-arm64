// SPE Expert Control per Windows - ponte fra la porta seriale e l'interfaccia (index.html).
// Come nel guscio macOS, qui passano solo byte: protocollo e grafica stanno nella pagina.
package main

import (
	"encoding/base64"
	"encoding/json"
	"io"
	"sync"
)

// porta è la parte di go.bug.st/serial che serve al programma.
type porta interface {
	io.ReadWriteCloser
	SetDTR(bool) error
	SetRTS(bool) error
}

type comando struct {
	Cmd  string `json:"cmd"`
	Path string `json:"path"`
	Baud int    `json:"baud"`
	B64  string `json:"b64"`
	DTR  bool   `json:"dtr"`
	RTS  bool   `json:"rts"`
}

type ponte struct {
	apri   func(nome string, baud int) (porta, error)
	elenco func() []string
	emetti func(js string)
	kofi   func()

	mu   sync.Mutex
	p    porta
	coda chan func(porta) error
}

func (b *ponte) invia(v map[string]any) {
	j, err := json.Marshal(v)
	if err == nil {
		b.emetti("window.speNative.emit(" + string(j) + ")")
	}
}

func (b *ponte) ricevi(testo string) {
	var c comando
	if json.Unmarshal([]byte(testo), &c) != nil {
		return
	}
	switch c.Cmd {
	case "list":
		n := b.elenco()
		if n == nil {
			n = []string{}
		}
		b.invia(map[string]any{"ev": "ports", "ports": n})
	case "open":
		if c.Baud == 0 {
			c.Baud = 115200
		}
		b.apriPorta(c.Path, c.Baud)
	case "close":
		b.chiudi(nil)
	case "write":
		if d, err := base64.StdEncoding.DecodeString(c.B64); err == nil {
			b.accoda(func(p porta) error { _, err := p.Write(d); return err })
		}
	case "lines":
		// un errore sulle linee (adattatori che non le hanno) non deve chiudere la porta
		b.accoda(func(p porta) error { p.SetDTR(c.DTR); p.SetRTS(c.RTS); return nil })
	case "kofi":
		b.kofi()
	}
}

func (b *ponte) apriPorta(nome string, baud int) {
	b.chiudi(nil)
	p, err := b.apri(nome, baud)
	if err != nil {
		b.invia(map[string]any{"ev": "open", "ok": false, "error": err.Error()})
		return
	}
	coda := make(chan func(porta) error, 256)
	b.mu.Lock()
	b.p, b.coda = p, coda
	b.mu.Unlock()
	b.invia(map[string]any{"ev": "open", "ok": true})

	go func() { // scritture e linee DTR/RTS, nell'ordine in cui arrivano
		for f := range coda {
			if f(p) != nil {
				b.persa(p)
			}
		}
	}()
	go func() {
		buf := make([]byte, 4096)
		for {
			n, err := p.Read(buf)
			if n > 0 && b.attuale(p) {
				b.invia(map[string]any{"ev": "data", "b64": base64.StdEncoding.EncodeToString(buf[:n])})
			}
			if err != nil {
				b.persa(p)
				return
			}
		}
	}()
}

func (b *ponte) attuale(p porta) bool {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.p == p
}

// accoda non blocca mai la finestra: se il cavo non accetta più dati i comandi in eccesso si perdono.
func (b *ponte) accoda(f func(porta) error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.coda == nil {
		return
	}
	select {
	case b.coda <- f:
	default:
	}
}

// chiudi chiude la porta aperta; con solo != nil la chiude soltanto se è ancora quella.
func (b *ponte) chiudi(solo porta) bool {
	b.mu.Lock()
	p, coda := b.p, b.coda
	if p == nil || (solo != nil && p != solo) {
		b.mu.Unlock()
		return false
	}
	b.p, b.coda = nil, nil
	close(coda)
	b.mu.Unlock()
	p.Close()
	return true
}

func (b *ponte) persa(p porta) {
	if b.chiudi(p) {
		b.invia(map[string]any{"ev": "closed"})
	}
}
