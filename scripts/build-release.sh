#!/bin/bash
# Build the release app, signed when there is an identity. Same script on a
# laptop and in CI, where w0ts/mac-app-kit calls it and then notarizes the app
# and makes the .dmg and .zip (mac-app.json).
#
#   VERSION            the app's version (default: the one in project.yml)
#   DEVELOPER_ID_APP   e.g. "Developer ID Application: Acme Oy (ABCDE12345)"
#                      unset → ad-hoc signing, fine for a local test build
#   DEVELOPMENT_TEAM   10-char Team ID (defaults to the one in project.yml)
#   CODESIGN_KEYCHAIN  keychain holding that identity (default: any)
#   JOBS               parallel build jobs
#
# Output: dist-app/MyWidgets.app, licences/ (what goes beside it)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUILD_DIR="$ROOT/.build"
APP="$ROOT/dist-app/MyWidgets.app"

# ── Sign mode ─────────────────────────────────────────────────────────────────
# Without a Developer ID we still produce a runnable .app (ad-hoc signed), so
# contributors can build and test without any Apple credentials.
if [ -n "${DEVELOPER_ID_APP:-}" ]; then
    echo "==> sign mode: Developer ID"
    SIGN_ARGS=(CODE_SIGN_IDENTITY="$DEVELOPER_ID_APP" CODE_SIGN_STYLE=Manual)
    [ -z "${CODESIGN_KEYCHAIN:-}" ] || SIGN_ARGS+=("OTHER_CODE_SIGN_FLAGS=--timestamp --keychain $CODESIGN_KEYCHAIN")
else
    echo "==> sign mode: ad-hoc (set DEVELOPER_ID_APP for a distributable build)"
    SIGN_ARGS=(CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO)
fi

[ -z "${DEVELOPMENT_TEAM:-}" ] || SIGN_ARGS+=(DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM")
[ -z "${VERSION:-}" ] || SIGN_ARGS+=(MARKETING_VERSION="$VERSION")

# ── Build (Release) ───────────────────────────────────────────────────────────
# Release, not Debug: Debug widget extensions use a preview-dylib shim that
# WidgetKit won't reload outside Xcode, so a placed widget keeps stale code.
echo "==> configuring"
bash scripts/configure.sh

echo "==> building (Release)"
rm -rf "$BUILD_DIR" dist-app licences
mkdir -p dist-app licences/Licences
xcodebuild -project MyWidgets.xcodeproj -scheme MyWidgets ${JOBS:+-jobs "$JOBS"} -quiet \
    -destination "generic/platform=macOS" -configuration Release \
    -derivedDataPath "$BUILD_DIR" "${SIGN_ARGS[@]}" build
ditto "$BUILD_DIR/Build/Products/Release/MyWidgets.app" "$APP"
cp LICENSE "licences/Licences/My Widgets.txt"
cp data/TIDE-DATA-NOTICE.txt "licences/Licences/Tide data.txt"
echo "    built $APP"

# xcodebuild signs the embedded widget extension inside-out for us; verify that
# rather than re-signing by hand, which is easy to get wrong for a bundle with
# an .appex inside.
if [ -n "${DEVELOPER_ID_APP:-}" ]; then
    echo "==> verifying signature"
    codesign --verify --deep --strict --verbose=2 "$APP"
fi
