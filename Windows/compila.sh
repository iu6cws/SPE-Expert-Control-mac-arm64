#!/bin/bash
# Crea l'exe per Windows da Mac, Linux o Windows (Git Bash). Serve Go: https://go.dev/dl/
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pagina build
cp ../Resources/index.html pagina/index.html
go run github.com/tc-hib/go-winres@v0.3.3 make --arch amd64 --in winres/winres.json
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-s -w -H windowsgui" -o "build/SPE Expert Control.exe" .
echo "Fatto: Windows/build/SPE Expert Control.exe"
