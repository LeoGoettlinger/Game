#!/bin/bash
# Erstellt ein .deb-Paket aus dem exportierten Godot-Linux-Binary.
# Aufruf: ./build_deb.sh <version> <pfad-zum-binary> <icon-png> <out-dir>
set -euo pipefail

VERSION="${1:?Version fehlt (z.B. 1.0.0)}"
SRC="${2:?Pfad zum exportierten Binary fehlt}"
ICON="${3:?Pfad zum Icon (512x512 png) fehlt}"
OUT_DIR="${4:-build/deb}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PKG="$OUT_DIR/chronodeck_${VERSION}_amd64"
rm -rf "$PKG"
mkdir -p "$PKG/DEBIAN" "$PKG/usr/games" "$PKG/usr/share/applications" "$PKG/usr/share/icons/hicolor/512x512/apps" "$PKG/usr/share/doc/chronodeck"

install -m755 "$SRC" "$PKG/usr/games/chronodeck"
install -m644 "$ICON" "$PKG/usr/share/icons/hicolor/512x512/apps/chronodeck.png"
install -m644 "$HERE/chronodeck-games.desktop" "$PKG/usr/share/applications/chronodeck.desktop"
install -m644 "$HERE/../../../LICENSE" "$PKG/usr/share/doc/chronodeck/copyright"

cat > "$PKG/DEBIAN/control" << CTRL
Package: chronodeck
Version: ${VERSION}
Section: games
Priority: optional
Architecture: amd64
Depends: libx11-6, libgl1, libegl1, libxcursor1, libxi6, libxrandr2, libxinerama1, libxext6, libxkbcommon0, libasound2, libpulse0, libfontconfig1, libfreetype6
Recommends: mesa-utils
Maintainer: Leo Goettlinger <noreply@chronodeck.game>
Homepage: https://github.com/LeoGoettlinger/Game
Description: ChronoDeck — roguelike deckbuilder about time
 ChronoDeck ist ein roguelike Deckbau-Kartenspiel über Zeit, Reue und den
 Preis des Neuanfangs. Baue dein Deck, meistere deinen Fluch, spule die
 Zeit zurück und breche den Kreislauf.
CTRL

cat > "$PKG/DEBIAN/postinst" << 'POST'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
POST
chmod 755 "$PKG/DEBIAN/postinst"

mkdir -p "$OUT_DIR"
dpkg-deb --build --root-owner-group "$PKG" "$OUT_DIR/chronodeck_${VERSION}_amd64.deb"
echo "DEB erstellt: $OUT_DIR/chronodeck_${VERSION}_amd64.deb"
