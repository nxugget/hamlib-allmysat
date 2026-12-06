#!/bin/bash
# Builds Hamlib for AllMySat for Desktop on macOS: Hamlib.xcframework, from
# Hamlib's official release (ALLMYSAT.md, at the top of this repository, says
# why each change is made and how this keeps to the LGPL).
#
# Universal (Apple silicon and Intel), macOS 15, a dynamic framework that
# lives on its own in the app (Contents/Frameworks), so it can be replaced as
# the LGPL asks. Needs only Xcode's command line tools: the release tarball
# carries its own configure script.
#
# Usage: allmysat/build-macos.sh
# Output: allmysat/out/macos/: Hamlib.xcframework, and the source tarball
#         with the changes.
set -euo pipefail

VERSION="4.7.2"
SHA256="ae1fcf2dbc80ea0786ea8f047b09399c3f7737d1930442f61a031708ed33e88f"
MIN_MACOS="15.0"
ARCHS=(arm64 x86_64)

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${HAMLIB_WORK:-${TMPDIR:-/tmp}/allmysat-hamlib}"
TARBALL="$WORK/hamlib-$VERSION.tar.gz"
OUT="$HERE/out/macos"
OUTPUT="$OUT/Hamlib.xcframework"

mkdir -p "$WORK"
if [ ! -f "$TARBALL" ]; then
    curl -sSL -o "$TARBALL" "https://github.com/Hamlib/Hamlib/releases/download/$VERSION/hamlib-$VERSION.tar.gz"
fi
echo "$SHA256  $TARBALL" | shasum -a 256 -c -

# The source as AllMySat ships it: the release with the changes of ALLMYSAT.md.
SOURCE="$WORK/source/hamlib-$VERSION"
rm -rf "$WORK/source"
mkdir -p "$WORK/source"
tar xzf "$TARBALL" -C "$WORK/source"
apply_changes() {
    local dir="$1"
    # 1. The GPL 3 clock taken from flrig, replaced by our LGPL one.
    cp "$HERE/patches/precise_time.c" "$dir/lib/precise_time.c"
    # 2. The rigctld password code (security/, two files under the GPL 2) is
    #    no longer linked into the library: only rigctld uses it.
    for makefile in "$dir/src/Makefile.am" "$dir/src/Makefile.in"; do
        sed -i '' 's| \$(top_builddir)/security/libsecurity.la||g' "$makefile"
    done
    for makefile in "$dir/Makefile.am" "$dir/Makefile.in"; do
        sed -i '' 's|^SUBDIRS = macros include lib security|SUBDIRS = macros include lib|' "$makefile"
    done
}
apply_changes "$SOURCE"
grep -q "libsecurity" "$SOURCE/src/Makefile.in" && { echo "security still linked"; exit 1; }

# The patched source, as published for the LGPL (ALLMYSAT.md).
mkdir -p "$OUT"
tar czf "$OUT/hamlib-$VERSION-allmysat.tar.gz" -C "$WORK/source" "hamlib-$VERSION"

SDK="$(xcrun --sdk macosx --show-sdk-path)"
LIBS=()
for arch in "${ARCHS[@]}"; do
    build="$WORK/build-$arch"
    rm -rf "$build"
    cp -R "$SOURCE" "$build"
    host="$([ "$arch" = arm64 ] && echo aarch64-apple-darwin || echo x86_64-apple-darwin)"
    (
        cd "$build"
        CC="$(xcrun -f clang)" \
        CXX="$(xcrun -f clang++)" \
        CFLAGS="-arch $arch -isysroot $SDK -mmacosx-version-min=$MIN_MACOS -O2 -g0" \
        CXXFLAGS="-arch $arch -isysroot $SDK -mmacosx-version-min=$MIN_MACOS -O2 -g0" \
        LDFLAGS="-arch $arch -isysroot $SDK -mmacosx-version-min=$MIN_MACOS" \
        ./configure --host="$host" --build="$(uname -m)-apple-darwin" \
            --enable-shared --disable-static \
            --without-libusb --without-readline --without-indi \
            --without-cxx-binding --disable-html-matrix --disable-winradio \
            --disable-parallel --enable-silent-rules >"$build/configure.log"
        make -C src -j"$(sysctl -n hw.ncpu)" >"$build/make.log" 2>&1 || { tail -40 "$build/make.log"; exit 1; }
    )
    lib="$(find "$build/src/.libs" -name 'libhamlib.*.dylib' -type f | head -1)"
    LIBS+=("$lib")
done

# Nothing under the GPL may end up in the library: every source file compiled
# into it must carry the LGPL (or no notice, the library's LICENSE then
# applies), never the GPL alone.
"$HERE/check-licenses.sh" "$WORK/build-arm64"

# Hamlib.framework: the universal library, its C headers, a module map so
# Swift can `import Hamlib`.
FRAMEWORK="$WORK/Hamlib.framework"
rm -rf "$FRAMEWORK"
mkdir -p "$FRAMEWORK/Versions/A/Headers" "$FRAMEWORK/Versions/A/Modules" "$FRAMEWORK/Versions/A/Resources"
lipo -create "${LIBS[@]}" -output "$FRAMEWORK/Versions/A/Hamlib"
install_name_tool -id "@rpath/Hamlib.framework/Versions/A/Hamlib" "$FRAMEWORK/Versions/A/Hamlib"
strip -x "$FRAMEWORK/Versions/A/Hamlib"

HEADERS=(rig.h rig_dll.h riglist.h rig_state.h port.h multicast.h rotator.h rotlist.h rot_state.h amplifier.h amplist.h amp_state.h)
for header in "${HEADERS[@]}"; do
    # Inside a framework, <hamlib/x.h> is <Hamlib/x.h>.
    sed 's|#include <hamlib/|#include <Hamlib/|g' "$SOURCE/include/hamlib/$header" >"$FRAMEWORK/Versions/A/Headers/$header"
done
{
    echo "framework module Hamlib {"
    for header in "${HEADERS[@]}"; do echo "    header \"$header\""; done
    echo "    export *"
    echo "}"
} >"$FRAMEWORK/Versions/A/Modules/module.modulemap"
cp "$SOURCE/COPYING.LIB" "$FRAMEWORK/Versions/A/Resources/COPYING.LIB"
cp "$SOURCE/LICENSE" "$FRAMEWORK/Versions/A/Resources/LICENSE"
cat >"$FRAMEWORK/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Hamlib</string>
    <key>CFBundleIdentifier</key>
    <string>org.hamlib.Hamlib</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Hamlib</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_MACOS</string>
    <key>NSHumanReadableCopyright</key>
    <string>Hamlib, the Ham Radio Control Libraries, by The Hamlib Group. GNU Lesser General Public License 2.1 or later.</string>
</dict>
</plist>
PLIST
(
    cd "$FRAMEWORK/Versions"
    ln -s A Current
    cd ..
    for item in Hamlib Headers Modules Resources; do ln -s "Versions/Current/$item" "$item"; done
)

rm -rf "$OUTPUT"
xcodebuild -create-xcframework -framework "$FRAMEWORK" -output "$OUTPUT" >/dev/null
echo "Built $OUTPUT ($(lipo -archs "$FRAMEWORK/Versions/A/Hamlib"))"
