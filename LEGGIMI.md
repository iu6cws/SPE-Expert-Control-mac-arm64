# SPE Expert Control (macOS, Apple Silicon)

Pannello di controllo per SPE Expert 1.3K-FA / 1.5K-FA (Taurus) / 2K-FA via porta USB.

## Compilare l'app (una volta sola)

1. Apri Terminale ed esegui `xcode-select --install` (se non hai già Xcode o i Command Line Tools).
2. Nella cartella del progetto: `./build.sh`
3. L'app è in `build/SPE Expert Control.app`: trascinala in Applicazioni.

## Uso

- Collega la porta USB dell'amplificatore al Mac, scegli la porta `cu.usbserial-…`, premi **Connetti**.
- Baud predefinito 115200. Se resta "nessuna risposta" prova 57600 o 9600.
- Il display è la copia di quello dell'amplificatore (modo RCU): menu SET, schermate DISPLAY, CAT, logo
  di standby, cursore in negativo. Si aggiorna circa 2-3 volte al secondo.
- **OFF** va tenuto premuto 1 secondo. **ON** usa le linee DTR/RTS (stessa sequenza di MacExpert).
- Se l'amplificatore non invia la copia del display, l'app ripiega su un display ricostruito dalla
  stringa di stato (in quel caso la casella CAT resta vuota).
- I simboli grafici che non conosco appaiono come un puntino; il logo di standby è sostituito dalla
  sigla SPE nel carattere del display.
- Menu **Modello**: Automatico (riconosce l'amplificatore collegato) oppure 1.0K-TAURUS, 1.5K-TAURUS, 2K-FA,
  1.5K-FA, 1.3K-FA, 1K-FA. Cambia scritte e colori del pannello. Il 1K-FA è solo grafica: usa un altro protocollo.
- Menu **Lingua**: italiano o inglese. Le scelte restano memorizzate.
- Chiudi il programma Term/KTerm o altri software che usano la stessa porta.

## Senza compilare

`Resources/index.html` funziona anche aperto direttamente in Google Chrome (Web Serial):
stessa grafica, stessi comandi.

## Struttura

- `Sources/main.swift` – finestra nativa e porta seriale (termios).
- `Resources/index.html` – protocollo SPE, display LCD 240x64 a matrice di punti, tasti.

## Crediti

Il formato della copia del display (pacchetti 0x6A) è stato ricavato dal progetto open source
MacExpert di VU2CPL / VU3ESV (licenza MIT), dal quale provengono anche le due schermate usate in
modalità Demo.
