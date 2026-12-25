# SPE Expert Control – macOS (Apple Silicon)

▶️ **Video:** [SPE Expert Control on YouTube](https://youtu.be/Oo_oAqwAVqg)

A native macOS control panel for **SPE Expert 1.3K-FA / 1.5K-FA "Taurus" / 2K-FA** solid-state linear amplifiers, connected over the amplifier's USB port. The window reproduces the look of the real front panel, with a dot-matrix copy of the amplifier's LCD and all the front-panel keys.

Built and tested on a Mac mini M4 with an SPE Expert 1.5K-FA.

![SPE Expert Control](docs/images/screenshot.png)

## Features

- **Mirrored LCD** – the 240×64 dot-matrix display is a live copy of the amplifier's own screen (RCU mode): power and PA current bar graphs, IN / BAND / ANT / BNK / CAT / OUT / SWR / TEMP status line, SET menus, DISPLAY pages, CAT setup, standby screen and inverted cursor. Refreshed about 2–3 times per second.
- **Front-panel keys** – INPUT, ANT, ◀ BAND / BAND ▶, L− / L+, C− / C+, TUNE, ◀▲ / ▶▼, CAT, SET, DISPLAY, POWER, OPERATE, ON and OFF.
- **Status LEDs** – ON, OP, TX, TUNE, SET, AL.
- **Safe power control** – OFF must be held for 1 second; ON uses the DTR/RTS lines (same sequence as MacExpert).
- **Fallback display** – if the amplifier does not send the display copy, the app rebuilds the screen from the status string (the CAT field stays empty in that case).
- **Demo mode** – a simulator that sends nothing to the amplifier, handy to try the interface.
- **☕ Buy me a Coffee** button (Ko-fi) in the top bar.
- **Runs in Chrome too** – `Resources/index.html` opened directly in Google Chrome works through Web Serial, with the same graphics and commands.

## Download

Get `SPE-Expert-Control-1.1-macOS-arm64.zip` from the [Releases](../../releases) page (Apple Silicon, macOS 13+), unzip it and drag **SPE Expert Control.app** to Applications. The app is not notarized: if macOS blocks it the first time, open *System Settings → Privacy & Security* and choose *Open Anyway*.

## Requirements

- Mac with Apple Silicon, macOS 13 Ventura or later
- Apple Command Line Tools (`xcode-select --install`) – Xcode is not required
- USB cable from the amplifier (the port shows up as `cu.usbserial-…`)

## Build

```bash
xcode-select --install   # only if the Command Line Tools are missing
./build.sh
```

The app is created in `build/SPE Expert Control.app` (ad-hoc signed) and launched automatically. Drag it into Applications.

## Usage

1. Connect the amplifier's USB port to the Mac.
2. Choose the `cu.usbserial-…` port and press **Connetti** (Connect).
3. Default speed is 115200 baud. If you get "no response", try 57600 or 9600.
4. Close Term/KTerm or any other program using the same serial port.

Notes: unknown graphic symbols are drawn as a single dot, and the standby logo is replaced by the word EXPERT.

## Project structure

| Path | Content |
|---|---|
| `Sources/main.swift` | Native Cocoa window (WKWebView) and serial port handling (termios, DTR/RTS) |
| `Resources/index.html` | SPE protocol, 240×64 dot-matrix LCD renderer, front-panel keys, demo simulator |
| `build.sh` | Builds and signs the `.app` with `swiftc` |
| `LEGGIMI.md` | Instructions in Italian |

The user interface is currently in Italian.

## Credits

The format of the display-copy packets (0x6A) was derived from the open-source **MacExpert** project by VU2CPL / VU3ESV (MIT license), which is also the source of the two screens used in Demo mode.

## Author

Damian, **IU6CWS** – Cupello (JN72ib), Italy. 73!

- 🌐 QRZ.com: [qrz.com/db/IU6CWS](https://www.qrz.com/db/IU6CWS)
- ▶️ YouTube: [Radio Station IU6CWS](https://www.youtube.com/@RadioStationIU6CWS)
- 💻 GitHub: [github.com/iu6cws](https://github.com/iu6cws)
- ☕ Ko-fi: [ko-fi.com/iu6cws](https://ko-fi.com/iu6cws)

## License

© 2026 Damian, IU6CWS (Cupello, Italy – JN72ib). PolyForm Noncommercial 1.0.0 – free for personal, amateur radio and other non-commercial use; commercial use only with the author's written permission. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).

SPE and Expert are trademarks of their respective owner. This is an unofficial, independent project.
## Support
If you find this software useful, you can support its development with a voluntary tip (no goods or services are provided in exchange):

[![Support IU6CWS on Ko-fi](https://img.shields.io/badge/Ko--fi-Support%20IU6CWS-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/iu6cws)

