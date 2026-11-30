#!/usr/bin/env bash
# Build/stage every CarCalc target into one release folder.
#
# Usage:
#   ./stage_release.sh
#   RELEASE_DIR=/tmp/opencode/carcalc-release ./stage_release.sh
#   STAGE_CLEAN=1 ./stage_release.sh
#
# Every target is compiled from source. The script never uses git/GitHub,
# never commits or tags, and never uploads or publishes anything. Executable
# names include their architecture; every Windows target also gets a matching
# .cab package beside the staged directory.
#
# Targets staged (one subdirectory each):
#   linux-x86           32-bit x86 Linux ELF
#   linux-x64           64-bit x86 Linux ELF
#   windows-x64         modern x86_64 Windows PE32+ -> CarCalc-x64.exe
#   windows-x86-legacy  Windows 2000+ PE32 -> CarCalc-x86.exe
#   windows-x64-legacy  legacy x86_64 PE32+ -> CarCalc-x64-legacy.exe
#   macos-x64-legacy    legacy x86_64 macOS (deployment target 10.15 by default)
#   linux-arm           Linux ARM; defaults to AArch64 (see LINUX_ARM_* below)
#   windows-arm64       Windows ARM64 PE32+ -> CarCalc-arm64.exe
#   windows-mobile-arm  Windows CE PE32 ARM920T -> CarCalc-mobile-arm920.exe
#
# Windows CABs: desktop targets get a plain archive CAB; windows-mobile-arm
# gets a Windows CE installer CAB declaring processor type 2336 (ARM920T).
#
# A target whose cross toolchain is not installed is skipped with a clear
# message; the remaining targets are still built. Supply a matching toolchain
# through the overrides below to build the skipped targets.
#
# Available overrides:
#   RELEASE_DIR, STAGE_BUILD_ROOT, STAGE_CLEAN
#   LINUX_X86_CC/CXX/AR, LINUX_ARM_TRIPLE/CC/CXX/AR/PROCESSOR
#   CARCALC_LINUX_X11_ROOT (cross X11/curl headers and libraries)
#   MACOS_X64_CC/CXX/AR, MACOS_DEPLOYMENT_TARGET, MACOS_SYSTEM_VERSION
#   MACOS_SDKROOT, MACOS_STDLIB
#   WINDOWS_X64_CXX/CC/WINDRES, WINDOWS_X86_LEGACY_CXX/CC/AR/WINDRES
#   WINDOWS_X64_LEGACY_CXX/CC/WINDRES, WINDOWS_ARM64_TRIPLE/CXX/CC/WINDRES
#   WINDOWS_MOBILE_CE_WORK_DIR, WINDOWS_MOBILE_CE_BUILD_DIR, SFX_STUB
#
# Cross targets need matching MinGW/macOS/ARM toolchains and cross libraries.
# For curl on cross targets, set PKG_CONFIG_LIBDIR or CARCALC_EXTRA_CXXFLAGS /
# CARCALC_EXTRA_LDFLAGS before running the script.

set -euo pipefail
cd "$(dirname "$0")"
ROOT="$PWD"

# Local cross toolchains from setup_toolchains.sh (see 000_DO_NOT_COMMIT).
for tool_dir in /tmp/opencode/carcalc-tools/osxcross/target/bin /tmp/opencode/carcalc-tools/llvm-mingw/bin; do
    if [[ -d "$tool_dir" ]]; then
        PATH="$PATH:$tool_dir"
    fi
done
export PATH

RELEASE_DIR="${RELEASE_DIR:-$ROOT/release}"
BUILD_ROOT="${STAGE_BUILD_ROOT:-$ROOT/.stage-build}"

SKIPPED=()
CURRENT_TARGET=""

die() {
    echo "error: $*" >&2
    exit 1
}

# Prefer the first tool that is actually installed; callers can still override
# with the matching MACOS_X64_* variables.
first_tool() {
    local candidate
    for candidate in "$@"; do
        if command -v "$candidate" >/dev/null 2>&1; then
            printf '%s' "$candidate"
            return 0
        fi
    done
    printf '%s' "$1"
}

