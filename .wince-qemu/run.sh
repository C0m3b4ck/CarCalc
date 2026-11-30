#!/usr/bin/env bash
# Boot a QEMU Windows CE 7 ARM image with the Windows Mobile CarCalc release
# mounted as a Storage Card. The card contains the CAB and uses the CE autorun
# directory to launch CarCalc at boot.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"

DOWNLOADS="$ROOT/downloads"
IMAGE_DIR="$ROOT/image"
IMAGE_ZIP="$DOWNLOADS/NK.bin.entry-0x800010c0.zip"
IMAGE_RAW="$IMAGE_DIR/NK.bin.load-0x800010c0.raw"
DISK="$ROOT/disk.img"
STAGE="$ROOT/stage"

RELEASE_DIR="$REPO/release/windows-mobile-arm"
CAB="$REPO/release/windows-mobile-arm.cab"
EXE_NAME="CarCalc-mobile-arm920.exe"

IMAGE_URL='https://github.com/Milek7/wince-qemu/releases/download/2022-04-17/NK.bin.entry-0x800010c0.zip'
IMAGE_ZIP_SHA256='3c2f5a0bf904209b8f22e7d395b17fdd0a3b9e6a36f0cdfe93f3f89e03775485'
IMAGE_RAW_SHA256='0fef23852d730add79eccf421e7de81336964377089228a49be86c4f754016b9'

usage() {
    cat <<EOF
usage: $0 [--dry-run] [--image FILE] [--memsize MB] [--no-autorun]

  --dry-run       stage the card, print the QEMU command, do not launch
  --image FILE    use a local flat CE ARM image instead of the cached download
  --memsize MB    guest RAM in MB (default: 256)
  --no-autorun    stage the files but do not start CarCalc automatically

The default card layout is:

  Storage Card\\CarCalc.cab             (short name for the installable CAB)
  Storage Card\\windows-mobile-arm.cab
  Storage Card\\Installers\\windows-mobile-arm.cab
  Storage Card\\README.txt
  Storage Card\\CarCalc\\CarCalc-mobile-arm920.exe and data
  Storage Card\\Autorun.exe             (generic storage-card autorun)
  Storage Card\\3087\\Autorun.exe       (QEMU CE7 CPU 0x0c0f)
  Storage Card\\2336\\Autorun.exe       (ARM920T CPU, matches the CAB)
  Storage Card\\2577\\Autorun.exe       (StrongARM fallback)
EOF
}

dry_run=0
autorun=1
memsize=256
image_override=''
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            dry_run=1
            shift
            ;;
        --image)
            [[ $# -ge 2 ]] || { usage >&2; exit 2; }
            image_override="$2"
            shift 2
            ;;
        --image=*)
            image_override="${1#*=}"
            shift
            ;;
        --memsize)
            [[ $# -ge 2 ]] || { usage >&2; exit 2; }
            memsize="$2"
            shift 2
            ;;
        --memsize=*)
            memsize="${1#*=}"
            shift
            ;;
        --no-autorun)
            autorun=0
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

[[ "$memsize" =~ ^[0-9]+$ ]] || { echo "ERROR: invalid --memsize: $memsize" >&2; exit 2; }

for tool in qemu-system-arm qemu-img mformat mmd mcopy curl sha256sum unzip; do
    command -v "$tool" >/dev/null || { echo "ERROR: $tool is required" >&2; exit 1; }
done

if [[ -n "$image_override" ]]; then
    [[ -f "$image_override" ]] || { echo "ERROR: image not found: $image_override" >&2; exit 1; }
    image="$(cd "$(dirname "$image_override")" && pwd)/$(basename "$image_override")"
else
    image="$IMAGE_RAW"
fi

[[ -d "$RELEASE_DIR" ]] || {
    echo "ERROR: missing $RELEASE_DIR; run ./stage_release.sh first" >&2
    exit 1
}
[[ -f "$CAB" ]] || {
    echo "ERROR: missing $CAB; run ./stage_release.sh first" >&2
    exit 1
}
[[ -f "$RELEASE_DIR/$EXE_NAME" ]] || {
    echo "ERROR: missing $RELEASE_DIR/$EXE_NAME" >&2
    exit 1
}

if command -v file >/dev/null 2>&1; then
    exe_type="$(file -b "$RELEASE_DIR/$EXE_NAME")"
    case "$exe_type" in
        *PE32*ARM*) ;;
        *)
            echo "ERROR: $EXE_NAME is not a PE32 ARM Windows CE executable" >&2
            echo "  file: $exe_type" >&2
            exit 1
            ;;
    esac
fi
if ! grep -aq 'MSCE' "$CAB"; then
    echo "ERROR: $CAB is not an MSCE Windows CE installer CAB" >&2
    exit 1
fi

check_sha256() {
    local expected="$1"
    local file="$2"
    local actual
    actual="$(sha256sum "$file" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: SHA256 mismatch for $file" >&2
        echo "  expected: $expected" >&2
        echo "  actual:   $actual" >&2
        return 1
    fi
}

