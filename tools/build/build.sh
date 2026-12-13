#!/usr/bin/env bash
set -euo pipefail

# armv7 iOS 6 Linux build entry point.
#   ./build.sh                     everything: libs, app, IPA, helpers, DEB, verify
#   ./build.sh --stage libs        the Xcode static libraries
#   ./build.sh --stage app         compile and link the application
#   ./build.sh --stage package     app bundle, ldid signing, IPA, verify
#   ./build.sh --stage helpers     FuckDPID and PkgInstallD
#   ./build.sh --stage deb         app + helpers as a rootful DEB
#   ./build.sh --clean             remove generated objects and artifacts
#
# Environment overrides:
#   VG_ROOT      source tree (default: two directories above this script)
#   VG_OUT       output directory (default: VG_ROOT/build)
#   VG_SDK       iOS 6.1 SDK (default: THEOS/sdks/iPhoneOS6.1.sdk)
#   VG_LINK_SDK  thinned SDK used only for linking; prepared automatically
#   THEOS        Theos root (default: <workspace>/tools/theos)
#   JOBS         parallel compiler jobs

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="${VG_ROOT:-$HERE/../..}"
OUT="${VG_OUT:-$ROOT/build}"
THEOS="${THEOS:-$HERE/../../../../tools/theos}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 4)}"

if [ "${1:-}" = "--clean" ]; then
    rm -rf "$OUT"
    echo "removed $OUT"
    exit 0
fi

# Default SDK locations, in order: environment, Theos, the workspace sandbox
# copy used during the port.
if [ -z "${VG_SDK:-}" ]; then
    for candidate in "$THEOS/sdks/iPhoneOS6.1.sdk" \
                     "$HERE/../../../../sandbox/sdks/iPhoneOS6.1.sdk"; do
        if [ -f "$candidate/usr/lib/libSystem.B.dylib" ]; then
            VG_SDK="$candidate"
            break
        fi
    done
fi
SDK="${VG_SDK:-$THEOS/sdks/iPhoneOS6.1.sdk}"
if [ -z "${VG_LINK_SDK:-}" ] && [ -d "$HERE/../../../../sandbox/sdks6.1-link" ]; then
    VG_LINK_SDK="$HERE/../../../../sandbox/sdks6.1-link"
fi
export VG_LINK_SDK
if [ ! -f "$SDK/usr/lib/libSystem.B.dylib" ]; then
    echo "error: iOS 6.1 SDK not found at $SDK" >&2
    echo "install it under \$THEOS/sdks/iPhoneOS6.1.sdk or set VG_SDK" >&2
    echo "the public mirror used for this port: https://github.com/GrowtopiaJaw/iPhoneOS-SDK/releases/download/v1.0/iPhoneOS6.1.sdk.zip" >&2
    exit 1
fi

exec python3 "$HERE/build.py" --root "$ROOT" --out "$OUT" --sdk "$SDK" \
    --theos "$THEOS" --jobs "$JOBS" "$@"