missing_tools() {
    local tool result=""
    for tool in "$@"; do
        command -v "$tool" >/dev/null 2>&1 || result="${result:+$result }$tool"
    done
    printf '%s' "$result"
}

# Returns 3 when tools are missing so the caller can pass that through and
# let stage_target() mark the target as skipped instead of aborting the run.
# Code 2 is deliberately reserved: build tools use it for real failures.
require_tools() {
    local missing
    missing=$(missing_tools "$@")
    if [[ -n "$missing" ]]; then
        echo "==> SKIPPED $CURRENT_TARGET: missing tool(s): $missing" >&2
        SKIPPED+=("$CURRENT_TARGET: missing tool(s): $missing")
        return 3
    fi
    return 0
}

stage_assets() {
    local dir="$1"
    local target="$2"
    local exe="$3"
    local name cpu package_type cab_line="n/a"

    mkdir -p "$dir"
    for name in LICENSE cars.db cars_en.db cars_pl.db THIRD_PARTY_LICENSES.md; do
        [[ -f "$name" ]] || die "missing release asset: $name"
        cp -f "$name" "$dir/$name"
    done

    rm -rf "$dir/translations" "$dir/licenses"
    [[ ! -d translations ]] || cp -a translations "$dir/translations"
    [[ ! -d licenses ]] || cp -a licenses "$dir/licenses"

    case "$target" in
        linux-x86)          cpu='32-bit x86 (i686)' ;;
        linux-x64)          cpu='64-bit x86 (x86_64)' ;;
        linux-arm)          cpu='ARM64 (AArch64)' ;;
        macos-x64-legacy)   cpu='64-bit x86 (x86_64)' ;;
        windows-x86-legacy) cpu='32-bit x86 (i686)' ;;
        windows-x64)        cpu='64-bit x86 (x86_64)' ;;
        windows-x64-legacy) cpu='64-bit x86 (x86_64)' ;;
        windows-arm64)      cpu='ARM64 (AArch64)' ;;
        windows-mobile-arm) cpu='ARM920T / ARMv4T (Windows Mobile processor type 2336)' ;;
        *)                  cpu="$target" ;;
    esac
    if [[ "$target" == windows-mobile-arm ]]; then
        package_type='Windows CE/Mobile installer CAB (MSCE control file)'
        cab_line="$target.cab"
    elif [[ "$target" == windows-* ]]; then
        package_type='plain CAB archive (desktop Windows)'
        cab_line="$target.cab"
    else
        package_type='tar.gz archive'
    fi
    cat > "$dir/ARCHITECTURE.txt" <<EOF
CarCalc release package
Target:     $target
CPU:        $cpu
Executable: $exe
CAB:        $cab_line
Package:    $package_type
EOF
}