fetch_image() {
    mkdir -p "$DOWNLOADS" "$IMAGE_DIR"

    if [[ -f "$IMAGE_RAW" ]] && check_sha256 "$IMAGE_RAW_SHA256" "$IMAGE_RAW"; then
        echo "==> Using cached CE image: $IMAGE_RAW"
        return 0
    fi

    if [[ ! -f "$IMAGE_ZIP" ]] || ! check_sha256 "$IMAGE_ZIP_SHA256" "$IMAGE_ZIP"; then
        echo "==> Downloading Windows CE 7 ARM image"
        curl -fL --retry 3 "$IMAGE_URL" -o "$IMAGE_ZIP"
        check_sha256 "$IMAGE_ZIP_SHA256" "$IMAGE_ZIP"
    fi

    echo "==> Extracting flat CE image"
    local tmp="$IMAGE_RAW.tmp"
    unzip -p "$IMAGE_ZIP" > "$tmp"
    check_sha256 "$IMAGE_RAW_SHA256" "$tmp"
    mv -f "$tmp" "$IMAGE_RAW"
}

make_shortcut() {
    local target="$1"
    local output="$2"
    python3 - "$target" "$output" <<'PY'
import sys

target, output = sys.argv[1:]
value = '"' + target + '"'
with open(output, "w", newline="") as handle:
    handle.write(f"{len(value)}#{value}\r\n")
PY
}

stage_card() {
    echo '==> Building Storage Card image'
    rm -rf "$STAGE"
    mkdir -p "$STAGE/CarCalc/translations" "$STAGE/Installers" \
             "$STAGE/Autorun/translations" "$STAGE/3087/translations" \
             "$STAGE/2336/translations" "$STAGE/2577/translations"

    cp -a "$RELEASE_DIR/." "$STAGE/CarCalc/"
    cp -f "$CAB" "$STAGE/CarCalc.cab"
    cp -f "$CAB" "$STAGE/windows-mobile-arm.cab"
    cp -f "$CAB" "$STAGE/Installers/windows-mobile-arm.cab"
    cat > "$STAGE/README.txt" <<EOF
CarCalc Windows CE 7 ARM test card
==================================

CarCalc starts automatically from the CE autorun folder. If it does not,
open Storage Card\\CarCalc\\CarCalc-mobile-arm920.exe in File Explorer.

The installable CAB is here as CarCalc.cab and under Installers\\.
ARCHITECTURE.txt names the exact target and executable.
EOF

    if [[ "$autorun" -eq 1 ]]; then
        for folder in Autorun 3087 2336 2577; do
            cp -a "$RELEASE_DIR/." "$STAGE/$folder/"
            cp -f "$RELEASE_DIR/$EXE_NAME" "$STAGE/$folder/Autorun.exe"
        done
        cp -f "$RELEASE_DIR/$EXE_NAME" "$STAGE/Autorun.exe"
        make_shortcut '\Storage Card\CarCalc\CarCalc-mobile-arm920.exe' \
            "$STAGE/CarCalc.lnk"
    fi

    rm -f "$DISK" "$DISK.tmp"
    qemu-img create -f raw "$DISK.tmp" 256M >/dev/null
    mformat -i "$DISK.tmp" -F -v CARCALC :: >/dev/null

    mcopy -i "$DISK.tmp" -s "$STAGE/CarCalc" '::/CarCalc' >/dev/null
    mcopy -i "$DISK.tmp" -s "$STAGE/Installers" '::/Installers' >/dev/null
    mcopy -i "$DISK.tmp" "$STAGE/CarCalc.cab" '::/CarCalc.cab' >/dev/null
    mcopy -i "$DISK.tmp" "$STAGE/windows-mobile-arm.cab" '::/windows-mobile-arm.cab' >/dev/null
    mcopy -i "$DISK.tmp" "$CAB" '::/CarCalc-1.0.0-windows-mobile-arm.cab' >/dev/null
    mcopy -i "$DISK.tmp" "$STAGE/README.txt" '::/README.txt' >/dev/null
    if [[ -f "$RELEASE_DIR/ARCHITECTURE.txt" ]]; then
        mcopy -i "$DISK.tmp" "$RELEASE_DIR/ARCHITECTURE.txt" '::/ARCHITECTURE.txt' >/dev/null
    fi

    if [[ "$autorun" -eq 1 ]]; then
        for folder in Autorun 3087 2336 2577; do
            mcopy -i "$DISK.tmp" -s "$STAGE/$folder" "::/$folder" >/dev/null
        done
        mcopy -i "$DISK.tmp" "$STAGE/Autorun.exe" '::/Autorun.exe' >/dev/null
        mcopy -i "$DISK.tmp" "$STAGE/CarCalc.lnk" '::/CarCalc.lnk' >/dev/null
    fi

    mv -f "$DISK.tmp" "$DISK"
    echo "==> Storage Card ready: $DISK"
    mdir -i "$DISK" :: | sed -n '1,25p'
}

qemu_cmd=(
    qemu-system-arm
    -global virtio-mmio.force-legacy=false
    -machine type=vexpress-a15
    -m "$memsize"
    -device "loader,addr=0x80000000,file=$image"
    -device loader,addr=0x800010c0,cpu-num=0
    -device virtio-tablet-device
    -blockdev "driver=file,filename=$DISK,node-name=d0"
    -device virtio-blk-device,drive=d0
    -serial stdio
)

if [[ -z "$image_override" ]]; then
    fetch_image
fi
stage_card

if [[ "$dry_run" -eq 1 ]]; then
    printf '==> Command:'
    printf ' %q' "${qemu_cmd[@]}"
    printf '\n'
    echo '==> Dry run only; QEMU was not launched.'
    exit 0
fi

echo '==> Booting Windows CE 7 ARM (QEMU).'
echo '    Storage Card contains the CAB and the CarCalc ARM executable.'
if [[ "$autorun" -eq 1 ]]; then
    echo '    CarCalc is launched automatically from the CE autorun directory.'
fi
exec "${qemu_cmd[@]}"
