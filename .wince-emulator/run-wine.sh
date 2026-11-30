#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="$ROOT/wine-prefix"
BIN="$ROOT/bin"
IMAGES="$ROOT/images"
STATE="$ROOT/state"
SHARE="$ROOT/share"
INSTALLERS="$SHARE/Installers"
EMU_DIR='C:\CarCalcEmulator\DeviceEmulator'
EMU_EXE="$EMU_DIR\\DeviceEmulator.exe"

usage() {
    cat <<EOF
usage: $0 [--dry-run] [--resizable] [--installer FILE]...

  --dry-run          print the Device Emulator command without launching Wine
  --resizable        use resizable /video mode instead of the fixed QVGA skin
  --installer FILE   copy a Windows CE/Mobile installer (for example a .cab)
                     into $INSTALLERS before launching. With no --installer,
                     release/windows-mobile-arm.cab is staged automatically
                     when present.
EOF
}

dry_run=0
resizable=0
installers=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            dry_run=1
            shift
            ;;
        --resizable)
            resizable=1
            shift
            ;;
        --installer)
            [[ $# -ge 2 ]] || { usage >&2; exit 2; }
            installers+=("$2")
            shift 2
            ;;
        --installer=*)
            installers+=("${1#*=}")
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
done

REPO="$(cd "$ROOT/.." && pwd)"
default_cab="$REPO/release/windows-mobile-arm.cab"
if [[ "${#installers[@]}" -eq 0 && -f "$default_cab" ]]; then
    installers+=("$default_cab")
fi

if [[ ! -f "$BIN/DeviceEmulator.exe" || ! -f "$IMAGES/PPC_USA.BIN" ]]; then
    echo 'ERROR: emulator workspace is not prepared. Run ./prepare.sh first.' >&2
    exit 1
fi

for installer in "${installers[@]}"; do
    if [[ ! -f "$installer" ]]; then
        echo "ERROR: installer not found: $installer" >&2
        exit 1
    fi
done

mkdir -p "$STATE"

unix_to_wine_path() {
    local path="$1"
    printf 'Z:%s' "${path//\//\\}"
}

image="$(unix_to_wine_path "$IMAGES/PPC_USA.BIN")"
save_state="$(unix_to_wine_path "$STATE/PPC_USA.dess")"
shared="$(unix_to_wine_path "$SHARE")"
skin="$(unix_to_wine_path "$IMAGES/pocket_pc_pe_emulator.xml")"

# The fixed QVGA skin keeps stylus coordinates aligned, which matters when
# tapping the CAB installer. --resizable opts into the plain /video window.
# /sharedfolder mounts CarCalc/ and Installers/ as a Storage Card in the guest.
video_args=(/skin "$skin")
if [[ "$resizable" -eq 1 ]]; then
    video_args=(/video 240x320x16)
fi
emu_cmd=(
    "$EMU_EXE"
    "$image"
    /memsize 128
    "${video_args[@]}"
    /vmname 'Windows Mobile 6 Professional'
    /sharedfolder "$shared"
    /nosecurityprompt
    /vmid '{6f4f8f7a-1ba2-4c1d-9a37-3c0f2e6aa101}'
    /s "$save_state"
)

if [[ "$dry_run" -eq 1 ]]; then
    echo '==> Wine prefix:' "$PREFIX"
    for installer in "${installers[@]}"; do
        printf '==> Would copy installer: %q -> %q\n' "$installer" "$INSTALLERS/$(basename "$installer")"
    done
    printf '==> Command:'
    printf ' %q' "${emu_cmd[@]}"
    printf '\n'
    echo '==> Dry run only; no emulator was launched.'
    exit 0
fi

mkdir -p "$INSTALLERS"
for installer in "${installers[@]}"; do
    cp -f "$installer" "$INSTALLERS/"
    echo '==> Staged installer:' "$INSTALLERS/$(basename "$installer")"
done

export WINEPREFIX="$PREFIX"
export WINEARCH=win32
export WINEDEBUG="${WINEDEBUG:--all}"

if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    echo 'WARNING: no DISPLAY/WAYLAND_DISPLAY found; emulator GUI may not appear.' >&2
fi

command -v wine >/dev/null || { echo 'ERROR: wine is required' >&2; exit 1; }
command -v wineboot >/dev/null || { echo 'ERROR: wineboot is required' >&2; exit 1; }

if [[ ! -d "$PREFIX" ]]; then
    echo '==> Initializing 32-bit Wine prefix'
    wineboot --init
fi

target="$PREFIX/drive_c/CarCalcEmulator/DeviceEmulator"
mkdir -p "$target"
cp -f "$BIN"/* "$target/"

# Only these DLLs implement DllRegisterServer. DeviceEmulatorUI.dll and
# DESqmWrapper.dll are plain support DLLs; regsvr32 warnings for them are noise.
for dll in DeviceEmulatorProxy.dll SERDMAAsPlugin.dll; do
    if wine regsvr32 /s "$EMU_DIR\\$dll"; then
        echo "==> Registered $dll"
    else
        echo "WARNING: could not register $dll; continuing" >&2
    fi
done

echo '==> Launching Windows Mobile 6 Professional emulator (GUI).'
echo "    Shared folder: $SHARE (Storage Card in the guest)"
echo '    Run the installer from Storage Card\\Installers, then CarCalc from Storage Card\\CarCalc.'
exec wine "${emu_cmd[@]}"
