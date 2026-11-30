#!/usr/bin/env bash
# Verify the Windows CE/Mobile release artifacts before staging an emulator.
# Override RELEASE_DIR / CAB to check a release produced in a custom folder.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
RELEASE_DIR="${RELEASE_DIR:-$REPO/release/windows-mobile-arm}"
CAB="${CAB:-$REPO/release/windows-mobile-arm.cab}"
EXE_NAME="CarCalc-mobile-arm920.exe"
EXE="$RELEASE_DIR/$EXE_NAME"

die() {
    echo "ERROR: $*" >&2
    exit 1
}

[[ -d "$RELEASE_DIR" ]] || die "missing $RELEASE_DIR; run ./stage_release.sh first"
[[ -f "$CAB" ]] || die "missing $CAB; run ./stage_release.sh first"
[[ -f "$EXE" ]] || die "missing $EXE"
[[ -f "$RELEASE_DIR/ARCHITECTURE.txt" ]] || die "missing $RELEASE_DIR/ARCHITECTURE.txt"
[[ -f "$RELEASE_DIR/cars.db" ]] || die "missing $RELEASE_DIR/cars.db"
[[ -d "$RELEASE_DIR/translations" ]] || die "missing $RELEASE_DIR/translations"

if command -v file >/dev/null 2>&1; then
    exe_type="$(file -b "$EXE")"
    case "$exe_type" in
        *PE32*ARM*) ;;
        *) die "$EXE_NAME is not a PE32 ARM Windows CE executable ($exe_type)" ;;
    esac
    case "$exe_type" in
        *MS\ Windows\ 4.20*) ;;
        *) die "$EXE_NAME is not a Windows CE 4.20 executable ($exe_type)" ;;
    esac
    echo "==> Verified executable: $exe_type"
fi

grep -q 'ARM920T' "$RELEASE_DIR/ARCHITECTURE.txt" || \
    die "ARCHITECTURE.txt does not declare ARM920T"
echo '==> Verified ARCHITECTURE.txt declares ARM920T'

python3 - "$CAB" "$EXE_NAME" <<'PY'
import sys

cab_path, exe_name = sys.argv[1:]
blob = open(cab_path, "rb").read()
if blob[:4] != b"MSCF":
    raise SystemExit(f"ERROR: {cab_path} is not a Microsoft CAB archive")
offset = blob.find(b"MSCE")
if offset < 0:
    raise SystemExit(f"ERROR: {cab_path} has no MSCE Windows CE control file")
processor = int.from_bytes(blob[offset + 20:offset + 24], "little")
if processor != 2336:
    raise SystemExit(
        f"ERROR: {cab_path} declares processor {processor}, expected 2336 (ARM920T)"
    )
if exe_name.encode("ascii") not in blob:
    raise SystemExit(f"ERROR: {cab_path} does not contain {exe_name}")
print(f"==> Verified installer CAB: MSCE processor {processor}, payload {exe_name}")
PY

echo '==> Windows CE release artifacts are valid.'
