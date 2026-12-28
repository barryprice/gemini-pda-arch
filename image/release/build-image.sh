#!/bin/bash
# SPDX-License-Identifier: MIT
# Makes the public boot image from a linux-gemini or a linux-cosmo package. As root, for
# card/build-packages.sh.
# usage: image/release/build-image.sh gemini|cosmo LINUX_PACKAGE WORKDIR OUTPUT_DIR
# WORKDIR/boot.img is the image. Its record goes to OUTPUT_DIR/station.json, or cosmo.json, and the
# sources of BusyBox to OUTPUT_DIR/sources.
set -euo pipefail
[ "$#" -eq 4 ] && [ -f "$2" ] || { sed -n '5p' "$0" >&2; exit 2; }
device=$1
shift
here=$(cd "$(dirname "$0")" && pwd)
package=$(realpath "$1")
mkdir -p "$2" "$3"
work=$(cd "$2" && pwd) out=$(cd "$3" && pwd)
rm -rf --one-file-system "$work/linux" "$work/boot2"
mkdir "$work/linux"
bsdtar -xf "$package" -C "$work/linux"
"$here/build-parent.sh" "$work/parent"
case $device in
gemini)
	python3 "$here/../compose-station.py" --public "$work/linux/usr/lib/gemini/linux" \
		"$work/parent/out/parent-initramfs.img" "$work/parent/out/tools" "$work/boot2"
	mv "$work/boot2/boot2-padded.img" "$work/boot.img"
	# The same with the modem turned on, for a Gemini 4G (gemini-boot's boot2-4g.img).
	mv "$work/boot2/boot2-4g-padded.img" "$work/boot-4g.img"
	cp "$work/boot2/station.json" "$out/station.json"
	;;
cosmo)
	python3 "$here/../compose-cosmo.py" "$work/linux/usr/lib/gemini/linux" \
		"$work/parent/out/parent-initramfs.img" "$work/parent/out/tools" "$work/boot2"
	mv "$work/boot2/mainline-padded.img" "$work/boot.img"
	cp "$work/boot2/cosmo.json" "$out/cosmo.json"
	;;
*) echo "build-image: no device $device" >&2; exit 2 ;;
esac
cp "$work/parent/out/packages.txt" "$out/image-packages.txt"
"$here/sources.sh" "$work/parent" "$out/sources"
