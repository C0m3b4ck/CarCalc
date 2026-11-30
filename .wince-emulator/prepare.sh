#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
DOWNLOADS="$ROOT/downloads"
EXTRACTED="$ROOT/extracted"
BIN="$ROOT/bin"
IMAGES="$ROOT/images"
SHARE="$ROOT/share"
CARCALC_SHARE="$SHARE/CarCalc"
INSTALLERS="$SHARE/Installers"
STATE="$ROOT/state"

command -v 7z >/dev/null || { echo 'ERROR: 7z is required' >&2; exit 1; }

"$ROOT/fetch.sh"

mkdir -p "$EXTRACTED/device-emulator" "$EXTRACTED/wm6-professional-usa/sdk" \
    "$BIN" "$IMAGES" "$CARCALC_SHARE" "$INSTALLERS" "$STATE"

if [[ ! -f "$EXTRACTED/device-emulator/sde_vsd.cab" ]]; then
    echo '==> Extracting Device Emulator 2.0 installer'
    7z x -y -o"$EXTRACTED/device-emulator" "$DOWNLOADS/vs_emulator.exe" >/dev/null
fi
if [[ ! -f "$EXTRACTED/device-emulator/DeviceEmulator.exe" ]]; then
    7z x -y -o"$EXTRACTED/device-emulator" "$EXTRACTED/device-emulator/sde_vsd.cab" >/dev/null
fi

if [[ ! -f "$EXTRACTED/wm6-professional-usa/sdkfiles.cab" ]]; then
    echo '==> Extracting Windows Mobile 6 Professional image MSI'
    7z x -y -o"$EXTRACTED/wm6-professional-usa" \
        "$DOWNLOADS/Windows Mobile 6 Professional Images (USA).msi" >/dev/null
fi
if [[ ! -f "$EXTRACTED/wm6-professional-usa/sdk/CGen_PocketPC_0409_PPC_USA.BIN" ]]; then
    echo '==> Extracting SDK cabinet'
    7z x -y -o"$EXTRACTED/wm6-professional-usa/sdk" \
        "$EXTRACTED/wm6-professional-usa/sdkfiles.cab" >/dev/null
fi

SDK="$EXTRACTED/wm6-professional-usa/sdk"

copy_first() {
    local source_dir="$1"
    local pattern="$2"
    local dest="$3"
    local candidate

    for candidate in "$source_dir"/$pattern; do
        if [[ -f "$candidate" ]]; then
            cp -f "$candidate" "$dest"
            return 0
        fi
    done
    echo "ERROR: no file matched $source_dir/$pattern" >&2
    return 1
}

copy_sdk() {
    copy_first "$SDK" "$1" "$2"
}

copy_dev() {
    copy_first "$EXTRACTED/device-emulator" "$1" "$2"
}

echo '==> Staging Device Emulator binaries'
copy_sdk 'FL_DeviceEmulator_exe_*' "$BIN/DeviceEmulator.exe"
copy_sdk 'FL_DeviceEmulatorProxy_dll_*' "$BIN/DeviceEmulatorProxy.dll"
copy_sdk 'FL_DeviceEmulatorTabletInk_dll_*' "$BIN/DeviceEmulatorTabletInk.dll"
copy_sdk 'FL_DeviceEmulatorUI_dll_*' "$BIN/DeviceEmulatorUI.dll"
copy_sdk 'FL_dvcemumanager_exe_*' "$BIN/dvcemumanager.exe"
copy_sdk 'FL_dvcemumanagerui_dll_*' "$BIN/dvcemumanagerui.dll"
copy_sdk 'FL_DESQMWrapper_dll_*' "$BIN/DESqmWrapper.dll"
copy_sdk 'FL_SERDMAAsPlugin_dll_*' "$BIN/SERDMAAsPlugin.dll"
copy_sdk 'FL_custsat_dll_*' "$BIN/custsat.dll"
copy_dev 'FL_emulator_ico_*' "$BIN/emulator.ico"
cp -f "$EXTRACTED/device-emulator/unicows.dll" "$BIN/unicows.dll"

echo '==> Staging Windows Mobile 6 Professional image and skins'
copy_sdk 'CGen_PocketPC_0409_PPC_USA.BIN' "$IMAGES/PPC_USA.BIN"
copy_sdk 'CGen_Pocket_PC_PE.xml_1' "$IMAGES/pocket_pc_pe_emulator.xml"
copy_sdk 'CGen_pocket_pc_pe_emulator_dow_1' "$IMAGES/pocket_pc_pe_emulator_down.png"
copy_sdk 'CGen_pocket_pc_pe_emulator_mas_1' "$IMAGES/pocket_pc_pe_emulator_mask.png"
copy_sdk 'CGen_pocket_pc_pe_emulator_up._1' "$IMAGES/pocket_pc_pe_emulator_up.png"
copy_sdk 'CGen_Pocket_PC_PE_VGA.xml_1' "$IMAGES/pocket_pc_pe_vga.xml"
copy_sdk 'CGen_pocket_pc_pe_highdpi_down_1' "$IMAGES/pocket_pc_pe_highdpi_down.png"
copy_sdk 'CGen_pocket_pc_pe_highdpi_mask_1' "$IMAGES/pocket_pc_pe_highdpi_mask.png"
copy_sdk 'CGen_pocket_pc_pe_highdpi_up.p_1' "$IMAGES/pocket_pc_pe_highdpi_up.png"
copy_sdk 'CGen_Pocket_PC_Pocket_PC.xml_1' "$IMAGES/pocket_pc_emulator.xml"
copy_sdk 'CGen_Pocket_PC_Emulator_Down.p_1' "$IMAGES/pocket_pc_emulator_down.png"
copy_sdk 'CGen_Pocket_PC_Emulator_Mask.p_1' "$IMAGES/pocket_pc_emulator_mask.png"
copy_sdk 'CGen_Pocket_PC_Emulator_Up.png_1' "$IMAGES/pocket_pc_emulator_up.png"

if [[ ! -f "$REPO/release/windows-mobile-arm/CarCalc-mobile-arm920.exe" ]]; then
    echo "ERROR: missing $REPO/release/windows-mobile-arm/CarCalc-mobile-arm920.exe" >&2
    echo '       Run ./stage_release.sh first.' >&2
    exit 1
fi
echo '==> Staging CarCalc ARM920T files into share/CarCalc'
rm -rf "$CARCALC_SHARE"/*
cp -a "$REPO/release/windows-mobile-arm/." "$CARCALC_SHARE/"
if [[ -f "$REPO/release/windows-mobile-arm.cab" ]]; then
    cp -f "$REPO/release/windows-mobile-arm.cab" "$INSTALLERS/"
    echo '==> Staged installer: share/Installers/windows-mobile-arm.cab'
fi

"$ROOT/check.sh"

echo '==> Emulator workspace is ready.'
