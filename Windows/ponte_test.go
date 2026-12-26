package main

import (
	"errors"
	"io"
	"strings"
	"sync"
	"testing"
	"time"
)

type finta struct {
	mu   sync.Mutex
	log  []string
	in   chan []byte
	fine chan struct{}
	una  sync.Once
}

func nuovaFinta() *finta       { return &finta{in: make(chan []byte, 9), fine: make(chan struct{})} }
func (f *finta) nota(s string) { f.mu.Lock(); f.log = append(f.log, s); f.mu.Unlock() }
func (f *finta) testo() string { f.mu.Lock(); defer f.mu.Unlock(); return strings.Join(f.log, " ") }
func (f *finta) Read(b []byte) (int, error) {
	select {
	case d := <-f.in:
		return copy(b, d), nil
	case <-f.fine:
		return 0, io.EOF
	}
}
func (f *finta) Write(b []byte) (int, error) { f.nota("W" + string(b)); return len(b), nil }
func (f *finta) Close() error                { f.una.Do(func() { close(f.fine) }); f.nota("C"); return nil }
func (f *finta) SetDTR(v bool) error         { f.nota(map[bool]string{true: "D1", false: "D0"}[v]); return nil }
func (f *finta) SetRTS(v bool) error         { f.nota(map[bool]string{true: "R1", false: "R0"}[v]); return nil }

func prova(t *testing.T, f *finta) (*ponte, func() string) {
	var mu sync.Mutex
	var ev []string
	b := &ponte{elenco: func() []string { return []string{"COM3"} }, kofi: func() {},
		emetti: func(s string) { mu.Lock(); ev = append(ev, s); mu.Unlock() },
		apri: func(n string, baud int) (porta, error) {
			if n != "COM3" || baud != 115200 {
				return nil, errors.New("no")
			}
			return f, nil
		}}
	return b, func() string {
		time.Sleep(30 * time.Millisecond)
		mu.Lock()
		defer mu.Unlock()
		return strings.Join(ev, "\n")
	}
}

func TestSequenza(t *testing.T) {
	f := nuovaFinta()
	b, ev := prova(t, f)
	b.ricevi(`{"cmd":"list"}`)
	b.ricevi(`{"cmd":"open","path":"COM3","baud":115200}`)
	for _, l := range []string{`true,"rts":false`, `false,"rts":false`, `false,"rts":true`} {
		b.ricevi(`{"cmd":"lines","dtr":` + l + `}`)
	}
	b.ricevi(`{"cmd":"write","b64":"VVU="}`)
	f.in <- []byte{0xAA, 0xAA}
	e := ev()
	if f.testo() != "D1 R0 D0 R0 D0 R1 WUU" {
		t.Fatal(f.testo())
	}
	if !strings.Contains(e, `"COM3"`) || !strings.Contains(e, `"ok":true`) || !strings.Contains(e, `"b64":"qqo="`) {
		t.Fatal(e)
	}
	b.ricevi(`{"cmd":"close"}`)
	b.ricevi(`{"cmd":"write","b64":"VVU="}`)
	if strings.Contains(ev(), "closed") {
		t.Fatal("chiusura voluta segnalata come guasto")
	}
}

func TestCavoStaccatoEdErrore(t *testing.T) {
	f := nuovaFinta()
	b, ev := prova(t, f)
	b.ricevi(`{"cmd":"open","path":"COM9","baud":115200}`)
	if !strings.Contains(ev(), `"ok":false`) {
		t.Fatal(ev())
	}
	b.ricevi(`{"cmd":"open","path":"COM3"}`)
	close(f.fine)
	f.una.Do(func() {})
	if strings.Count(ev(), "closed") != 1 {
		t.Fatal(ev())
	}
}