archive_target() {
    local target="$1"
    local dir="$RELEASE_DIR/$target"
    local archive sfx_stub=""
    local made=0
    local ext

    # Remove formats left by an earlier run so a skipped tool cannot leave a
    # stale archive behind.
    for ext in tar.gz zip 7z exe cab; do
        rm -f "$RELEASE_DIR/$target.$ext"
    done

    # Archives live beside the target folders, never inside them, so an
    # archive can never include itself. Windows targets get ZIP for broad
    # compatibility, 7z for better compression, and a self-extracting EXE
    # when a Windows SFX module is available.
    case "$target" in
        windows-*)
            if command -v zip >/dev/null 2>&1; then
                archive="$RELEASE_DIR/$target.zip"
                rm -f "$archive"
                (cd "$dir" && zip -q -r "$archive" .)
                [[ -s "$archive" ]] || die "failed to create archive for $target"
                echo "==> archived $archive"
                made=1
            fi
            if command -v 7z >/dev/null 2>&1; then
                archive="$RELEASE_DIR/$target.7z"
                rm -f "$archive"
                (cd "$dir" && 7z a -bso0 -bsp0 "$archive" . >/dev/null)
                [[ -s "$archive" ]] || die "failed to create archive for $target"
                echo "==> archived $archive"
                made=1
            fi
            sfx_stub="${SFX_STUB:-}"
            if [[ -z "$sfx_stub" && -f /usr/lib/7zip/7z.sfx ]]; then
                sfx_stub=/usr/lib/7zip/7z.sfx
            fi
            if [[ -z "$sfx_stub" && -f /tmp/opencode/carcalc-tools/7z-extra/7z.sfx ]]; then
                sfx_stub=/tmp/opencode/carcalc-tools/7z-extra/7z.sfx
            fi
            if command -v 7z >/dev/null 2>&1 && [[ -n "$sfx_stub" && -f "$sfx_stub" ]]; then
                archive="$RELEASE_DIR/$target.exe"
                rm -f "$archive"
                (cd "$dir" && 7z a -bso0 -bsp0 "-sfx$sfx_stub" "$archive" . >/dev/null)
                [[ -s "$archive" ]] || die "failed to create archive for $target"
                echo "==> archived $archive"
                made=1
            else
                echo "==> no Windows SFX module for $target; set SFX_STUB to a 7-Zip 7z.sfx file to build $target.exe" >&2
            fi
            if [[ "$made" -eq 0 ]]; then
                echo "==> zip and 7z not found; using tar.gz for $target" >&2
                archive="$RELEASE_DIR/$target.tar.gz"
                rm -f "$archive"
                tar -czf "$archive" -C "$dir" .
                [[ -s "$archive" ]] || die "failed to create archive for $target"
                echo "==> archived $archive"
            fi
            cabinet_target "$target"
            ;;
        *)
            archive="$RELEASE_DIR/$target.tar.gz"
            rm -f "$archive"
            tar -czf "$archive" -C "$dir" .
            [[ -s "$archive" ]] || die "failed to create archive for $target"
            echo "==> archived $archive"
            ;;
    esac
}

cabinet_target() {
    local target="$1"
    local mode="archive"
    local arch="" exe=""
    local archive="$RELEASE_DIR/$target.cab"
    local -a args=()

    case "$target" in
        windows-mobile-arm)
            mode=installer
            arch=arm920
            exe=CarCalc-mobile-arm920.exe
            ;;
    esac

    if ! command -v python3 >/dev/null 2>&1; then
        echo "==> python3 not found; skipped CAB for $target" >&2
        return 0
    fi
    rm -f "$archive"
    args=(--mode "$mode" --source "$RELEASE_DIR/$target" --output "$archive")
    if [[ "$mode" == installer ]]; then
        args+=(--arch "$arch" --exe "$exe")
    fi
    python3 "$ROOT/make_cab.py" "${args[@]}" || die "failed to create CAB for $target"
    [[ -s "$archive" ]] || die "failed to create CAB for $target"
    echo "==> archived $archive"
}

stage_target() {
    local target="$1"
    local filename="$2"
    local builder="$3"
    local dir="$RELEASE_DIR/$target"
    local dest="$dir/$filename"
    local rc=0

    CURRENT_TARGET="$target"
    mkdir -p "$dir"
    "$builder" "$dest" || rc=$?
    if [[ "$rc" -eq 3 ]]; then
        local ext
        rm -rf "$dir"
        for ext in tar.gz zip 7z exe cab; do
            rm -f "$RELEASE_DIR/$target.$ext"
        done
        return 0
    fi
    [[ "$rc" -eq 0 ]] || die "$builder failed for $target (exit $rc)"
    [[ -f "$dest" ]] || die "$builder did not produce $dest"
    case "$filename" in
        *.exe) ;;
        *) chmod +x "$dest" ;;
    esac
    stage_assets "$dir" "$target" "$filename"
    archive_target "$target"
    echo "==> staged $dest"
}

linux_cross_x11_root() {
    local root="${CARCALC_LINUX_X11_ROOT:-}"
    local candidate
    if [[ -z "$root" ]]; then
        for candidate in \
            /tmp/opencode/carcalc-tools/linux-x11-sysroot \
            /tmp/opencode/carcalc-tools/linux-x11-sysroot-i386; do
            if [[ -d "$candidate" ]]; then
                root="$candidate"
                break
            fi
        done
    fi
    printf '%s' "$root"
}

