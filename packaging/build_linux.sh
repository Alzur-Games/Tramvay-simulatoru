#!/usr/bin/env bash
# Linux paketlərini yığır: .deb, .pkg.tar.zst (Arch) və install.sh-li .tar.gz,
# həmçinin portativ Windows .zip. Əvvəlcə Godot ilə export edin (builds/linux, builds/windows).
set -euo pipefail
VER="${VER:-1.3.1}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/packaging"
B="$ROOT/builds"
OUT="$B/release"
W="$B/pkg"
APP=tramvay-problemi
BINF="$B/linux/TramvayProblemi.x86_64"
rm -rf "$W"; mkdir -p "$W" "$OUT"

# --- ikonlar ---
mkdir -p "$W/icons"
for s in 16 32 48 64 128 256 512; do
  ffmpeg -loglevel error -y -i "$ROOT/trolley-simulator/icon.png" -vf "scale=$s:$s:flags=lanczos" "$W/icons/$s.png"
done

# --- 1) tar.gz + install.sh ---
T="TramvayProblemi-v$VER-linux-x86_64"
mkdir -p "$W/tgz/$T"
cp "$BINF" "$W/tgz/$T/"; chmod 755 "$W/tgz/$T/TramvayProblemi.x86_64"
cp "$PKG/linux/install.sh" "$W/tgz/$T/"; chmod 755 "$W/tgz/$T/install.sh"
cp -r "$W/icons" "$W/tgz/$T/icons"
cp "$ROOT/LICENSE" "$W/tgz/$T/"
cat > "$W/tgz/$T/OXU.txt" <<'EOF'
Tramvay Problemi — Linux

Quraşdırmaq:   terminalda bu qovluqda  ./install.sh
               (sonra oyun tətbiqlər menyusunda görünür)
Silmək:        ~/.local/share/tramvay-problemi/uninstall.sh --uninstall
Quraşdırmadan: ./TramvayProblemi.x86_64

Ubuntu/Mint/Debian üçün .deb, Arch/CachyOS üçün .pkg.tar.zst paketi də var:
https://github.com/Alzur-Games/Tramvay-simulatoru/releases
EOF
tar -C "$W/tgz" -czf "$OUT/$T.tar.gz" "$T"
echo "tar.gz ok"

# --- 2) .deb ---
D="$W/deb"
mkdir -p "$D/DEBIAN" "$D/opt/$APP" "$D/usr/bin" "$D/usr/share/applications" "$D/usr/share/doc/$APP"
cp "$BINF" "$D/opt/$APP/"; chmod 755 "$D/opt/$APP/TramvayProblemi.x86_64"
ln -s "/opt/$APP/TramvayProblemi.x86_64" "$D/usr/bin/$APP"
install -m644 "$PKG/linux/$APP.desktop" "$D/usr/share/applications/"
for s in 16 32 48 64 128 256 512; do
  install -Dm644 "$W/icons/$s.png" "$D/usr/share/icons/hicolor/${s}x${s}/apps/$APP.png"
done
install -m644 "$ROOT/LICENSE" "$D/usr/share/doc/$APP/copyright"
SIZE=$(du -sk --exclude=DEBIAN "$D" | cut -f1)
cat > "$D/DEBIAN/control" <<EOF
Package: $APP
Version: $VER
Section: games
Priority: optional
Architecture: amd64
Depends: libvulkan1
Recommends: libasound2t64 | libasound2, libpulse0
Installed-Size: $SIZE
Maintainer: Alzur-Games <alzur-games@users.noreply.github.com>
Homepage: https://alzur-games.github.io/Tramvay-simulatoru/
Description: Tramvay Problemi - 3D tramvay problemi simulyatoru
 Trolley problem simulator: idarəsiz tramvay 5 nəfərə doğru gedir,
 qərarı sən verirsən. 4 ssenari, 3 vaxt, iki Sİ hakimi.
