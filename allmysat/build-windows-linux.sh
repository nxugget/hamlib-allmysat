#!/bin/bash
# Builds Hamlib for AllMySat for Desktop on Windows and Linux, from Hamlib's
# official release (ALLMYSAT.md, at the top of this repository, says why each
# change is made and how this keeps to the LGPL).
#
# Runs on Ubuntu; Windows is cross-compiled with MinGW-w64 (package
# mingw-w64, POSIX threads). Linux arm64 is built on an arm64 machine.
#
# Usage: allmysat/build-windows-linux.sh <win-x64 | linux-x64 | linux-arm64>
# Output: allmysat/out/<target>/: the library and COPYING.LIB.
set -euo pipefail

TARGET="${1:?win-x64, linux-x64 or linux-arm64}"
VERSION="4.7.2"
SHA256="ae1fcf2dbc80ea0786ea8f047b09399c3f7737d1930442f61a031708ed33e88f"

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/out/$TARGET"
WORK="${HAMLIB_WORK:-${TMPDIR:-/tmp}/allmysat-hamlib-$TARGET}"
TARBALL="$WORK/hamlib-$VERSION.tar.gz"

case "$TARGET" in
    win-x64)
        HOST=x86_64-w64-mingw32
        # The POSIX threads flavour: Hamlib uses pthreads.
        CC="$HOST-gcc-posix"
        STRIP="$HOST-strip"
        HOST_ARGS=(--host="$HOST")
        ;;
    linux-x64 | linux-arm64)
        CC=gcc
        STRIP=strip
        HOST_ARGS=()
        ;;
    *)
        echo "Unknown target $TARGET" >&2
        exit 1
        ;;
esac

mkdir -p "$WORK"
if [ ! -f "$TARBALL" ]; then
    curl -sSL -o "$TARBALL" "https://github.com/Hamlib/Hamlib/releases/download/$VERSION/hamlib-$VERSION.tar.gz"
fi
echo "$SHA256  $TARBALL" | sha256sum -c -

BUILD="$WORK/hamlib-$VERSION"
rm -rf "$BUILD"
tar xzf "$TARBALL" -C "$WORK"

# 1. The GPL 3 clock taken from flrig, replaced by our LGPL one.
cp "$HERE/patches/precise_time.c" "$BUILD/lib/precise_time.c"
# 2. The rigctld password code (security/, two files under the GPL 2) is no
#    longer linked into the library: only rigctld uses it.
for makefile in "$BUILD/src/Makefile.am" "$BUILD/src/Makefile.in"; do
    sed -i 's| \$(top_builddir)/security/libsecurity.la||g' "$makefile"
done
for makefile in "$BUILD/Makefile.am" "$BUILD/Makefile.in"; do
    sed -i 's|^SUBDIRS = macros include lib security|SUBDIRS = macros include lib|' "$makefile"
done
grep -q "libsecurity" "$BUILD/src/Makefile.in" && { echo "security still linked" >&2; exit 1; }

(
    cd "$BUILD"
    # GCC's runtime linked in, so it needn't ship beside the library.
    CC="$CC" CFLAGS="-O2 -g0" LDFLAGS="-static-libgcc" \
    ./configure "${HOST_ARGS[@]}" \
        --enable-shared --disable-static \
        --without-libusb --without-readline --without-indi \
        --without-cxx-binding --disable-html-matrix --disable-winradio \
        --disable-parallel --enable-silent-rules >"$WORK/configure.log" 2>&1 \
        || { tail -40 "$WORK/configure.log"; exit 1; }
    make -C src -j"$(nproc)" >"$WORK/make.log" 2>&1 || { tail -60 "$WORK/make.log"; exit 1; }
)

# Nothing under the GPL alone in the library.
"$HERE/check-licenses.sh" "$BUILD"

rm -rf "$OUT"
mkdir -p "$OUT"
if [ "$TARGET" = win-x64 ]; then
    cp "$BUILD/src/.libs/libhamlib-4.dll" "$OUT/"
    "$STRIP" "$OUT/libhamlib-4.dll"
    # MinGW's thread library, which it needs beside it (MIT and ZPL).
    cp "$("$CC" -print-file-name=libwinpthread-1.dll)" "$OUT/" 2>/dev/null \
        || cp "/usr/$HOST/lib/libwinpthread-1.dll" "$OUT/"
else
    cp "$(find "$BUILD/src/.libs" -name 'libhamlib.so.4.*' -type f | head -1)" "$OUT/libhamlib.so.4"
    "$STRIP" --strip-unneeded "$OUT/libhamlib.so.4"
fi
cp "$BUILD/COPYING.LIB" "$OUT/COPYING.LIB"
echo "Built $TARGET in $OUT:"
ls -la "$OUT"
