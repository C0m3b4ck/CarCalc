#!/usr/bin/env bash
# Cross-compile CarCalc for Windows CE 4.20 / ARM920T with CeGCC 0.59.1.
#
# Usage:
#   ./compile_windows_ce.sh
#   OUT=/tmp/opencode/CarCalc-mobile-arm920.exe ./compile_windows_ce.sh
#
# Optional overrides:
#   CE_WORK_DIR      - cache/toolchain root (default: /tmp/opencode/carcalc-ce)
#   CE_TOOLCHAIN_DIR - extracted CeGCC root (default: $CE_WORK_DIR/toolchain)
#   CE_BUILD_DIR     - patched sources and object files
#                      (default: /tmp/opencode/carcalc-ce-build)
#   CE_CACHE_DIR     - downloaded packages (default: $CE_WORK_DIR/cache)
#
# All downloaded packages are verified against the SHA256 checksums below.
# The repository sources are copied into CE_BUILD_DIR before patching; this
# script never modifies tracked .cpp/.cxx/.h files.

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
REPO="$PWD"

OUT="${OUT:-$REPO/CarCalc-mobile-arm920.exe}"
CE_WORK_DIR="${CE_WORK_DIR:-/tmp/opencode/carcalc-ce}"
CE_TOOLCHAIN_DIR="${CE_TOOLCHAIN_DIR:-$CE_WORK_DIR/toolchain}"
CE_BUILD_DIR="${CE_BUILD_DIR:-/tmp/opencode/carcalc-ce-build}"
CE_CACHE_DIR="${CE_CACHE_DIR:-$CE_WORK_DIR/cache}"

