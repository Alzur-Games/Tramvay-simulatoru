#!/usr/bin/env bash
# itch.io-ya saytdakı quraşdırıla bilən faylları göndərir (portativ qovluq yox):
#   windows, windows-lite  -> Setup.exe (GitHub Actions-un release-ə əlavə etdiyi fayllar)
#   linux, linux-lite      -> .tar.gz (içində install.sh)
# butler tək faylı olduğu kimi göndərir: səhifədən endirən adam zip yox, faylın özünü alır.
# Əvvəlcə GitHub release yaradılmalı və Setup.exe-lər ora əlavə olunmalıdır.
#   bash packaging/itch_push.sh            göndər
#   bash packaging/itch_push.sh --dry-run  yalnız yoxla, heç nə göndərmə
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="${VER:-$(sed -n 's/^pkgver=//p' "$ROOT/packaging/linux/PKGBUILD")}"
GAME="alzur-games/trolley-problem-simulator"
REPO="Alzur-Games/Tramvay-simulatoru"
DIR="$ROOT/builds/itch-yukle"
DRY=""; [ "${1:-}" = "--dry-run" ] && DRY="--dry-run"
mkdir -p "$DIR"
N="TramvayProblemi-v$VER"
FILES=("$N-windows-setup.exe" "$N-windows-yungul-setup.exe" "$N-linux-x86_64.tar.gz" "$N-linux-x86_64-yungul.tar.gz")
CHANNELS=(windows windows-lite linux linux-lite)

INFO="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/v$VER")"
for f in "${FILES[@]}"; do
  sum="$(printf '%s' "$INFO" | python3 -c 'import json,sys
for a in json.load(sys.stdin)["assets"]:
    if a["name"] == sys.argv[1]: print((a.get("digest") or "").replace("sha256:", ""))' "$f")"
  if [ -z "$sum" ]; then echo "XƏTA: $f hələ v$VER release-də yoxdur (Setup.exe üçün GitHub Actions-u gözlə)."; exit 1; fi
  if ! echo "$sum  $DIR/$f" | sha256sum -c --status 2>/dev/null; then
    echo "Endirilir: $f"
    curl -fL --retry 5 -o "$DIR/$f" "https://github.com/$REPO/releases/download/v$VER/$f"
    echo "$sum  $DIR/$f" | sha256sum -c --status || { echo "XƏTA: $f zədələnib, yenidən işə sal."; exit 1; }
  fi
  echo "Hazırdır: $f"
done
for i in 0 1 2 3; do
  butler push $DRY "$DIR/${FILES[$i]}" "$GAME:${CHANNELS[$i]}" --userversion "$VER"
done
[ -n "$DRY" ] || butler status "$GAME"
