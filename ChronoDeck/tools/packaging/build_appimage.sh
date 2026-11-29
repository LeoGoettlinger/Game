#!/bin/bash
# Erstellt ein AppImage aus dem exportierten Godot-Linux-Binary.
# Aufruf: ./build_appimage.sh <pfad-zum-binary> <icon-png> <appimagetool> <out-datei>
set -euo pipefail

SRC="${1:?Pfad zum exportierten Binary fehlt}"
ICON="${2:?Pfad zum Icon fehlt}"
APPIMAGETOOL="${3:?Pfad zu appimagetool fehlt}"
OUT="${4:-build/linux/ChronoDeck-x86_64.AppImage}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BUILD_ROOT="$(mktemp -d)"
APPDIR="$BUILD_ROOT/ChronoDeck.AppDir"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/512x512/apps"

install -m755 "$SRC" "$APPDIR/usr/bin/chronodeck"
install -m644 "$ICON" "$APPDIR/usr/share/icons/hicolor/512x512/apps/chronodeck.png"
install -m644 "$HERE/chronodeck.desktop" "$APPDIR/usr/share/applications/chronodeck.desktop"
# AppImage-Konventionen: .desktop und Icon im AppDir-Root
install -m644 "$HERE/chronodeck.desktop" "$APPDIR/chronodeck.desktop"
install -m644 "$ICON" "$APPDIR/chronodeck.png"

cat > "$APPDIR/AppRun" << 'RUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/lib:${LD_LIBRARY_PATH:-}"
exec "$HERE/usr/bin/chronodeck" "$@"
RUN
chmod 755 "$APPDIR/AppRun"

mkdir -p "$(dirname "$OUT")"
APPIMAGE_EXTRACT_AND_RUN=1 "$APPIMAGETOOL" --no-appstream "$APPDIR" "$OUT"
chmod 755 "$OUT"
rm -rf "$BUILD_ROOT"
echo "AppImage erstellt: $OUT"