write_linux_toolchain() {
    local name="$1"
    local triple="$2"
    local processor="$3"
    local cc="$4"
    local cxx="$5"
    local build_dir="$BUILD_ROOT/$name"
    local file="$build_dir/toolchain.cmake"
    local x11_root
    local find_roots="/usr/$triple"

    x11_root=$(linux_cross_x11_root)
    if [[ -n "$x11_root" && -d "$x11_root" ]]; then
        find_roots="$x11_root;/usr/$triple"
    fi

    mkdir -p "$build_dir"
    cat > "$file" <<EOF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR $processor)
set(CMAKE_C_COMPILER $cc)
set(CMAKE_CXX_COMPILER $cxx)
set(CMAKE_FIND_ROOT_PATH $find_roots)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
EOF
    # Cross sysroots do not always put headers where CMake's X11 finder
    # looks. Point it at the sysroot include directory explicitly.
    if [[ -f "$x11_root/usr/include/X11/Xlib.h" ]]; then
        local var
        for var in X11_X11_INCLUDE_PATH X11_Xext_INCLUDE_PATH \
                   X11_Xinerama_INCLUDE_PATH X11_Xcursor_INCLUDE_PATH \
                   X11_Xfixes_INCLUDE_PATH X11_Xft_INCLUDE_PATH \
                   X11_Xrender_INCLUDE_PATH FONTCONFIG_INCLUDE_DIR; do
            printf 'set(%s "%s/usr/include" CACHE PATH "")\n' \
                "$var" "$x11_root" >> "$file"
        done
    fi
    echo "$file"
}

build_linux_x64() {
    local dest="$1"
    require_tools "${CC:-gcc}" "${CXX:-g++}" "${AR:-ar}" cmake || return $?
    BUILD_DIR="$BUILD_ROOT/linux-x64" CLEAN=0 OUT="$dest" ./build_full.sh
}

build_linux_x86() {
    local dest="$1"
    local cc="${LINUX_X86_CC:-i686-linux-gnu-gcc}"
    local cxx="${LINUX_X86_CXX:-i686-linux-gnu-g++}"
    local ar="${LINUX_X86_AR:-i686-linux-gnu-ar}"
    local toolchain
    local x11_root
    local cflags="${CARCALC_EXTRA_CFLAGS:-}"
    local cxxflags="${CARCALC_EXTRA_CXXFLAGS:-}"
    local ldflags="${CARCALC_EXTRA_LDFLAGS:-}"

    require_tools "$cc" "$cxx" "$ar" cmake || return $?
    x11_root=$(linux_cross_x11_root)
    if [[ -n "$x11_root" && -d "$x11_root/usr/lib/i386-linux-gnu" ]]; then
        ldflags="$ldflags -L$x11_root/usr/lib/i386-linux-gnu"
    fi
    if [[ -n "$x11_root" && -f "$x11_root/usr/include/X11/Xlib.h" ]]; then
        cflags="$cflags -I$x11_root/usr/include"
        cxxflags="$cxxflags -I$x11_root/usr/include"
    fi
    toolchain=$(write_linux_toolchain linux-x86 i686-linux-gnu i686 "$cc" "$cxx")
    CARCALC_CMAKE_TOOLCHAIN_FILE="$toolchain" \
    CARCALC_EXTRA_CFLAGS="$cflags" \
    CARCALC_EXTRA_CXXFLAGS="$cxxflags" \
    CARCALC_EXTRA_LDFLAGS="$ldflags" \
    BUILD_DIR="$BUILD_ROOT/linux-x86" CC="$cc" CXX="$cxx" AR="$ar" \
    CLEAN=0 OUT="$dest" ./build_full.sh
}

