#!/usr/bin/env bash
# Quick incremental Linux build using the bundled FLTK 1.4.5 tree from
# build_full.sh (never the system FLTK 1.3.x, which breaks the generated UI).
set -euo pipefail
# Resolve symlinks before cd: a launcher in /bin would otherwise make all
# relative source/dependency paths below point at /bin instead of the repo.
CARCALC_SCRIPT_SOURCE="${BASH_SOURCE[0]}"
while [[ -L "$CARCALC_SCRIPT_SOURCE" ]]; do
    CARCALC_SCRIPT_DIR="$(cd -P "$(dirname "$CARCALC_SCRIPT_SOURCE")" && pwd)"
    CARCALC_SCRIPT_SOURCE="$(readlink "$CARCALC_SCRIPT_SOURCE")"
    [[ "$CARCALC_SCRIPT_SOURCE" = /* ]] || CARCALC_SCRIPT_SOURCE="$CARCALC_SCRIPT_DIR/$CARCALC_SCRIPT_SOURCE"
done
cd "$(cd -P "$(dirname "$CARCALC_SCRIPT_SOURCE")" && pwd)"
source ./build_env.sh

build_env_ensure_deps

CXX="${CXX:-g++}"
"$CXX" -O2 -std=c++17 -o prog \
    "${SQLITE_CFLAGS[@]}" "${FLTK_CXXFLAGS[@]}" "${CURL_CFLAGS[@]}" \
    main.cpp business_layer.cpp io_layer.cpp sql_layer.cpp language.cpp \
    government_prices.cpp car_calc_ui.cxx \
    "${SQLITE_LIBS[@]}" "${FLTK_LDFLAGS[@]}" "${CURL_LIBS[@]}"