EOF
chmod -R u+rwX,go+rX,go-w "$D"
( cd "$D/DEBIAN" && tar --owner=0 --group=0 --numeric-owner -czf "$W/control.tar.gz" ./control )
( cd "$D" && tar --owner=0 --group=0 --numeric-owner --exclude=./DEBIAN -cf - ./opt ./usr | xz -T0 -6 > "$W/data.tar.xz" )
echo "2.0" > "$W/debian-binary"
rm -f "$OUT/${APP}_${VER}_amd64.deb"
( cd "$W" && ar rc "$OUT/${APP}_${VER}_amd64.deb" debian-binary control.tar.gz data.tar.xz )
echo "deb ok"

# --- 3) Arch paketi ---
A="$W/arch"
mkdir -p "$A/stage"
cp "$PKG/linux/PKGBUILD" "$A/"
sed -i "s/^pkgver=.*/pkgver=$VER/" "$A/PKGBUILD"
cp "$BINF" "$A/stage/"
cp "$PKG/linux/$APP.desktop" "$A/stage/"
cp -r "$W/icons" "$A/stage/icons"
cp "$ROOT/LICENSE" "$A/stage/"
( cd "$A" && PKGDEST="$OUT" makepkg -f --nodeps --noconfirm >/dev/null )
echo "arch ok"

# --- 4) Windows portativ zip (exe + pck) ---
Z="TramvayProblemi-v$VER-windows-x86_64"
rm -rf "$W/zip"; mkdir -p "$W/zip/$Z"
cp "$B/windows/TramvayProblemi.exe" "$B/windows/TramvayProblemi.pck" "$ROOT/LICENSE" "$W/zip/$Z/"
rm -f "$OUT/$Z.zip"
( cd "$W/zip" && bsdtar --format zip -cf "$OUT/$Z.zip" "$Z" )
echo "zip ok"

# --- 5) Yüngül versiya (Uyğunluq/OpenGL; daxili və ya zəif videokartlar üçün) ---
# builds/linux-lite və builds/windows-lite (export preset-lər: "Linux Yüngül", "Windows Yüngül")
if [ -f "$B/linux-lite/TramvayProblemi.x86_64" ]; then
  TL="TramvayProblemi-v$VER-linux-x86_64-yungul"
  mkdir -p "$W/tgzl/$TL"
  cp "$B/linux-lite/TramvayProblemi.x86_64" "$W/tgzl/$TL/"; chmod 755 "$W/tgzl/$TL/TramvayProblemi.x86_64"
  cp "$PKG/linux/install.sh" "$W/tgzl/$TL/"; chmod 755 "$W/tgzl/$TL/install.sh"
  cp -r "$W/icons" "$W/tgzl/$TL/icons"
  cp "$ROOT/LICENSE" "$W/tgzl/$TL/"
  sed 's/^Tramvay Problemi — Linux$/Tramvay Problemi (Yüngül versiya) — Linux\nDaxili (inteqrasiya olunmuş) və ya zəif videokartlar üçündür./' "$W/tgz/$T/OXU.txt" > "$W/tgzl/$TL/OXU.txt"
  tar -C "$W/tgzl" -czf "$OUT/$TL.tar.gz" "$TL"
  echo "lite tar.gz ok"
fi
if [ -f "$B/windows-lite/TramvayProblemi.exe" ]; then
  ZL="TramvayProblemi-v$VER-windows-x86_64-yungul"
  rm -rf "$W/zipl"; mkdir -p "$W/zipl/$ZL"
  cp "$B/windows-lite/TramvayProblemi.exe" "$B/windows-lite/TramvayProblemi.pck" "$ROOT/LICENSE" "$W/zipl/$ZL/"
  rm -f "$OUT/$ZL.zip"
  ( cd "$W/zipl" && bsdtar --format zip -cf "$OUT/$ZL.zip" "$ZL" )
  echo "lite zip ok"
fi

# --- itch.io üçün (.itch.toml: itch tətbiqi hansı faylı işə salacağını bilsin) ---
for d in "$W"/tgz/* "$W"/tgzl/*; do [ -d "$d" ] && printf '[[actions]]\nname = "play"\npath = "TramvayProblemi.x86_64"\n' > "$d/.itch.toml"; done
for d in "$W"/zip/* "$W"/zipl/*; do [ -d "$d" ] && printf '[[actions]]\nname = "play"\npath = "TramvayProblemi.exe"\n' > "$d/.itch.toml"; done
ls -la "$OUT"
echo DONE
