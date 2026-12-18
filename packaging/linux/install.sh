#!/usr/bin/env bash
# Tramvay Problemi — Linux quraşdırıcı (root lazım deyil).
# Oyunu ~/.local/share/tramvay-problemi qovluğuna köçürür,
# tətbiqlər menyusuna qısayol və ikon əlavə edir.
#   ./install.sh              quraşdır
#   ./install.sh --uninstall  sil
set -euo pipefail

APP_ID="tramvay-problemi"
NAME="Tramvay Problemi"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
DEST="$DATA/$APP_ID"
BIN="$HOME/.local/bin"
DESKTOP="$DATA/applications/$APP_ID.desktop"
SIZES="16 32 48 64 128 256 512"

refresh() {
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q "$DATA/applications" || true
  command -v gtk-update-icon-cache  >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$DATA/icons/hicolor" || true
  command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 >/dev/null 2>&1 || true
  command -v kbuildsycoca5 >/dev/null 2>&1 && kbuildsycoca5 >/dev/null 2>&1 || true
}

uninstall() {
  rm -rf "$DEST"
  rm -f "$BIN/$APP_ID" "$DESKTOP"
  for s in $SIZES; do rm -f "$DATA/icons/hicolor/${s}x${s}/apps/$APP_ID.png"; done
  refresh
  echo "$NAME silindi. (Ayarlar qalır: ~/.local/share/godot/app_userdata/$NAME)"
}

if [ "${1:-}" = "--uninstall" ]; then uninstall; exit 0; fi

echo "$NAME quraşdırılır → $DEST"
mkdir -p "$DEST" "$BIN" "$DATA/applications"
install -m 755 "$SRC/TramvayProblemi.x86_64" "$DEST/TramvayProblemi.x86_64"
install -m 755 "$SRC/install.sh" "$DEST/uninstall.sh"
for s in $SIZES; do
  mkdir -p "$DATA/icons/hicolor/${s}x${s}/apps"
  install -m 644 "$SRC/icons/${s}.png" "$DATA/icons/hicolor/${s}x${s}/apps/$APP_ID.png"
done
ln -sf "$DEST/TramvayProblemi.x86_64" "$BIN/$APP_ID"

cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=$NAME
GenericName=Trolley Problem Simulator
Comment=Tramvay simulyatoru — 3D etik seçim oyunu
Exec="$DEST/TramvayProblemi.x86_64"
Path=$DEST
Icon=$APP_ID
Terminal=false
Categories=Game;Simulation;
Keywords=tramvay;trolley;simulator;
EOF
chmod 644 "$DESKTOP"
refresh

echo "Hazırdır. Oyunu tətbiqlər menyusundan \"$NAME\" kimi aça bilərsiniz."
echo "Silmək üçün: $DEST/uninstall.sh --uninstall"
