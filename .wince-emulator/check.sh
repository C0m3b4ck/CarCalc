#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$ROOT/bin"
IMAGES="$ROOT/images"
SHARE="$ROOT/share/CarCalc"

required=(
    "$BIN/DeviceEmulator.exe"
    "$BIN/DeviceEmulatorProxy.dll"
    "$BIN/DeviceEmulatorUI.dll"
    "$BIN/DESqmWrapper.dll"
    "$BIN/SERDMAAsPlugin.dll"
    "$BIN/unicows.dll"
    "$IMAGES/PPC_USA.BIN"
    "$IMAGES/pocket_pc_pe_emulator.xml"
    "$IMAGES/pocket_pc_pe_emulator_down.png"
    "$IMAGES/pocket_pc_pe_emulator_mask.png"
    "$IMAGES/pocket_pc_pe_emulator_up.png"
    "$SHARE/CarCalc-mobile-arm920.exe"
    "$SHARE/ARCHITECTURE.txt"
    "$SHARE/cars.db"
    "$SHARE/cars_en.db"
    "$SHARE/cars_pl.db"
    "$SHARE/translations/english.trs"
    "$SHARE/translations/polski.trs"
)

missing=0
for file in "${required[@]}"; do
    if [[ ! -f "$file" ]]; then
        echo "MISSING: $file" >&2
        missing=1
    fi
done
if [[ "$missing" -ne 0 ]]; then
    exit 1
fi

echo '==> Device Emulator binary:'
file "$BIN/DeviceEmulator.exe"
echo '==> CarCalc ARM binary:'
file "$SHARE/CarCalc-mobile-arm920.exe"

if ! file "$SHARE/CarCalc-mobile-arm920.exe" | grep -q 'PE32 .*ARM'; then
    echo 'ERROR: CarCalc-mobile-arm920.exe is not a PE32 ARM Windows CE binary' >&2
    exit 1
fi
# `file` labels every ARM PE/COFF binary as ARMv7 because the COFF machine
# type does not encode the exact ARM ISA version. Check the PE subsystem
# version instead; the QEMU CE7 image expects a 4.20 Windows CE executable.
if ! file "$SHARE/CarCalc-mobile-arm920.exe" | grep -q 'MS Windows 4.20'; then
    echo 'ERROR: CarCalc-mobile-arm920.exe is not a Windows CE PE32 (subsystem 4.20)' >&2
    exit 1
fi
if ! grep -q 'ARM920T' "$SHARE/ARCHITECTURE.txt"; then
    echo 'ERROR: staged ARCHITECTURE.txt does not declare ARM920T' >&2
    exit 1
fi

echo '==> Workspace check passed.'