build_linux_arm() {
    local dest="$1"
    local triple="${LINUX_ARM_TRIPLE:-aarch64-linux-gnu}"
    local processor="${LINUX_ARM_PROCESSOR:-aarch64}"
    local cc="${LINUX_ARM_CC:-${triple}-gcc}"
    local cxx="${LINUX_ARM_CXX:-${triple}-g++}"
    local ar="${LINUX_ARM_AR:-${triple}-ar}"
    local toolchain
    local x11_root
    local ldflags="${CARCALC_EXTRA_LDFLAGS:-}"

    require_tools "$cc" "$cxx" "$ar" cmake || return $?
    x11_root=$(linux_cross_x11_root)
    if [[ -z "$x11_root" || ! -f "$x11_root/usr/lib/$triple/libssl.so" ]]; then
        echo "==> SKIPPED $CURRENT_TARGET: missing target-architecture X11/curl/OpenSSL development libraries" >&2
        echo "    install libssl-dev:$triple and set CARCALC_LINUX_X11_ROOT to a sysroot containing libX11/libXext/libcurl/libssl" >&2
        SKIPPED+=("$CURRENT_TARGET: missing target-architecture X11/curl/OpenSSL development libraries")
        return 3
    fi
    if [[ -d "$x11_root/usr/lib/$triple" ]]; then
        ldflags="$ldflags -L$x11_root/usr/lib/$triple"
    fi
    toolchain=$(write_linux_toolchain linux-arm "$triple" "$processor" "$cc" "$cxx")
    CARCALC_CMAKE_TOOLCHAIN_FILE="$toolchain" \
    CARCALC_EXTRA_LDFLAGS="$ldflags" \
    BUILD_DIR="$BUILD_ROOT/linux-arm" CC="$cc" CXX="$cxx" AR="$ar" \
    CLEAN=0 OUT="$dest" ./build_full.sh
}

build_windows_x64() {
    local dest="$1"
    local triple="${WINDOWS_TRIPLE:-x86_64-w64-mingw32}"
    local cxx="${WINDOWS_X64_CXX:-${CXX:-${triple}-g++}}"
    local cc="${WINDOWS_X64_CC:-${CC:-${triple}-gcc}}"
    local windres="${WINDOWS_X64_WINDRES:-${WINDRES:-${triple}-windres}}"

    require_tools "$cxx" "$cc" "$windres" cmake || return $?
    CXX="$cxx" CC="$cc" WINDRES="$windres" \
    CARCALC_DEPS="$BUILD_ROOT/windows-x64-deps" \
    OUT="$dest" ./compile_windows.sh
}

build_windows_x86_legacy() {
    local dest="$1"
    local cxx="${WINDOWS_X86_LEGACY_CXX:-${CXX:-i686-w64-mingw32-g++}}"
    local cc="${WINDOWS_X86_LEGACY_CC:-${CC:-i686-w64-mingw32-gcc}}"
    local ar="${WINDOWS_X86_LEGACY_AR:-${AR:-i686-w64-mingw32-ar}}"
    local windres="${WINDOWS_X86_LEGACY_WINDRES:-${WINDRES:-i686-w64-mingw32-windres}}"

    require_tools "$cxx" "$cc" "$ar" "$windres" cmake || return $?
    CXX="$cxx" CC="$cc" AR="$ar" WINDRES="$windres" \
    CARCALC_LEGACY_DEPS="$BUILD_ROOT/windows-x86-legacy-deps" \
    CARCALC_LEGACY_BUILD="$BUILD_ROOT/windows-x86-legacy-build" \
    OUT="$dest" ./compile_windows_legacy.sh
}

build_windows_x64_legacy() {
    local dest="$1"
    local triple="${WINDOWS_TRIPLE:-x86_64-w64-mingw32}"
    local cxx="${WINDOWS_X64_LEGACY_CXX:-${CXX:-${triple}-g++}}"
    local cc="${WINDOWS_X64_LEGACY_CC:-${CC:-${triple}-gcc}}"
    local windres="${WINDOWS_X64_LEGACY_WINDRES:-${WINDRES:-${triple}-windres}}"

    require_tools "$cxx" "$cc" "$windres" cmake || return $?
    CXX="$cxx" CC="$cc" WINDRES="$windres" \
    CARCALC_DEPS="$BUILD_ROOT/windows-x64-legacy-deps" \
    WINDOWS_WINNT=0x0502 \
    WINDOWS_SUBSYSTEM_MAJOR=5 WINDOWS_SUBSYSTEM_MINOR=2 \
    OUT="$dest" ./compile_windows.sh
}

