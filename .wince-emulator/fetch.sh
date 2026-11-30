#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOWNLOADS="$ROOT/downloads"

mkdir -p "$DOWNLOADS"

fetch_verified() {
    local url="$1"
    local file="$2"
    local expected_sha1="$3"
    local actual_sha1

    if [[ -f "$file" ]]; then
        actual_sha1="$(sha1sum "$file" | awk '{print $1}')"
        if [[ "$actual_sha1" == "$expected_sha1" ]]; then
            echo "==> Already present: $(basename "$file")"
            return 0
        fi
        echo "==> Removing bad checksum file: $file" >&2
        rm -f "$file"
    fi

    echo "==> Downloading: $(basename "$file")"
    curl -fL --retry 3 "$url" -o "$file"
    actual_sha1="$(sha1sum "$file" | awk '{print $1}')"
    if [[ "$actual_sha1" != "$expected_sha1" ]]; then
        echo "ERROR: SHA1 mismatch for $file" >&2
        echo "  expected: $expected_sha1" >&2
        echo "  actual:   $actual_sha1" >&2
        return 1
    fi
}

fetch_verified \
    'https://web.archive.org/web/20070404000000id_/https://download.microsoft.com/download/2/0/0/200b5b46-4159-48e8-bb2e-36fad41e1a8a/vs_emulator.exe' \
    "$DOWNLOADS/vs_emulator.exe" \
    '3b95d69ea6c6021cdf7c87891a0c28e66f8532f9'

fetch_verified \
    'https://download.microsoft.com/download/0/1/2/012BFBBA-9FE5-4E68-86C9-D434446D97DD/0409/Windows%20Mobile%206%20Professional%20Images%20(USA).msi' \
    "$DOWNLOADS/Windows Mobile 6 Professional Images (USA).msi" \
    '1dcc6a95e949ae776143357d197d1a7a6e137539'

readme="$DOWNLOADS/Localized-Emulator-Images-Readme.htm"
if [[ ! -f "$readme" ]]; then
    echo '==> Downloading: Localized-Emulator-Images-Readme.htm'
    curl -fL --retry 3 \
        'https://download.microsoft.com/download/0/1/2/012BFBBA-9FE5-4E68-86C9-D434446D97DD/Localized%20Emulator%20Images%20Readme.htm' \
        -o "$readme"
fi

echo '==> Downloads ready.'
