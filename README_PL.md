[🇬🇧 English version](README.md) · [Przewodnik tłumaczeń](translations/README.md) · [SourceForge](https://sourceforge.net/projects/carcalc-c0m3b4ck/)

[![Łączna liczba pobrań](https://img.shields.io/github/downloads/C0m3b4ck/CarCalc/total?style=flat-square)](https://github.com/C0m3b4ck/CarCalc/releases)
[![Najnowsze wydanie](https://img.shields.io/github/v/release/C0m3b4ck/CarCalc?style=flat-square)](https://github.com/C0m3b4ck/CarCalc/releases/latest)
[![Licencja: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)

[![SourceForge](https://img.shields.io/badge/SourceForge-CarCalc-F47C20?style=for-the-badge&logo=sourceforge&logoColor=white)](https://sourceforge.net/projects/carcalc-c0m3b4ck/)

**🇪🇺 Stworzone w Europie 🇪🇺**

# CarCalc

Lekki program do obliczania różnych wartości związanych z samochodem, takich jak emisja CO₂, zużycie paliwa i koszty. Zawiera wszystkie silniki i skrzynie biegów zarejestrowane w UE (francuski zbiór ADEME).

# Obsługiwane systemy

![Windows x64](https://img.shields.io/badge/Windows-x64-0078D6?style=flat-square)
![Windows x86](https://img.shields.io/badge/Windows-x86-0078D6?style=flat-square)
![Windows ARM64](https://img.shields.io/badge/Windows-ARM64-0078D6?style=flat-square)
![Windows Mobile](https://img.shields.io/badge/Windows%20Mobile-ARM920T-0078D6?style=flat-square)
![Linux](https://img.shields.io/badge/Linux-x86%20%7C%20x64%20%7C%20ARM64-333333?style=flat-square)
![macOS](https://img.shields.io/badge/macOS-10.15%2B-333333?style=flat-square)

<div align="center">

<img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/2000professional.svg" alt="Windows 2000 Professional" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/xp.svg" alt="Windows XP" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/vista.svg" alt="Windows Vista" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/7.svg" alt="Windows 7" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/8.svg" alt="Windows 8" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/10.svg" alt="Windows 10" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/11.svg" alt="Windows 11" width="96" /><img src="https://raw.githubusercontent.com/C0m3b4ck/Bookworm-VisualBasic/main/badges/mobile.svg" alt="Windows Mobile" width="96" />

</div>

<sub>Plakietki zgodności pochodzą z <a href="https://github.com/C0m3b4ck/Bookworm-VisualBasic">Bookworm-VisualBasic</a>; są wyłącznie wskaźnikiem wizualnym. CarCalc nie jest wspierany ani certyfikowany przez Microsoft.</sub>

Pakiety dla Windows są samodzielne: FLTK i SQLite są dołączone statycznie, więc nie trzeba instalować żadnych DLL ani środowiska uruchomieniowego. Plik `cars.db` (lub jego zlokalizowaną kopię) należy pozostawić obok pliku wykonywalnego.

| System | Pakiet |
|---|---|
| Windows 2000 – 11 (x64) | `CarCalc-x64.exe` |
| Windows 2000 – 11 (x64 legacy) | `CarCalc-x64-legacy.exe` |
| Windows 2000 – 11 (32-bit x86) | `CarCalc-x86.exe` |
| Windows ARM64 (eksperymentalny) | `CarCalc-arm64.exe` |
| Windows Mobile / CE (eksperymentalny) | `CarCalc-mobile-arm920.exe` |
| Linux x86 / x64 / ARM64 | `CarCalc` |
| macOS 10.15+ (x64) (eksperymentalny i niesprawdzony) | `CarCalc` |

# Założenia

- Szybki, natywny i offline. FLTK zapewnia minimalne zużycie zasobów. Do działania programu nie jest potrzebny zewnętrzny serwer, API ani strona internetowa.
- Przenośny. Nie wymaga instalatora ani ręcznego zarządzania zależnościami; obsługuje trzy główne systemy (Linux, Windows, macOS).
- Dba o prywatność. Brak zewnętrznych zapytań API, śledzenia i telemetrii.
- Interfejs reagujący na zmianę rozmiaru okna, skalujący się od małych okien po duże ekrany.

# Funkcje

- Przeglądanie i filtrowanie pojazdów według klasy, typu paliwa, modelu, silnika i skrzyni biegów
- Zużycie miejskie, pozamiejskie i mieszane w **L/km** (przeliczone z L/100 km ADEME), emisja CO₂ i cena pojazdu
- Obliczanie paliwa i kosztów dla dystansu trasy
- Zlokalizowane bazy danych (`cars.db`, `cars_en.db`, `cars_pl.db`) i tłumaczenia `.trs` wrzucane do folderu
- Opcjonalne dane o cenach paliw od rządu pobierane z Internetu

# Tłumaczenia

| Język | Plik | Baza danych |
|---|---|---|
| English | [`english.trs`](translations/english.trs) | `cars_en.db` |
| Polski | [`polski.trs`](translations/polski.trs) | `cars_pl.db` |

CarCalc automatycznie wczytuje każdy plik `.trs` z folderu [`translations/`](translations/). Aby dodać własny język, skopiuj jeden z powyższych plików, ustaw `name=` i `database=` w sekcji `[language]`, a następnie przetłumacz etykiety w sekcji `[labels]`. Pełny format opisano w [`translations/README.md`](translations/README.md).

# Pobieranie

**[Pobierz najnowsze wydanie →](https://github.com/C0m3b4ck/CarCalc/releases/latest)**

Rozpakuj archiwum i pozostaw `cars.db` (lub `cars_en.db` / `cars_pl.db`) obok pliku wykonywalnego.

# Kompilacja

FLTK 1.4.5 i SQLite 3.54.1 są dołączone w
[`external_libraries/`](external_libraries/), więc nie są wymagane systemowe pakiety FLTK ani SQLite. Wystarczy kompilator C++17, CMake, nagłówki X11 i libcurl; kompilacja dla Windows wymaga dodatkowo MinGW-w64.

```bash
./build_full.sh            # pełna lokalna kompilacja dla Linux -> ./prog
./compile_app.sh           # szybka kompilacja przyrostowa -> ./prog
./compile_asan.sh --build  # kompilacja z sanitizerem -> ./prog_asan

./compile_windows.sh         # Windows x64 -> CarCalc.exe
./compile_windows_legacy.sh  # 32-bit Windows 2000+ -> CarCalc-legacy.exe
```

Aby skompilować i spakować wszystkie cele, uruchom:

```bash
./stage_release.sh
```

Skrypt zapisuje każdy cel w `release/<target>/` i tworzy archiwa `.tar.gz`,
`.zip`, `.7z` oraz `.cab`. Ścieżki do narzędzi cross-kompilacji można nadpisać
zmiennymi środowiskowymi opisanymi na początku `stage_release.sh`.

| Zależność | Wersja | Dołączone źródła | Licencja |
|---|---|---|---|
| FLTK | 1.4.5 | [`external_libraries/fltk-1.4.5/`](external_libraries/fltk-1.4.5/) | LGPL v2 + wyjątki FLTK |
| SQLite | 3.54.1 | [`external_libraries/sqlite-3.54.1/`](external_libraries/sqlite-3.54.1/) | Domena publiczna |
| GNU Wget | 1.25.0 | [`external_libraries/wget-1.25.0/`](external_libraries/wget-1.25.0/) | GPL v3 lub późniejsza (tylko źródła) |

# Baza danych

CarCalc korzysta z francuskiego zbioru [ADEME Car Labelling](https://www.data.gouv.fr/datasets/ademe-car-labelling/)
(Licence Ouverte / Open Licence 2.0): oficjalne zużycie paliwa, emisja CO₂
i dane techniczne pojazdów, aktualizowane co kwartał. Informacje o atrybucji
znajdują się w [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).

# Zrzuty ekranu

### Linux

[![CarCalc na Linuksie](screenshots/carcalc-linux.png)](screenshots/carcalc-linux.png)

# Autor

Rozpoczęto 13 października 2026 przez C0m3b4ck.

# Błędy

Brak znanych błędów w wydaniu 1.0.2. Problemy można zgłaszać na GitHubie.

# Licencje

- CarCalc: [Apache License 2.0](LICENSE)
- Komponenty zewnętrzne: [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md), pełne teksty w [`licenses/`](licenses/)

# Podziękowania

CarCalc częściowo opiera się na pracy projektu FLTK (https://www.fltk.org).
Podziękowania dla zespołów FLTK, SQLite, wget i MinGW-w64 oraz dla ADEME za otwarte dane Car Labelling.
