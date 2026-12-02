[🇵🇱 Polska wersja dokumentu](README_PL.md) · [Translation guide](translations/README.md) · [SourceForge](https://sourceforge.net/projects/carcalc-c0m3b4ck/)

[![Total downloads](https://img.shields.io/github/downloads/C0m3b4ck/CarCalc/total?style=flat-square)](https://github.com/C0m3b4ck/CarCalc/releases)
[![Latest release](https://img.shields.io/github/v/release/C0m3b4ck/CarCalc?style=flat-square)](https://github.com/C0m3b4ck/CarCalc/releases/latest)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)

[![SourceForge](https://img.shields.io/badge/SourceForge-CarCalc-F47C20?style=for-the-badge&logo=sourceforge&logoColor=white)](https://sourceforge.net/projects/carcalc-c0m3b4ck/)

**🇪🇺 Made in Europe 🇪🇺**

# CarCalc

A light program for calculating various car-related values such as Co2 emissions or fuel usage and cost. Has all car engines and gearboxes registered in the EU (French ADEME dataset).

# Supported OSes

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square)
![Windows x86](https://img.shields.io/badge/Windows-x86-0078D6?style=flat-square)
![Windows ARM64](https://img.shields.io/badge/Windows-ARM64-0078D6?style=flat-square)
![Windows Mobile](https://img.shields.io/badge/Windows%20Mobile-ARM920T-0078D6?style=flat-square)
![Linux](https://img.shields.io/badge/Linux-x86%20%7C%20x64%20%7C%20ARM64-333333?style=flat-square)
![macOS](https://img.shields.io/badge/macOS-10.15%2B-333333?style=flat-square)

<div align="center">

<img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/2000professional.svg" alt="Windows 2000 Professional" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/xp.svg" alt="Windows XP" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/vista.svg" alt="Windows Vista" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/7.svg" alt="Windows 7" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/8.svg" alt="Windows 8" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/10.svg" alt="Windows 10" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/11.svg" alt="Windows 11" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/mobile.svg" alt="Windows Mobile" width="96" />

</div>

<sub>Compatibility badges from <a href="https://github.com/C0m3b4ck/Bookworm-VisualBasic">Bookworm-VisualBasic</a>; visual indicator only. CarCalc is not endorsed or certified by Microsoft.</sub>

Windows packages are self-contained: FLTK and SQLite are statically linked, so
no DLLs or runtime install are needed. Keep `cars.db` (or a localized copy)
next to the executable.

| OS | Package |
|---|---|
| Windows 2000 – 11 (x64) | `CarCalc-x64.exe` |
| Windows 2000 – 11 (x64 legacy) | `CarCalc-x64-legacy.exe` |
| Windows 2000 – 11 (32-bit x86) | `CarCalc-x86.exe` |
| Windows ARM64 (experimental) | `CarCalc-arm64.exe` |
| Windows Mobile / CE (experimental) | `CarCalc-mobile-arm920.exe` |
| Linux x86 / x64 / ARM64 | `CarCalc` |
| macOS 10.15+ (x64) (experimental and untested) | `CarCalc` |

# Principles

- Fast, native and offline. FLTK used for minimal resource usage. No external server, API or website needed for program functionality.
- Portable. Does not require an installer or the user to manage any dependencies, supports 3 major systems (Linux, Windows, MacOS)
- Privacy-conscious. No external API lookups, no tracking, no telemetry.
- Resize-aware UI that scales from small windows up to large displays

# Features

- Browse and filter vehicles by class, fuel type, model, engine and gearbox
- Urban, extra-urban and mixed consumption in **L/km** (converted from ADEME's
  L/100 km), CO₂ emissions and vehicle price
- Trip-distance fuel and cost calculations
- Localized datasets (`cars.db`, `cars_en.db`, `cars_pl.db`) and drop-in
  `.trs` translations
- Optional government fuel-price data downloaded from the Internet

# Translations

| Language | File | Database |
|---|---|---|
| English | [`english.trs`](translations/english.trs) | `cars_en.db` |
| Polski | [`polski.trs`](translations/polski.trs) | `cars_pl.db` |

CarCalc loads every `.trs` file from [`translations/`](translations/) automatically. To add your own language, copy one of the files above, set `name=` and `database=` in `[language]`, then translate the labels under `[labels]`. The full format is documented in [`translations/README.md`](translations/README.md).

# Download

**[Download the latest release →](https://github.com/C0m3b4ck/CarCalc/releases/latest)**

Extract the archive and keep `cars.db` (or `cars_en.db` / `cars_pl.db`) next to
the executable.

# Building

FLTK 1.4.5 and SQLite 3.54.1 are bundled in
[`external_libraries/`](external_libraries/), so no system FLTK or SQLite
packages are required. A C++17 compiler, CMake, X11 headers and libcurl headers
are enough; Windows builds also need MinGW-w64.

```bash
./build_full.sh            # fully local Linux build -> ./prog
./compile_app.sh           # quick incremental rebuild -> ./prog
./compile_asan.sh --build  # sanitizer build -> ./prog_asan

./compile_windows.sh         # Windows x64 -> CarCalc.exe
./compile_windows_legacy.sh  # 32-bit Windows 2000+ -> CarCalc-legacy.exe
```

To build and package every target, run:

```bash
./stage_release.sh
```

It writes each target to `release/<target>/` and creates `.tar.gz`, `.zip`,
`.7z` and `.cab` archives. Cross-toolchain paths can be overridden with the
environment variables documented at the top of `stage_release.sh`.

| Dependency | Version | Bundled source | License |
|---|---|---|---|
| FLTK | 1.4.5 | [`external_libraries/fltk-1.4.5/`](external_libraries/fltk-1.4.5/) | LGPL v2 + FLTK exceptions |
| SQLite | 3.54.1 | [`external_libraries/sqlite-3.54.1/`](external_libraries/sqlite-3.54.1/) | Public domain |
| GNU Wget | 1.25.0 | [`external_libraries/wget-1.25.0/`](external_libraries/wget-1.25.0/) | GPL v3 or later (source only) |

# Database

CarCalc uses the French [ADEME Car Labelling](https://www.data.gouv.fr/datasets/ademe-car-labelling/)
dataset (Licence Ouverte / Open Licence 2.0): official fuel consumption, CO₂
emissions and vehicle specifications, updated quarterly. See
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) for attribution.

# Screenshots

### Linux

[![CarCalc on Linux](screenshots/carcalc-linux.png)](screenshots/carcalc-linux.png)

# Author

Started on October 13th 2026 by C0m3b4ck.

# Bugs

No known open bugs as of Release 1.0.2. Please report issues on GitHub.

# Licenses

- CarCalc: [Apache License 2.0](LICENSE)
- Third-party components: [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md), with full texts in [`licenses/`](licenses/)

# Credits

CarCalc is based in part on the work of the FLTK project (https://www.fltk.org).
Thanks to the FLTK, SQLite, wget and MinGW-w64 teams and to ADEME for the open Car
Labelling data.
