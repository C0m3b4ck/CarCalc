# QEMU Windows CE 7 ARM emulator for CarCalc

This is the working mobile emulator path. It uses QEMU with a Windows CE 7 ARM
image instead of the older Microsoft Device Emulator. The CarCalc ARM executable,
its databases, translations and the installable CAB are placed on a virtual
Storage Card. The card also uses the Windows CE storage-card autorun directory,
so CarCalc starts when the guest finishes booting.

The large image, downloaded archive and generated disk image stay gitignored.
Only these scripts and this README are tracked.

## Requirements

- `qemu-system-arm`
- `qemu-img`
- `mformat`, `mmd`, `mcopy`, `mdir` (mtools)
- `curl`, `unzip`, `sha256sum`
- `release/windows-mobile-arm/` and `release/windows-mobile-arm.cab`, produced
  by `./stage_release.sh`

## Run

From the repository root:

```bash
./.wince-qemu/run.sh --dry-run   # stage the card and print the QEMU command
./.wince-qemu/run.sh             # boot the emulator and start CarCalc
```

`--image FILE` uses a local flat CE ARM image (`NK*.raw`) instead of the cached
public image. `--memsize MB` changes guest RAM. `--no-autorun` stages the files
without launching CarCalc automatically.

## What is on the Storage Card

```text
CarCalc.cab                            short name for the installable CAB
windows-mobile-arm.cab
CarCalc-1.0.0-windows-mobile-arm.cab
README.txt
ARCHITECTURE.txt
CarCalc.lnk
CarCalc\CarCalc-mobile-arm920.exe
CarCalc\cars*.db
CarCalc\translations\*.trs
Installers\windows-mobile-arm.cab
Autorun.exe                            generic storage-card autorun
Autorun\Autorun.exe
3087\Autorun.exe                 QEMU CE7 CPU 0x0c0f
2336\Autorun.exe                 ARM920T CPU declared by the CAB
2577\Autorun.exe                 StrongARM fallback
```

The CAB remains available in **Storage Card\Installers** if you want to run the
Windows CE installer from File Explorer. The autorun launch uses the same
`CarCalc-mobile-arm920.exe` payload directly, so no stylus taps or guest-side
setup are needed to start the app.

## Image source

The default image is the published `2022-04-17` flat Windows CE 7 ARM image from
the `Milek7/wince-qemu` release. The archive and extracted raw image are
downloaded by `run.sh` at runtime, verified by SHA256 and written only under this
ignored directory. Nothing is committed or uploaded by the script.

If you have a legally licensed CE ARM image you built yourself, pass it with
`--image /path/to/NK.raw`; the script then skips the download entirely.
