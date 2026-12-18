#!/bin/bash
set -euo pipefail

if [[ $# != 2 || ! -x "$1/Contents/MacOS/PocketPDF" || "$2" != *.dmg ]]; then
    echo "Usage: $0 /path/to/PocketPDF.app output.dmg" >&2
    exit 1
fi
if [[ -e "$2" || -L "$2" ]]; then
    echo "Output already exists: $2" >&2
    exit 1
fi

assets="$(cd "$(dirname "$0")" && pwd)"
dmgbuild -s "$assets/settings.py" -D "app=${1%/}" -D "assets=$assets" PocketPDF "$2"
hdiutil verify "$2"
