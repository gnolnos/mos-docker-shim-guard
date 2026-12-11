#!/bin/bash
# Test the guard's decision logic without touching /boot. Writes only in /tmp.
set -u
G=/tmp/guardtest/guard
STOCK=/tmp/guardtest/stock/functions
PATCHED=$G/patch/docker-shim-functions.sh
UNKNOWN=/tmp/guardtest/unknown/functions
REAL=$(ls -d /boot/optional/plugins/docker-shim/*/ | sort -V | tail -1)functions

echo "vendored md5   = $(md5sum "$PATCHED" | cut -c1-12)"
echo "installed md5  = $(md5sum "$REAL" | cut -c1-12)"
echo "stock md5      = $(md5sum "$STOCK" | cut -c1-12)"
echo "unknown md5    = $(md5sum "$UNKNOWN" | cut -c1-12)"

. "$G/functions"

probe() { if needs_patch "$1"; then echo "  $2 -> PATCH (0)"; else echo "  $2 -> skip  (1)"; fi; }
echo "--- decision matrix ---"
probe "$STOCK"   "stock 0.0.2"
probe "$PATCHED" "vendored patched"
probe "$UNKNOWN" "unknown upstream attempt"
probe "$REAL"    "installed on this node"

echo "--- guard_apply against a fake plugin dir (shim_ensure stubbed) ---"
rm -rf /tmp/guardtest/fake && mkdir -p /tmp/guardtest/fake
cp "$STOCK" /tmp/guardtest/fake/functions
shim_dir() { echo /tmp/guardtest/fake; }
shim_ensure() { echo "  (shim_ensure stub called)"; }
guard_apply
echo "  fake md5 after = $(md5sum /tmp/guardtest/fake/functions | cut -c1-12)"
echo "  backups = $(ls /tmp/guardtest/fake/ | grep -c guard-bak)"

echo "--- real node untouched? ---"
echo "  installed md5 now = $(md5sum "$REAL" | cut -c1-12)"
echo "  routes=$(ip route show dev shim-br0.100 2>/dev/null | wc -l) src=$(ip route show dev shim-br0.100 2>/dev/null | grep -c src)"