build_windows_arm64() {
    local dest="$1"
    local triple="${WINDOWS_ARM64_TRIPLE:-aarch64-w64-mingw32}"
    local cxx="${WINDOWS_ARM64_CXX:-${CXX:-${triple}-g++}}"
    local cc="${WINDOWS_ARM64_CC:-${CC:-${triple}-gcc}}"
    local windres="${WINDOWS_ARM64_WINDRES:-${WINDRES:-${triple}-windres}}"

    require_tools "$cxx" "$cc" "$windres" cmake || return $?
    CXX="$cxx" CC="$cc" WINDRES="$windres" \
    CARCALC_DEPS="$BUILD_ROOT/windows-arm64-deps" \
    WINDOWS_TRIPLE="$triple" \
    WINDOWS_PROCESSOR=ARM64 \
    WINDOWS_WINNT=0x0600 \
    WINDOWS_SUBSYSTEM_MAJOR=6 WINDOWS_SUBSYSTEM_MINOR=0 \
    OUT="$dest" ./compile_windows.sh
}

build_windows_mobile_arm() {
    local dest="$1"
    local ce_work="${WINDOWS_MOBILE_CE_WORK_DIR:-/tmp/opencode/carcalc-ce}"
    local ce_build="${WINDOWS_MOBILE_CE_BUILD_DIR:-/tmp/opencode/carcalc-ce-build}"

    require_tools cmake python3 curl tar ar sha256sum || return $?
    CE_WORK_DIR="$ce_work" \
    CE_BUILD_DIR="$ce_build" \
    OUT="$dest" ./compile_windows_ce.sh
}