for path_var in OUT CE_WORK_DIR CE_TOOLCHAIN_DIR CE_BUILD_DIR CE_CACHE_DIR; do
    value="${!path_var}"
    if [[ "$value" != /* ]]; then
        printf -v "$path_var" '%s/%s' "$REPO" "$value"
    fi
done

for tool in curl tar ar python3 cmake sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "error: missing tool: $tool" >&2
        exit 1
    }
done

# URLs and checksums verified on 2026-11-29. CeGCC's host programs are 32-bit
# i386 ELF binaries, so the i386 GMP/MPFR packages are the ones needed here.
CEGCC_URL='https://downloads.sourceforge.net/project/cegcc/cegcc/0.59.1/mingw32ce-0.59.1.tar.bz2'
CEGCC_SHA256='dd7e08204330323fb392b83aeb16abdf9d165eeebd9bcb93dc7f9560b8027470'
GMP_URL='http://archive.debian.org/debian/pool/main/g/gmp/libgmp3c2_4.2.2+dfsg-3_i386.deb'
GMP_SHA256='9af882774b7bb0e3d1892e17bd8a80d7b70dc6099c23bc3b8ef6f1ee050d496f'
MPFR_URL='http://archive.debian.org/debian/pool/main/m/mpfr/libmpfr1ldbl_2.3.1.dfsg.1-2_i386.deb'
MPFR_SHA256='182704d3cfa9d8c719094525ca8f7a6d4417d83a3a8099d33b905be02100ea3d'

mkdir -p "$CE_CACHE_DIR" "$CE_TOOLCHAIN_DIR" "$CE_BUILD_DIR"

fetch() {
    local name="$1" url="$2" expected="$3"
    local file="$CE_CACHE_DIR/$name" actual
    if [[ -f "$file" ]]; then
        actual="$(sha256sum "$file" | awk '{print $1}')"
        if [[ "$actual" == "$expected" ]]; then
            echo "==> Using cached $name"
            return 0
        fi
        echo "==> Discarding $name with unexpected SHA256 $actual" >&2
        rm -f "$file"
    fi
    echo "==> Downloading $name"
    curl -fL --retry 3 --connect-timeout 20 -o "$file.tmp" "$url"
    actual="$(sha256sum "$file.tmp" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "error: SHA256 mismatch for $name: expected $expected, got $actual" >&2
        rm -f "$file.tmp"
        exit 1
    fi
    mv "$file.tmp" "$file"
}

fetch "$(basename "$CEGCC_URL")" "$CEGCC_URL" "$CEGCC_SHA256"
fetch "$(basename "$GMP_URL")" "$GMP_URL" "$GMP_SHA256"
fetch "$(basename "$MPFR_URL")" "$MPFR_URL" "$MPFR_SHA256"

CEGCC_ARCHIVE="$CE_CACHE_DIR/$(basename "$CEGCC_URL")"
GMP_DEB="$CE_CACHE_DIR/$(basename "$GMP_URL")"
MPFR_DEB="$CE_CACHE_DIR/$(basename "$MPFR_URL")"
TOOLCHAIN="$CE_TOOLCHAIN_DIR/opt/mingw32ce"
PREFIX="$TOOLCHAIN/bin/arm-mingw32ce"

if [[ ! -x "$PREFIX-g++" ]]; then
    echo "==> Extracting CeGCC 0.59.1"
    tar -xjf "$CEGCC_ARCHIVE" -C "$CE_TOOLCHAIN_DIR"
fi
[[ -x "$PREFIX-g++" ]] || { echo "error: CeGCC g++ missing" >&2; exit 1; }

CE_OLDLIB_ROOT="$CE_WORK_DIR/oldlibs/root32"
CE_OLDLIBS="$CE_OLDLIB_ROOT/usr/lib"
mkdir -p "$CE_OLDLIB_ROOT"
if [[ ! -f "$CE_OLDLIBS/libgmp.so.3" || ! -f "$CE_OLDLIBS/libmpfr.so.1" ]]; then
    echo "==> Extracting i386 GMP/MPFR runtime libraries"
    for deb in "$GMP_DEB" "$MPFR_DEB"; do
        deb_dir="$CE_WORK_DIR/oldlibs/$(basename "$deb" .deb)"
        mkdir -p "$deb_dir"
        (cd "$deb_dir" && ar x "$deb" && tar -xzf data.tar.gz -C "$CE_OLDLIB_ROOT")
    done
fi
export LD_LIBRARY_PATH="$CE_OLDLIBS${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

echo "==> Checking CeGCC host programs"
"$PREFIX-g++" --version >/dev/null

# CeGCC 0.59.1 headers hide ANSI declarations under __COREDLL__ and select
# either ANSI or wide structs according to UNICODE. CarCalc builds with
# UNICODE undefined, but FLTK and the WinCE APIs still need both variants.
python3 - "$TOOLCHAIN/arm-mingw32ce/include" <<'PY'
from pathlib import Path
import sys

inc = Path(sys.argv[1])

def replace(name, old, new):
    path = inc / name
    text = path.read_text(encoding="utf-8", errors="surrogateescape")
    if old in text:
        path.write_text(text.replace(old, new, 1), encoding="utf-8", errors="surrogateescape")
    elif new not in text:
        raise SystemExit("unexpected %s header; cannot apply CeGCC patch" % name)

replace("direct.h",
        "#ifdef __COREDLL__\n# include_next <direct.h>\n#else /* __COREDLL__ */",
        "#if 1 /* CarCalc: expose directory declarations on Windows CE */")
replace("direct.h", "#ifndef __COREDLL__", "#if 1 /* CarCalc */")
replace("direct.h", "#ifdef __MSVCRT__ ", "#if 1 /* CarCalc */")

for name in ("locale.h", "signal.h"):
    replace(name,
            "#ifdef __COREDLL__\n# include_next <%s>\n#else /* __COREDLL__ */" % name,
            "#if 1 /* CarCalc: expose declarations on Windows CE */")

shellapi = inc / "shellapi.h"
text = shellapi.read_text(encoding="utf-8", errors="surrogateescape")
marker = "#if 1 /* CarCalc: define both ANSI and wide structs on Windows CE */"
if marker not in text:
    text = text.replace(
        "#ifdef UNICODE\ntypedef struct _SHELLEXECUTEINFO {",
        marker + "\ntypedef struct _SHELLEXECUTEINFOW {", 1,
    )
    text = text.replace(
        "} SHELLEXECUTEINFOW,*LPSHELLEXECUTEINFOW;\n#else\ntypedef struct _SHELLEXECUTEINFO {",
        "} SHELLEXECUTEINFOW,*LPSHELLEXECUTEINFOW;\n#endif\ntypedef struct _SHELLEXECUTEINFOA {", 1,
    )
    text = text.replace(
        "} SHELLEXECUTEINFOA,*LPSHELLEXECUTEINFOA;\n#endif\ntypedef struct _SHFILEOPSTRUCTA {",
        "} SHELLEXECUTEINFOA,*LPSHELLEXECUTEINFOA;\ntypedef struct _SHFILEOPSTRUCTA {", 1,
    )
    if marker not in text:
        raise SystemExit("unexpected shellapi.h header; cannot apply CeGCC patch")
ce_shell_marker = (
    "BOOL WINAPI ShellExecuteEx(LPSHELLEXECUTEINFOW);\n"
    "HINSTANCE WINAPI ShellExecuteA(HWND,LPCSTR,LPCSTR,LPCSTR,LPCSTR,INT);\n"
    "#endif /* _WIN32_WCE */"
)
if ce_shell_marker not in text:
    needle = "BOOL WINAPI ShellExecuteEx(LPSHELLEXECUTEINFOW);\n#endif /* _WIN32_WCE */"
    if needle not in text:
        raise SystemExit("ShellExecuteEx declaration not found in shellapi.h")
    text = text.replace(
        needle,
        "BOOL WINAPI ShellExecuteEx(LPSHELLEXECUTEINFOW);\n"
        "HINSTANCE WINAPI ShellExecuteA(HWND,LPCSTR,LPCSTR,LPCSTR,LPCSTR,INT);\n"
        "#endif /* _WIN32_WCE */",
        1,
    )
shellapi.write_text(text, encoding="utf-8", errors="surrogateescape")

replace("shlobj.h",
        "#ifdef _WIN32_WCE\nBOOL WINAPI SHGetPathFromIDList(LPCITEMIDLIST,LPWSTR);\n"
        "#else\nBOOL WINAPI SHGetPathFromIDListA(LPCITEMIDLIST,LPSTR);\n"
        "BOOL WINAPI SHGetPathFromIDListW(LPCITEMIDLIST,LPWSTR);\n#endif",
        "BOOL WINAPI SHGetPathFromIDList(LPCITEMIDLIST,LPWSTR);\n"
        "BOOL WINAPI SHGetPathFromIDListA(LPCITEMIDLIST,LPSTR);\n"
        "BOOL WINAPI SHGetPathFromIDListW(LPCITEMIDLIST,LPWSTR);")
replace("shlobj.h",
        "typedef IShellExecuteHookA IShellExecuteHook;",
        "typedef IShellExecuteHookW IShellExecuteHook;")

replace("winbase.h",
        "#ifdef _WIN32_WCE\n# if (_WIN32_WCE >= 0x300)\n"
        "WINBASEAPI FARPROC WINAPI GetProcAddressA(HINSTANCE,LPCSTR);\n# endif\n"
        "WINBASEAPI FARPROC WINAPI GetProcAddressW(HINSTANCE,LPCWSTR);\n#else",
        "#ifdef _WIN32_WCE\n# if (_WIN32_WCE >= 0x300)\n"
        "WINBASEAPI FARPROC WINAPI GetProcAddressA(HINSTANCE,LPCSTR);\n# endif\n"
        "WINBASEAPI FARPROC WINAPI GetProcAddressW(HINSTANCE,LPCWSTR);\n"
        "WINBASEAPI FARPROC WINAPI GetProcAddress(HINSTANCE,LPCSTR);\n#else")
PY

SHIM="$CE_BUILD_DIR/shim"
mkdir -p "$SHIM"

cat > "$SHIM/errno.h" <<'EOF'
/* Windows CE compatibility errno shim for CeGCC 0.59.1.
   Defines the standard errno names plus constants used by modern C++ headers. */
#ifndef _ERRNO_H_
#define _ERRNO_H_

#include <_mingw.h>

#define EPERM 1
#define ENOFILE 2
#define ENOENT 2
#define ESRCH 3
#define EINTR 4
#define EIO 5
#define ENXIO 6
#define E2BIG 7
#define ENOEXEC 8
#define EBADF 9
#define ECHILD 10
#define EAGAIN 11
#define ENOMEM 12
#define EACCES 13
#define EFAULT 14
#define EBUSY 16
#define EEXIST 17
#define EXDEV 18
#define ENODEV 19
#define ENOTDIR 20
#define EISDIR 21
#define EINVAL 22
#define ENFILE 23
#define EMFILE 24
#define ENOTTY 25
#define EFBIG 27
#define ENOSPC 28
#define ESPIPE 29
#define EROFS 30
#define EMLINK 31
#define EPIPE 32
#define EDOM 33
#define ERANGE 34
#define EDEADLOCK 36
#define EDEADLK 36
#define ENAMETOOLONG 38
#define ENOLCK 39
#define ENOSYS 40
#define ENOTEMPTY 41
#define EILSEQ 42
#define EOVERFLOW 75
#define ENOTSUP 95
#define EOPNOTSUPP ENOTSUP
#define ECANCELED 125
#define EWOULDBLOCK EAGAIN
#define ENODATA 61
#define ETIMEDOUT 60
#define EPROTO 71

#ifndef RC_INVOKED
#ifdef __cplusplus
extern "C" {
#endif
_CRTIMP int* __cdecl _errno(void);
#ifdef __cplusplus
}
#endif
#define errno (*_errno())
#endif

#endif /* _ERRNO_H_ */

/* FLTK's file chooser calls strerror() after <errno.h> on desktop MinGW;
   the CeGCC headers do not pull <string.h> in, so do it here. */
#ifndef CARCALC_STRERROR_SHIM
#define CARCALC_STRERROR_SHIM
#include <string.h>
#endif

/* CeGCC's <string.h> omits strerror() for __COREDLL__; the compatibility
   runtime supplies it. */
#ifdef __cplusplus
extern "C" {
#endif
char *strerror(int);
#ifdef __cplusplus
}
#endif
EOF

cat > "$SHIM/win32_shim.h" <<'EOF'
/* Missing Windows CE API declarations used by bundled dependencies. */
#ifndef CARCALC_WIN32_SHIM_H
#define CARCALC_WIN32_SHIM_H

#include <windows.h>

#ifndef CARCALC_GETTICKCOUNT64_DECLARED
#define CARCALC_GETTICKCOUNT64_DECLARED
WINBASEAPI ULONGLONG WINAPI GetTickCount64(void);
#endif

#endif
EOF

cat > "$SHIM/ce-filesystem-shim.h" <<'EOF'
/* Minimal std::filesystem-compatible shim for Windows CE / CeGCC 4.4.
   Supports only the operations used by CarCalc. */
#ifndef CARCALC_CE_FILESYSTEM_SHIM_H
#define CARCALC_CE_FILESYSTEM_SHIM_H

#include <cstring>
#include <string>
#include <windows.h>

namespace std {

#ifndef _CARCALC_ERROR_CODE_DEFINED
#define _CARCALC_ERROR_CODE_DEFINED
class error_code
{
public:
    error_code() : value_(0) {}
    void clear() { value_ = 0; }
    void set(int value) { value_ = value; }
    int value() const { return value_; }
    operator bool() const { return value_ != 0; }
    bool operator!() const { return value_ == 0; }
private:
    int value_;
};
#endif

namespace filesystem {

class path
{
public:
    path() {}
    path(const char *text) : value_(text ? text : "") {}
    path(const std::string &text) : value_(text) {}

    std::string string() const { return value_; }
    std::string generic_string() const
    {
        std::string result = value_;
        for (std::string::size_type i = 0; i < result.size(); ++i)
            if (result[i] == '\\') result[i] = '/';
        return result;
    }

    path stem() const
    {
        const std::string::size_type slash = value_.find_last_of("/\\");
        const std::string::size_type start = slash == std::string::npos ? 0 : slash + 1;
        const std::string::size_type dot = value_.find_last_of('.');
        if (dot == std::string::npos || dot <= start) return path(value_.substr(start));
        return path(value_.substr(start, dot - start));
    }

    path extension() const
    {
        const std::string::size_type slash = value_.find_last_of("/\\");
        const std::string::size_type start = slash == std::string::npos ? 0 : slash + 1;
        const std::string::size_type dot = value_.find_last_of('.');
        if (dot == std::string::npos || dot <= start) return path();
        return path(value_.substr(dot));
    }

    operator std::string() const { return value_; }
    bool operator<(const path &other) const { return value_ < other.value_; }
    bool operator==(const path &other) const { return value_ == other.value_; }

private:
    std::string value_;
};

inline DWORD attributes(const path &item, error_code *error = 0)
{
    const std::string name = item.string();
    const DWORD result = GetFileAttributesA(name.c_str());
    if (error) error->set(result == INVALID_FILE_ATTRIBUTES ? -1 : 0);
    return result;
}

inline bool exists(const path &item)
{
    return attributes(item) != INVALID_FILE_ATTRIBUTES;
}

inline bool is_directory(const path &item, error_code &error)
{
    const DWORD value = attributes(item, &error);
    return value != INVALID_FILE_ATTRIBUTES && (value & FILE_ATTRIBUTE_DIRECTORY) != 0;
}

inline path absolute(const path &item)
{
    const std::string name = item.string();
    char buffer[MAX_PATH];
    const DWORD length = GetFullPathNameA(name.c_str(), MAX_PATH, buffer, 0);
    if (length == 0 || length >= MAX_PATH) return item;
    return path(std::string(buffer, length));
}

namespace copy_options {
enum copy_options_t { none = 0, overwrite_existing = 1 };
}

inline bool copy_file(const path &source, const path &destination,
                      copy_options::copy_options_t options)
{
    return CopyFileA(source.string().c_str(), destination.string().c_str(),
                     options == copy_options::overwrite_existing ? FALSE : TRUE) != 0;
}

class directory_entry
{
public:
    directory_entry() : attributes_(0) {}
    directory_entry(const path &item, DWORD value) : path_(item), attributes_(value) {}
    const ::std::filesystem::path &path() const { return path_; }
    bool is_regular_file() const
    {
        return attributes_ != INVALID_FILE_ATTRIBUTES &&
               (attributes_ & FILE_ATTRIBUTE_DIRECTORY) == 0;
    }
private:
    ::std::filesystem::path path_;
    DWORD attributes_;
};

class directory_iterator
{
public:
    directory_iterator() : state_(0) {}

    directory_iterator(const path &directory, error_code &error)
    {
        state_ = new state();
        std::string pattern = directory.string();
        if (!pattern.empty() && pattern[pattern.size() - 1] != '/' &&
            pattern[pattern.size() - 1] != '\\') pattern += "\\";
        pattern += "*";
        state_->handle = FindFirstFileA(pattern.c_str(), &state_->data);
        state_->valid = state_->handle != INVALID_HANDLE_VALUE;
        if (!state_->valid)
        {
            error.set(-1);
            skip_special();
            return;
        }
        error.clear();
        skip_special();
    }

    directory_iterator(const directory_iterator &other) : state_(other.state_)
    {
        if (state_) ++state_->refs;
    }

    directory_iterator &operator=(const directory_iterator &other)
    {
        if (this == &other) return *this;
        release();
        state_ = other.state_;
        if (state_) ++state_->refs;
        return *this;
    }

    ~directory_iterator() { release(); }

    bool operator==(const directory_iterator &other) const
    {
        return state_ == other.state_ || (!state_ && other.state_ && !other.state_->valid) ||
               (!other.state_ && state_ && !state_->valid);
    }

    bool operator!=(const directory_iterator &other) const { return !(*this == other); }

    directory_iterator &operator++()
    {
        if (!state_ || !state_->valid) return *this;
        if (!FindNextFileA(state_->handle, &state_->data))
        {
            state_->valid = false;
            FindClose(state_->handle);
            state_->handle = INVALID_HANDLE_VALUE;
            return *this;
        }
        skip_special();
        return *this;
    }

    const directory_entry &operator*() const
    {
        static directory_entry empty;
        if (!state_ || !state_->valid) return empty;
        return state_->entry;
    }

private:
    struct state
    {
        HANDLE handle;
        WIN32_FIND_DATAA data;
        directory_entry entry;
        bool valid;
        int refs;
        state() : handle(INVALID_HANDLE_VALUE), valid(false), refs(1) {}
    };

    void skip_special()
    {
        while (state_ && state_->valid)
        {
            const char *name = state_->data.cFileName;
            if (std::strcmp(name, ".") != 0 && std::strcmp(name, "..") != 0) break;
            if (!FindNextFileA(state_->handle, &state_->data))
            {
                state_->valid = false;
                FindClose(state_->handle);
                state_->handle = INVALID_HANDLE_VALUE;
                return;
            }
        }
        if (state_ && state_->valid)
            state_->entry = directory_entry(path(state_->data.cFileName), state_->data.dwFileAttributes);
    }

    void release()
    {
        if (!state_) return;
        if (--state_->refs == 0)
        {
            if (state_->handle != INVALID_HANDLE_VALUE) FindClose(state_->handle);
            delete state_;
        }
        state_ = 0;
    }

    state *state_;
};

} // namespace filesystem
} // namespace std

#endif
EOF

cat > "$CE_BUILD_DIR/ce-shim.h" <<'EOF'
/* CeGCC compatibility definitions for CarCalc/FLTK on Windows CE. */
#ifndef CARCALC_CE_SHIM_H
#define CARCALC_CE_SHIM_H

#include <cstddef>
#include <stddef.h>

template <class T, std::size_t N>
class CEArrayRef
{
public:
  explicit CEArrayRef(const T (&items)[N]) : items_(items) {}
  std::size_t size() const { return N; }
  const T &operator[](std::size_t i) const { return items_[i]; }
private:
  const T (&items_)[N];
};

template <class T, std::size_t N>
CEArrayRef<T, N> ce_array(const T (&items)[N]) { return CEArrayRef<T, N>(items); }

#ifndef CARCALC_FOREACH
/* C++03 replacement for simple range-based for loops over indexable containers. */
#define CARCALC_FOREACH(DECL, VAR, CONTAINER)                              \
  for (std::size_t _cce_i = 0; _cce_i < (CONTAINER).size(); ++_cce_i)      \
    if (bool _cce_once = true)                                            \
      for (DECL VAR = (CONTAINER)[_cce_i]; _cce_once; _cce_once = false)
#endif

#ifndef U32
#define U32 unsigned long
#endif

#ifndef IS_HIGH_SURROGATE
#define IS_HIGH_SURROGATE(w) (((w) & 0xfc00) == 0xd800)
#endif
#ifndef IS_LOW_SURROGATE
#define IS_LOW_SURROGATE(w) (((w) & 0xfc00) == 0xdc00)
#endif

#ifndef _WCHAR_T_DECLARED
#define _WCHAR_T_DECLARED
#ifndef __cplusplus
typedef unsigned short wchar_t;
#endif
#endif

struct _stat;
struct _timeb;

#ifdef __cplusplus
extern "C" {
#endif

char *getenv(const char *);

/* Wide CRT entry points FLTK uses but coredll does not export. */
wchar_t *_wgetenv(const wchar_t *);
int _wputenv(const wchar_t *);
int _wsystem(const wchar_t *);
int _wchmod(const wchar_t *, int);
int _waccess(const wchar_t *, int);
int _wstat(const wchar_t *, struct _stat *);
wchar_t *_wgetcwd(wchar_t *, int);
int _wchdir(const wchar_t *);
int _wunlink(const wchar_t *);
int _wmkdir(const wchar_t *);
int _wrmdir(const wchar_t *);
int _wrename(const wchar_t *, const wchar_t *);
void _ftime(struct _timeb *);

#ifdef __cplusplus
}
#endif

#endif
EOF

# ---------------------------------------------------------------------------
# Build the bundled FLTK 1.4.5 in a /tmp copy. Two small CeGCC incompatibilities
# are patched there: rewind() is missing and math.h already declares trunc().
echo "==> Preparing bundled FLTK 1.4.5"
FLTK_SRC="$CE_BUILD_DIR/fltk-src"
FLTK_BUILD="$CE_BUILD_DIR/fltk-build"
rm -rf "$FLTK_SRC" "$FLTK_BUILD"
mkdir -p "$FLTK_SRC" "$FLTK_BUILD"
cp -a "$REPO/external_libraries/fltk-1.4.5/." "$FLTK_SRC/"

python3 - "$FLTK_SRC" <<'PY'
from pathlib import Path
import re
import sys

src = Path(sys.argv[1])

def replace(name, old, new):
    path = src / name
    text = path.read_text(encoding="utf-8", errors="surrogateescape")
    if old not in text:
        raise SystemExit("unexpected FLTK source: %s" % name)
    path.write_text(text.replace(old, new, 1), encoding="utf-8", errors="surrogateescape")

def regex_replace(name, pattern, new):
    path = src / name
    text = path.read_text(encoding="utf-8", errors="surrogateescape")
    result, count = re.subn(pattern, new, text, count=1, flags=re.S)
    if count != 1:
        raise SystemExit("unexpected FLTK source: %s" % name)
    path.write_text(result, encoding="utf-8", errors="surrogateescape")

replace("src/Fl_Help_View.cxx", "    rewind(fp);", "    fseek(fp, 0, SEEK_SET);")
replace("src/Fl_Timeout.cxx", "#if !HAVE_TRUNC", "#if 0 /* CeGCC math.h declares trunc */")

# Windows CE images (including the QEMU CE7 test image) often have no IMM32.
# FLTK treats that optional IME DLL as fatal, so continue with null IME hooks.
replace(
    "src/Fl_win32.cxx",
    """  s_imm_module = LoadLibrary("IMM32.DLL");
  if (!s_imm_module)
    Fl::fatal("FLTK Lib Error: IMM32.DLL file not found!\\n\\n"
              "Please check your input method manager library accessibility.");
""",
    """  s_imm_module = LoadLibrary("IMM32.DLL");
  if (!s_imm_module) {
    /* IMM32 is optional on Windows CE; continue without IME support. */
    return;
  }
""",
)

# CE's coredll has no enhanced-metafile APIs. Fl_Copy_Surface is unused by
# CarCalc, so replace its EMF-based implementation with a plain memory DC.
regex_replace(
    "src/drivers/GDI/Fl_GDI_Copy_Surface_Driver.cxx",
    r"Fl_GDI_Copy_Surface_Driver::Fl_GDI_Copy_Surface_Driver\(int w, int h\).*?\n\}\n\n\nFl_GDI_Copy_Surface_Driver::~Fl_GDI_Copy_Surface_Driver\(\) \{.*?\n\}\n",
    """Fl_GDI_Copy_Surface_Driver::Fl_GDI_Copy_Surface_Driver(int w, int h) : Fl_Copy_Surface_Driver(w, h) {
  driver(Fl_Graphics_Driver::newMainGraphicsDriver());
  oldgc = (HDC)Fl_Surface_Device::surface()->driver()->gc();
  /* Windows CE has no enhanced-metafile APIs; use a plain memory DC. */
  gc = CreateCompatibleDC(NULL);
  if (gc != NULL) {
    SetTextAlign(gc, TA_BASELINE|TA_LEFT);
    SetBkMode(gc, TRANSPARENT);
  }
}

Fl_GDI_Copy_Surface_Driver::~Fl_GDI_Copy_Surface_Driver() {
  if (oldgc == (HDC)Fl_Surface_Device::surface()->driver()->gc()) oldgc = NULL;
  if (gc != NULL) DeleteDC(gc);
  Fl_Surface_Device::surface()->driver()->gc(oldgc);
  delete driver();
}
""",
)

# Disable the EMF clipboard paste branch; CE has no GetEnhMetaFileHeader or
# PlayEnhMetaFile exports.
regex_replace(
    "src/Fl_win32.cxx",
    r"\} else if \(\(h = GetClipboardData\(CF_ENHMETAFILE\)\)\) \{.*?\n      \}\n      if \(rgb \|\| image\) \{",
    "} else if (0) {}\n      if (rgb || image) {",
)
PY

cat > "$CE_BUILD_DIR/toolchain.cmake" <<EOF
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR ARM)
set(CMAKE_C_COMPILER $PREFIX-gcc)
set(CMAKE_CXX_COMPILER $PREFIX-g++)
set(CMAKE_RC_COMPILER $PREFIX-windres)
set(CMAKE_FIND_ROOT_PATH $TOOLCHAIN)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
EOF

