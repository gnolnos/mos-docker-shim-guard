#!/bin/sh
# Install docker-shim-guard into a MOS node's /boot (persistent across reboot).
# Run as root: sh install.sh
set -eu

SRC=$(cd "$(dirname "$0")" && pwd)
NAME=docker-shim-guard
VER=0.1.0
BASE=/boot/optional/plugins/$NAME
DST=$BASE/$VER

[ -d /boot/optional/plugins ] || { echo "/boot/optional/plugins missing — not a MOS node?"; exit 2; }
[ -f "$SRC/patch/docker-shim-functions.sh" ] || { echo "patch/docker-shim-functions.sh missing"; exit 2; }

mkdir -p "$DST/patch"
cp "$SRC/functions"                        "$DST/functions"
cp "$SRC/plugin.config.js"                 "$DST/plugin.config.js"
cp "$SRC/patch/docker-shim-functions.sh"   "$DST/patch/docker-shim-functions.sh"
cp "$SRC/template.json"                    "$BASE/template.json"

# /boot is vfat; strip CR in case the files came through a Windows checkout.
for f in "$DST/functions" "$DST/patch/docker-shim-functions.sh" "$DST/plugin.config.js" "$BASE/template.json"; do
  sed -i 's/\r$//' "$f" 2>/dev/null || true
done

echo "installed $NAME $VER -> $DST"
echo "running guard now:"
( . "$DST/functions"; guard_apply )
echo
echo "verify:"
V=$(ls -d /boot/optional/plugins/docker-shim/*/ 2>/dev/null | sort -V | tail -1)
echo "  docker-shim functions md5 = $(md5sum "${V}functions" | cut -c1-12)"
echo "  cron entry point          = $(grep -o 'shim_[a-z_]*' /etc/cron.d/docker-shim-sync 2>/dev/null | tail -1)"
echo "  shim routes               = $(ip route show dev shim-br0.100 2>/dev/null | wc -l) (with src: $(ip route show dev shim-br0.100 2>/dev/null | grep -c src))"
echo "A reboot keeps this: /boot persists, and mos-start sources the plugin again."
