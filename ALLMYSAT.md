# Hamlib in AllMySat for Desktop

AllMySat for Desktop, on macOS, Windows and Linux, controls radios (CAT) and
antenna rotators with Hamlib. This repository is the Hamlib it uses:
Hamlib's own history, with AllMySat's changes as a few commits on top of each
release it ships. Hamlib is free software under the GNU LGPL 2.1 or later
(`COPYING.LIB`). It is published here so that anyone can study, change and
rebuild the library the app uses, as the LGPL asks. AllMySat itself is a
separate program that loads Hamlib as a library you may replace.

Upstream Hamlib: https://hamlib.github.io and https://github.com/Hamlib/Hamlib

## Branches

- `allmysat-4.7.2`: Hamlib 4.7.2 (tag `4.7.2`) with AllMySat's changes.
- `master`: Hamlib's own, unchanged.

A newer Hamlib gets its own branch, the same changes on top of its tag.

## AllMySat's changes

Each is one commit on the branch, so `git log 4.7.2..allmysat-4.7.2` lists
them all:

1. `lib/precise_time.c` (GPL 3, taken from flrig) is replaced by an LGPL file
   giving the same `monotonic_seconds()`.
2. `security/` (`aes.c`, `sha256.c`, GPL 2) is left out of the library: it
   only serves rigctld's password.
3. This file and `allmysat/`: the build scripts and the licence check.

Only the library is built, none of Hamlib's programs (rigctl, rigctld,
rotctl…). Also built without libusb, readline, INDI, the C++ binding,
WinRadio and the parallel port.

## Building the library

The same way on each system: from the official release tarball of the same
version (SHA-256 checked), with the changes above and the same options, then
`allmysat/check-licenses.sh` checks that no file under the GPL alone is
compiled in. The library ships as a separate file beside the app, with
`COPYING.LIB`, and can be replaced.

| System | Script | Built with | Library |
|---|---|---|---|
| macOS 15 and later (Apple silicon, Intel) | `allmysat/build-macos.sh` | Xcode's command line tools | `Hamlib.xcframework` |
| Windows (x64) | `allmysat/build-windows-linux.sh win-x64` | MinGW-w64 on Ubuntu | `libhamlib-4.dll`, with `libwinpthread-1.dll` |
| Linux (x64, arm64) | `allmysat/build-windows-linux.sh linux-x64` or `linux-arm64` | gcc on Ubuntu 22.04 | `libhamlib.so.4` |

The result is in `allmysat/out/<system>/`.