COMMON_FLAGS="-marm -mcpu=arm920t -O2 -D_WIN32 -D_WIN32_WINNT=0x0500"
UNICODE_FLAGS="-UUNICODE -U_UNICODE -U__UNICODE -U__UNICODE__"
CFLAGS="$COMMON_FLAGS $UNICODE_FLAGS -I$SHIM -include $SHIM/errno.h"
CXXFLAGS="$CFLAGS -std=gnu++0x -include $CE_BUILD_DIR/ce-shim.h"

echo "==> Configuring FLTK for ARM920T"
cmake -S "$FLTK_SRC" -B "$FLTK_BUILD" \
    -DCMAKE_TOOLCHAIN_FILE="$CE_BUILD_DIR/toolchain.cmake" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="$CFLAGS" \
    -DCMAKE_CXX_FLAGS="$CXXFLAGS" \
    -DFLTK_BUILD_SHARED_LIBS=OFF \
    -DFLTK_BUILD_FLUID=OFF \
    -DFLTK_BUILD_TEST=OFF \
    -DFLTK_BUILD_EXAMPLES=OFF \
    -DFLTK_BUILD_FLTK_OPTIONS=OFF \
    -DFLTK_BUILD_FORMS=OFF \
    -DFLTK_BUILD_GL=OFF \
    -DFLTK_GRAPHICS_GDIPLUS=OFF \
    -DFLTK_OPTION_PRINT_SUPPORT=OFF \
    -DFLTK_USE_SYSTEM_LIBJPEG=OFF \
    -DFLTK_USE_SYSTEM_LIBPNG=OFF \
    -DFLTK_USE_SYSTEM_ZLIB=OFF >"$CE_BUILD_DIR/fltk-configure.log" 2>&1 || {
        tail -80 "$CE_BUILD_DIR/fltk-configure.log" >&2
        exit 1
    }

