#!/bin/sh
# SPDX-License-Identifier: MIT
# Turn the modem on in a boot DTB, for the Gemini 4G's image. The kernel's tree has the modem's
# nodes and its shared-memory reservation disabled (gemini-pda-linux patch 1104): the Wi-Fi-only
# and the 4G model hand over the same bootloader data, so only the image can tell them apart.
# Usage: modem-dt.sh INPUT.dtb OUTPUT.dtb
set -eu
NODES='/modem-lk-handoff-probe /modem-boot-status@10201300 /modem-remap-observe@10001000
/modem-emi-mpu /modem-cold-owner@10001000 /modem@10014000 /reserved-memory/reserve-memory-ccci_share'

[ "$#" -eq 2 ] || { echo "usage: $0 INPUT.dtb OUTPUT.dtb" >&2; exit 2; }
if [ -e "$2" ] || [ -L "$2" ]; then
	echo "refusing to overwrite $2 or follow a symlink" >&2
	exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$1" "$work/out.dtb"
for node in $NODES; do
	[ "$(fdtget -t s "$work/out.dtb" "$node" status)" = disabled ] ||
		{ echo "modem-dt: $node is not there, or not disabled" >&2; exit 1; }
	fdtput -t s "$work/out.dtb" "$node" status okay
done
cp "$work/out.dtb" "$2"