build_macos_x64_legacy() {
    local dest="$1"
    local cc="${MACOS_X64_CC:-${CC:-$(first_tool x86_64-apple-darwin20.4-clang x86_64-apple-darwin-clang)}}"
    local cxx="${MACOS_X64_CXX:-${CXX:-$(first_tool x86_64-apple-darwin20.4-clang++ x86_64-apple-darwin-clang++)}}"
    local ar="${MACOS_X64_AR:-${AR:-$(first_tool x86_64-apple-darwin20.4-ar x86_64-apple-darwin-ar)}}"
    local deployment="${MACOS_DEPLOYMENT_TARGET:-10.15}"
    local stdlib="${MACOS_STDLIB:-libc++}"
    local build_dir="$BUILD_ROOT/macos-x64-legacy"
    local toolchain="$build_dir/toolchain.cmake"
    local sdk_lines=""
    local system_version="${MACOS_SYSTEM_VERSION:-20.4}"
    local extra_flags="-mmacosx-version-min=$deployment -stdlib=$stdlib"
    local framework_flags="-framework Cocoa -framework CoreFoundation -framework CoreGraphics -framework ApplicationServices -framework Carbon"
    local curl_inc="$build_dir/curl-include"
    local host_curl_inc=""
    local curl_cflags="${CARCALC_CURL_CFLAGS:-}"
    local curl_libs="${CARCALC_CURL_LIBS:-}"
    local use_sdk_curl=0

    require_tools "$cc" "$cxx" "$ar" cmake || return $?
    mkdir -p "$build_dir"
    if [[ -n "${MACOS_SDKROOT:-}" ]]; then
        sdk_lines="set(CMAKE_OSX_SYSROOT $MACOS_SDKROOT)"
    fi

    cat > "$toolchain" <<EOF
set(CMAKE_SYSTEM_NAME Darwin)
set(CARCALC_DARWIN 1)
set(CMAKE_SYSTEM_VERSION $system_version)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER $cc)
set(CMAKE_CXX_COMPILER $cxx)
set(CMAKE_OBJCXX_COMPILER $cxx)
set(CMAKE_OSX_DEPLOYMENT_TARGET $deployment)
$sdk_lines
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
EOF

    # Prefer curl headers from the macOS SDK. Older SDKs omit them, so fall
    # back to copying the host headers into the build tree; never pass a host
    # /usr/include path to the cross compiler.
    if [[ -z "$curl_cflags" ]]; then
        local sdk_curl_h
        for sdk_curl_h in "$(dirname "$(dirname "$cc")")"/SDK/MacOSX*.sdk/usr/include/curl/curl.h; do
            if [[ -f "$sdk_curl_h" ]]; then
                use_sdk_curl=1
                curl_libs="-lcurl"
                break
            fi
        done
    fi
    if [[ "$use_sdk_curl" -eq 0 && -z "$curl_cflags" ]]; then
        host_curl_inc=$(pkg-config --variable=includedir libcurl 2>/dev/null || true)
        if [[ -n "$host_curl_inc" && -f "$host_curl_inc/curl/curl.h" ]]; then
            mkdir -p "$curl_inc/curl"
            cp -f "$host_curl_inc"/curl/*.h "$curl_inc/curl/"
            curl_cflags="-I$curl_inc"
            curl_libs="-lcurl"
        fi
    fi
    if [[ "$use_sdk_curl" -eq 0 && -z "$curl_cflags" ]] && command -v pkg-config >/dev/null 2>&1; then
        curl_cflags=$(pkg-config --cflags libcurl 2>/dev/null || true)
    fi
    if [[ -z "$curl_libs" ]] && command -v pkg-config >/dev/null 2>&1; then
        curl_libs=$(pkg-config --libs libcurl 2>/dev/null || true)
    fi

    CARCALC_CURL_CFLAGS="$curl_cflags" \
    CARCALC_CURL_LIBS="$curl_libs" \
    CARCALC_CMAKE_TOOLCHAIN_FILE="$toolchain" \
    CARCALC_FLTK_BACKEND_X11=OFF \
    CARCALC_EXTRA_CFLAGS="${CARCALC_EXTRA_CFLAGS:-} $extra_flags" \
    CARCALC_EXTRA_CXXFLAGS="${CARCALC_EXTRA_CXXFLAGS:-} $extra_flags" \
    CARCALC_EXTRA_OBJCXXFLAGS="${CARCALC_EXTRA_OBJCXXFLAGS:-} $extra_flags" \
    CARCALC_EXTRA_LDFLAGS="${CARCALC_EXTRA_LDFLAGS:-} $extra_flags $framework_flags" \
    BUILD_DIR="$build_dir" CC="$cc" CXX="$cxx" AR="$ar" \
    CLEAN=0 OUT="$dest" ./build_full.sh
}

if [[ "${STAGE_CLEAN:-0}" == "1" ]]; then
    rm -rf "$RELEASE_DIR"
fi
mkdir -p "$RELEASE_DIR" "$BUILD_ROOT"

# Every target is always attempted, even if an earlier toolchain is missing.
stage_target linux-x86 CarCalc build_linux_x86
stage_target linux-x64 CarCalc build_linux_x64
stage_target windows-x64 CarCalc-x64.exe build_windows_x64
stage_target windows-x86-legacy CarCalc-x86.exe build_windows_x86_legacy
stage_target windows-x64-legacy CarCalc-x64-legacy.exe build_windows_x64_legacy
stage_target macos-x64-legacy CarCalc build_macos_x64_legacy
stage_target linux-arm CarCalc build_linux_arm
stage_target windows-arm64 CarCalc-arm64.exe build_windows_arm64
stage_target windows-mobile-arm CarCalc-mobile-arm920.exe build_windows_mobile_arm

echo
if [[ "${#SKIPPED[@]}" -gt 0 ]]; then
    echo "Skipped targets (install a cross toolchain or set the matching override):"
    printf '  - %s\n' "${SKIPPED[@]}"
fi
echo "Done: staged available targets in $RELEASE_DIR"