echo "==> Building FLTK static library"
cmake --build "$FLTK_BUILD" --target fltk --parallel "$(nproc 2>/dev/null || echo 2)" \
    >"$CE_BUILD_DIR/fltk-build.log" 2>&1 || {
        tail -120 "$CE_BUILD_DIR/fltk-build.log" >&2
        exit 1
    }
[[ -f "$FLTK_BUILD/lib/libfltk.a" ]] || { echo "error: libfltk.a not built" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Copy the application sources and downgrade them to what CeGCC 4.4 supports.
echo "==> Preparing C++03-compatible application sources"
APP_SRC="$CE_BUILD_DIR/app-src"
OBJ="$CE_BUILD_DIR/obj"
rm -rf "$APP_SRC" "$OBJ"
mkdir -p "$APP_SRC" "$OBJ"
for name in main.cpp business_layer.cpp io_layer.cpp sql_layer.cpp language.cpp \
            car_calc_ui.cxx car_calc_ui.h language.h business_layer.h io_layer.h \
            sql_layer.h globals.h; do
    cp "$REPO/$name" "$APP_SRC/$name"
done

cat > "$CE_BUILD_DIR/patch_app.py" <<'PY'
#!/usr/bin/env python3
"""Apply C++03/Windows CE compatibility patches to a copy of CarCalc sources."""
import re
import sys
from pathlib import Path

src = Path(sys.argv[1])

files = [
    "main.cpp", "business_layer.cpp", "io_layer.cpp", "sql_layer.cpp",
    "language.cpp", "car_calc_ui.cxx", "car_calc_ui.h", "language.h",
    "business_layer.h", "io_layer.h", "sql_layer.h", "globals.h",
]

for name in files:
    path = src / name
    if not path.exists():
        continue
    text = path.read_text(encoding="utf-8")

    if name == "language.cpp":
        old = '''    for (const char *directory : {"translations", "."})
    {
'''
        new = '''    const char *directory_list[] = {"translations", "."};
    for (std::size_t directory_index = 0; directory_index < 2; ++directory_index)
    {
        const char *directory = directory_list[directory_index];
'''
        assert old in text, "language.cpp directory loop not found"
        text = text.replace(old, new, 1)

        old = '''        for (const std::filesystem::directory_entry &entry :
             std::filesystem::directory_iterator(directory, error))
        {
'''
        new = '''        for (std::filesystem::directory_iterator entry_it(directory, error), entry_end;
             entry_it != entry_end; ++entry_it)
        {
            const std::filesystem::directory_entry &entry = *entry_it;
'''
        assert old in text, "language.cpp directory_iterator loop not found"
        text = text.replace(old, new, 1)

    text = text.replace("#include <filesystem>", '#include "ce-filesystem-shim.h"')
    text = re.sub(r"\bnullptr\b", "0", text)
    text = re.sub(r"\boverride\b", "", text)

    # using Alias = Type; -> typedef Type Alias;
    text = re.sub(
        r"^(\s*)using\s+([A-Za-z_]\w*)\s*=\s*(.+?);\s*$",
        lambda m: "%stypedef %s %s;" % (m.group(1), m.group(3).strip(), m.group(2)),
        text,
        flags=re.MULTILINE,
    )

    # Remaining simple range-for loops become a C++03 FOREACH macro invocation.
    def foreach(match):
        decl = match.group(1).strip()
        varspec = match.group(2).replace(" ", "")
        container = match.group(3).strip()
        if varspec[0] in "&*":
            decl += varspec[0]
            var = varspec[1:]
        else:
            var = varspec
        return "CARCALC_FOREACH(%s, %s, %s)" % (decl, var, container)

    text = re.sub(
        r"\bfor\s*\(\s*(.+?)\s+([&*]?\s*[A-Za-z_]\w*)\s+:\s+(.+?)\s*\)",
        foreach,
        text,
    )

    # GCC 4.4 does not support non-static data member initializers.
    if name == "business_layer.cpp":
        text = re.sub(r"^(\s*(?:float|bool)\s+\w+)\s*=\s*(?:0\.0000|0\.0f|false)\s*;",
                      r"\1;", text, flags=re.MULTILINE)

    if name == "car_calc_ui.h":
        text = text.replace(
            "    : Base(X, Y, W, H, L) {}",
            "    : Base(X, Y, W, H, L), last_shift_(-1), last_size_(-1) {}",
            1,
        )
        text = text.replace("  int last_shift_ = -1;", "  int last_shift_;", 1)
        text = text.replace("  int last_size_ = -1;", "  int last_size_;", 1)

    if name == "language.h":
        text = text.replace("    int size = -1;", "    int size;", 1)
        text = text.replace(
            "struct TranslationEntry\n{\n",
            "struct TranslationEntry\n{\n    TranslationEntry() : size(-1) {}\n",
            1,
        )

    text = text.replace("std::getenv(", "getenv(")

    if name == "language.cpp":
        text = text.replace("#include <algorithm>",
                            "#include <algorithm>\n#include <cstdlib>\n#include <cstring>", 1)
        text = text.replace("return std::stoi(text);",
                            'return static_cast<int>(std::strtol(text.c_str(), 0, 10));')
        text = text.replace("text.front()", "text[0]")
        text = text.replace("text.back()", "text[text.size() - 1]")
        text = re.sub(r"\bAppLanguage::(\w+)", r"\1", text)
        text = text.replace("CARCALC_FOREACH(const BuiltinEntry&, item, BUILTIN_LABELS)",
                            "CARCALC_FOREACH(const BuiltinEntry&, item, ce_array(BUILTIN_LABELS))")

    if name == "language.h":
        text = text.replace("enum class AppLanguage", "enum AppLanguage")

    if name == "car_calc_ui.cxx":
        text = text.replace("#include <algorithm>",
                            "#include <algorithm>\n#include <cstdlib>\n#include <cstring>", 1)
        text = re.sub(r"\bAppLanguage::(\w+)", r"\1", text)
        text = text.replace(
            'rows.push_back({item.y, item.y + item.h, {&item}});',
            '{\n\t\t\tCarCalcRow row;\n\t\t\trow.top = item.y;\n\t\t\trow.bottom = item.y + item.h;\n\t\t\trow.items.push_back(&item);\n\t\t\trows.push_back(row);\n\t\t}',
        )
        text = text.replace(
            '[](const CarCalcGeometry* a, const CarCalcGeometry* b) { return a->x < b->x; }',
            'carcalc_by_geometry_x',
        )
        text = text.replace(
            '[](const CarCalcRow& a, const CarCalcRow& b) { return a.top < b.top; }',
            'carcalc_by_row_top',
        )
        text = text.replace(
            '[](unsigned char c) { return static_cast<char>(std::tolower(c)); }',
            'carcalc_lower_char',
        )
        text = re.sub(
            r'\[&\]\(const std::string &a, const std::string &b\) \{ return ui_match_better\(a, b, qs\); \}',
            'UiMatchCompare(qs)',
            text,
        )
        text = text.replace(
            "struct CarCalcRow\n{\n\tint top;\n\tint bottom;\n\tstd::vector<CarCalcGeometry*> items;\n};\n",
            "struct CarCalcRow\n{\n\tint top;\n\tint bottom;\n\tstd::vector<CarCalcGeometry*> items;\n};\n\n"
            "static bool carcalc_by_geometry_x(const CarCalcGeometry* a, const CarCalcGeometry* b)\n{\n"
            "\treturn a->x < b->x;\n}\n\n"
            "static bool carcalc_by_row_top(const CarCalcRow& a, const CarCalcRow& b)\n{\n"
            "\treturn a.top < b.top;\n}\n",
            1,
        )
        text = text.replace(
            "static std::string ui_to_lower(std::string s)\n",
            "static char carcalc_lower_char(unsigned char c)\n{\n"
            "  return static_cast<char>(std::tolower(c));\n}\n\n"
            "static std::string ui_to_lower(std::string s)\n",
            1,
        )
        text = text.replace(
            "static void replace_all_text(std::string &text, const std::string &from, const std::string &to)\n",
            "struct UiMatchCompare\n{\n"
            "  explicit UiMatchCompare(const std::string &query) : query_(query) {}\n"
            "  bool operator()(const std::string &a, const std::string &b) const\n"
            "  {\n"
            "    return ui_match_better(a, b, query_);\n"
            "  }\n"
            "private:\n"
            "  std::string query_;\n"
            "};\n\n"
            "static void replace_all_text(std::string &text, const std::string &from, const std::string &to)\n",
            1,
        )

    path.write_text(text, encoding="utf-8")
PY

python3 "$CE_BUILD_DIR/patch_app.py" "$APP_SRC"

# CeGCC 0.59.1's coredll and CRT imports omit many ANSI APIs used by FLTK,
# SQLite and the standard library. These compatibility stubs let the same
# source set link for the emulator target.
cat > "$CE_BUILD_DIR/ce-support.c" <<'EOF'
/* Windows CE compatibility stubs for APIs missing from CeGCC 0.59.1. */
#include <stddef.h>

int Arc(void) { return 0; }
int AreFileApisANSI(void) { return 0; }
int CallWindowProcA(void) { return 0; }
int ChangeClipboardChain(void) { return 0; }
int ClosePrinter(void) { return 0; }
int CommandLineToArgvW(void) { return 0; }
int CopyFileA(void) { return 0; }
int CopyIcon(void) { return 0; }
int CreateDCA(void) { return 0; }
int CreateEnhMetaFileA(void) { return 0; }
int CreateFontW(void) { return 0; }
int CreatePolygonRgn(void) { return 0; }
int CreateWindowExA(void) { return 0; }
int DPtoLP(void) { return 0; }
int DocumentPropertiesA(void) { return 0; }
int DragQueryFileW(void) { return 0; }
int EnumChildWindows(void) { return 0; }
int ExtCreatePen(void) { return 0; }
int FindFirstFileA(void) { return 0; }
int FindNextFileA(void) { return 0; }
int GdiFlush(void) { return 0; }
int GetCharacterPlacementW(void) { return 0; }
int GetComputerNameA(void) { return 0; }
int GetCurrentDirectoryA(void) { return 0; }
int GetDCOrgEx(void) { return 0; }
int GetDIBits(void) { return 0; }
int GetDriveTypeW(void) { return 0; }
int GetEnhMetaFileHeader(void) { return 0; }
int GetFileAttributesA(void) { return 0; }
int GetFileSizeEx(void) { return 0; }
int GetFullPathNameA(void) { return 0; }
int GetFullPathNameW(void) { return 0; }
int GetGlyphOutlineW(void) { return 0; }
int GetKeyboardState(void) { return 0; }
int GetLocaleInfoA(void) { return 0; }
int GetLogicalDrives(void) { return 0; }
int GetModuleHandleA(void) { return 0; }
int GetObjectA(void) { return 0; }
int GetOverlappedResult(void) { return 0; }
int GetProcAddress(void) { return 0; }
int GetSystemTimeAsFileTime(void) { return 0; }
int GetTextMetricsA(void) { return 0; }
unsigned long long GetTickCount64(void) { return 0; }
int GetWindowLongA(void) { return 0; }
int GetWindowOrgEx(void) { return 0; }
int GetWindowPlacement(void) { return 0; }
int GetWorldTransform(void) { return 0; }
int HeapCompact(void) { return 0; }
int IsIconic(void) { return 0; }
int LPtoDP(void) { return 0; }
int LoadCursorA(void) { return 0; }
int LoadIconA(void) { return 0; }
int LoadLibraryA(void) { return 0; }
int LockFileEx(void) { return 0; }
int MessageBoxA(void) { return 0; }
int ModifyWorldTransform(void) { return 0; }
int MulDiv(void) { return 0; }
int OleInitialize(void) { return 0; }
int OleUninitialize(void) { return 0; }
int OpenIcon(void) { return 0; }
int OpenPrinterA(void) { return 0; }
int OutputDebugStringA(void) { return 0; }
int PeekMessageA(void) { return 0; }
int Pie(void) { return 0; }
int PolyPolygon(void) { return 0; }
int PostMessageA(void) { return 0; }
int PostThreadMessageA(void) { return 0; }
int PrintDlgA(void) { return 0; }
int RegisterClassExW(void) { return 0; }
int SHBrowseForFolderW(void) { return 0; }
int SHGetFolderPathW(void) { return 0; }
int SHGetPathFromIDListA(void) { return 0; }
int SHGetPathFromIDListW(void) { return 0; }
int SendMessageA(void) { return 0; }
int SetClipboardViewer(void) { return 0; }
int SetCurrentDirectoryA(void) { return 0; }
int SetDIBits(void) { return 0; }
int SetFilePointerEx(void) { return 0; }
int SetGraphicsMode(void) { return 0; }
int SetMapMode(void) { return 0; }
int SetStretchBltMode(void) { return 0; }
int SetViewportExtEx(void) { return 0; }
int SetWindowExtEx(void) { return 0; }
int SetWindowLongA(void) { return 0; }
int SetWindowOrgEx(void) { return 0; }
int SetWorldTransform(void) { return 0; }
int ShellExecuteA(void) { return 0; }
int StartDocA(void) { return 0; }
int SystemParametersInfoA(void) { return 0; }
int TextOutW(void) { return 0; }
int UnlockFileEx(void) { return 0; }
int UpdateColors(void) { return 0; }
int VkKeyScanA(void) { return 0; }
int VkKeyScanW(void) { return 0; }
int WaitForSingleObjectEx(void) { return 0; }
int _TrackMouseEvent(void) { return 0; }

static int carcalc_errno_value = 0;
int *_errno(void) { return &carcalc_errno_value; }

void _ftime(void *timebuf) { (void)timebuf; }

int _waccess(void) { return 0; }
int _wchdir(void) { return 0; }
int _wchmod(void) { return 0; }
long long _wexecvp(void) { return -1; }
int _wgetcwd(void) { return 0; }
int _wgetenv(void) { return 0; }
int _wmkdir(void) { return 0; }
int _wputenv(void) { return 0; }
int _wrename(void) { return 0; }
int _wrmdir(void) { return 0; }
int _wstat(void) { return 0; }
int _wsystem(void) { return 0; }
int _wunlink(void) { return 0; }
int raise(int signal) { (void)signal; return 0; }
char *setlocale(int category, const char *locale) { (void)category; (void)locale; return 0; }
char *strerror(int value) { (void)value; return "error"; }
int vsscanf(const char *text, const char *format, void *args)
{ (void)text; (void)format; (void)args; return -1; }
char *getenv(const char *name) { (void)name; return 0; }
EOF

SQLITE_DIR="$REPO/external_libraries/sqlite-3.54.1"
APP_INCLUDES="-I$SHIM -I$APP_SRC -I$FLTK_SRC -I$FLTK_BUILD -I$SQLITE_DIR"
APP_DEFINES="-D_WIN32 -D_WIN32_WINNT=0x0500"

echo "==> Compiling CarCalc objects"
for source in main.cpp business_layer.cpp io_layer.cpp sql_layer.cpp language.cpp car_calc_ui.cxx; do
    echo "    $source"
    "$PREFIX-g++" $CFLAGS $APP_DEFINES $UNICODE_FLAGS $APP_INCLUDES \
        -std=gnu++0x -include "$SHIM/errno.h" -include "$CE_BUILD_DIR/ce-shim.h" \
        -c "$APP_SRC/$source" -o "$OBJ/${source%.*}.o"
done

echo "==> Compiling bundled SQLite"
"$PREFIX-gcc" $CFLAGS $APP_DEFINES $UNICODE_FLAGS -I"$SHIM" -I"$SQLITE_DIR" \
    -include "$SHIM/errno.h" -include "$SHIM/win32_shim.h" \
    -DSQLITE_THREADSAFE=0 -DSQLITE_OMIT_LOAD_EXTENSION \
    -c "$SQLITE_DIR/sqlite3.c" -o "$OBJ/sqlite3.o"

echo "==> Compiling Windows CE compatibility stubs"
"$PREFIX-gcc" $CFLAGS -I"$SHIM" -include "$SHIM/errno.h" \
    -c "$CE_BUILD_DIR/ce-support.c" -o "$OBJ/ce-support.o"

mkdir -p "$(dirname "$OUT")"
echo "==> Linking $OUT"
"$PREFIX-g++" -marm -mcpu=arm920t -O2 -static -static-libgcc \
    -Wl,--subsystem,windows:4.20 \
    "$OBJ/main.o" "$OBJ/business_layer.o" "$OBJ/io_layer.o" "$OBJ/sql_layer.o" \
    "$OBJ/language.o" "$OBJ/car_calc_ui.o" "$OBJ/sqlite3.o" "$OBJ/ce-support.o" \
    "$FLTK_BUILD/lib/libfltk.a" \
    -lcoredll -lgx -lceshell -lcommctrl -lcommdlg -lws2 -lole32 -loleaut32 \
    -luuid -lwininet -o "$OUT"

OUT_DIR="$(dirname "$OUT")"
for db in cars.db cars_en.db cars_pl.db; do
    if [[ -f "$db" && ! -f "$OUT_DIR/$db" ]]; then
        cp "$db" "$OUT_DIR/$db"
        echo "==> Copied $db next to $OUT"
    fi
done

if [[ -d translations && ! -d "$OUT_DIR/translations" ]]; then
    cp -r translations "$OUT_DIR/translations"
    echo "==> Copied translations/ next to $OUT"
fi

if [[ -f THIRD_PARTY_LICENSES.md && "$OUT_DIR" != "$REPO" ]]; then
    mkdir -p "$OUT_DIR/licenses"
    cp -u THIRD_PARTY_LICENSES.md "$OUT_DIR/"
    cp -u licenses/* "$OUT_DIR/licenses/"
    echo "==> Copied license notices next to $OUT"
fi

echo "==> Result"
file "$OUT" || true
sha256sum "$OUT"
