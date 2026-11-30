# Legacy Windows CE / Windows Mobile emulator workspace

The supported launcher is `.wince-qemu/run.sh`; see `.wince-qemu/README.md`.
These scripts are kept only as a reference for the older Microsoft Device
Emulator path.

This directory contains the small, tracked setup/launcher scripts for a local,
legally obtainable Microsoft Device Emulator 2.0 installation and the official
English Windows Mobile 6 Professional emulator image. The large downloads,
extracted ROM images, Wine prefix and staged binaries stay gitignored.

Nothing here launches a GUI automatically.

## Contents

- `downloads/` — original Microsoft packages (gitignored)
  - `vs_emulator.exe` — Microsoft Device Emulator 2.0 standalone release
    (archived from Microsoft Download Center by the Internet Archive)
  - `Windows Mobile 6 Professional Images (USA).msi` — official Windows
    Mobile 6 Professional USA image package
  - `Localized-Emulator-Images-Readme.htm` — Microsoft readme
- `extracted/` — 7-Zip extraction trees (gitignored)
- `bin/` — staged `DeviceEmulator.exe` and support DLLs (gitignored)
- `images/` — staged `PPC_USA.BIN` and the QVGA/VGA Pocket PC skins (gitignored)
- `share/CarCalc/` — the ARM920T CarCalc release files, databases,
  translations and license notices (gitignored)
- `share/Installers/` — CAB installers exposed to the guest (gitignored)
- `state/` — emulator save-state location (gitignored)
- `wine-prefix/` — created only if `run-wine.sh` is executed (gitignored)

## checksums

Verified with `sha1sum`:

- `vs_emulator.exe` — `3b95d69ea6c6021cdf7c87891a0c28e66f8532f9`
- `Windows Mobile 6 Professional Images (USA).msi` —
  `1dcc6a95e949ae776143357d197d1a7a6e137539`

## One-time setup

From the repository root, after `./stage_release.sh` has produced the
`windows-mobile-arm` release:

```bash
./.wince-emulator/prepare.sh
./.wince-emulator/check.sh
```

`prepare.sh` downloads and verifies the Microsoft packages, stages the
Device Emulator and WM6 image, copies the release files into
`share/CarCalc/`, and copies `release/windows-mobile-arm.cab` into
`share/Installers/`. `check.sh` confirms the executable is a PE32 ARM binary
with the Windows CE 4.20 subsystem and that `ARCHITECTURE.txt` declares
ARM920T.

## Launching

Dry run first (prints the command without opening a window):

```bash
./.wince-emulator/run-wine.sh --dry-run
```

Launch with the fixed QVGA skin, which keeps stylus taps aligned:

```bash
./.wince-emulator/run-wine.sh
```

Use `--resizable` only if you want the plain `/video` LCD window:

```bash
./.wince-emulator/run-wine.sh --resizable
```

`release/windows-mobile-arm.cab` is staged automatically when no
`--installer` is given. An additional or replacement CAB can be staged with:

```bash
./.wince-emulator/run-wine.sh --installer /path/to/installer.cab
```

On a native Windows host, `.wince-emulator\run-windows.bat` also stages
`release\windows-mobile-arm.cab` by default. It accepts installer paths and
the optional `/resizable` switch:

```bat
.wince-emulator\run-windows.bat C:\path\to\installer.cab
.wince-emulator\run-windows.bat /resizable C:\path\to\installer.cab
```

Wine debug chatter is suppressed by default; set `WINEDEBUG=+all` for
diagnostics.

## Installing CarCalc in the guest

1. In the emulator, open **Start → Programs → File Explorer**.
2. Open **Storage Card → Installers**.
3. Tap `windows-mobile-arm.cab`.
4. Confirm the install prompt. The CAB installs into `\Program Files\CarCalc`
   and creates **Start → Programs → CarCalc**.
5. Launch **CarCalc**.

The CAB declares Windows CE processor type `2336` (ARM920T), matching the
Microsoft Device Emulator CPU, and the payload is built for ARMv4T/ARM920T.

If you prefer to skip the installer, open **Storage Card → CarCalc** and run
`CarCalc-mobile-arm920.exe` directly. The databases and `translations/` folder
are already beside it.

`DeviceEmulator.exe` has no command-line switch that directly runs a guest
executable, so loading the app or installer is done through the shared folder.
`prepare.sh` preserves `share/Installers/` when refreshing `share/CarCalc/`.

## Rebuilding for the emulator

```bash
./stage_release.sh
./.wince-emulator/prepare.sh
./.wince-emulator/check.sh
./.wince-emulator/run-wine.sh --installer release/windows-mobile-arm.cab
```

`stage_release.sh` rebuilds `CarCalc-mobile-arm920.exe` with
`-march=armv4t -mcpu=arm920t -mno-thumb` and regenerates the installer CAB.
The other Windows targets receive architecture-labelled executables and plain
CAB archives.

## Licensing

These are Microsoft downloads. Do not redistribute the downloaded packages or
extracted ROM images. Review the included Microsoft license terms before use.
