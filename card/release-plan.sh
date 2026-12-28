#!/bin/bash
# SPDX-License-Identifier: MIT
# Says which packages a release has to build: those whose version is not published yet. What is
# published under a version never changes, so a Gemini's list and its downloads always agree.
# usage: [DEVICE=cosmo] card/release-plan.sh [OUTPUT_DIR]
# Prints the directories under packages/ to build, one per line. With OUTPUT_DIR, also fetches
# the other packages and their sources there, checked with this project's Ed25519 key.
# DEVICE is gemini, which leaves out the Cosmo's packages, or cosmo, the other way round.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
device=${DEVICE:-gemini}
case $device in
gemini) updates=packages others='cosmo-* linux-cosmo' ;;
cosmo) updates=packages-cosmo others='gemini-base gemini-boot linux-gemini' ;;
*) echo "release-plan: $device is no device" >&2; exit 2 ;;
esac
read -ra others <<<"$others"
url=${GEMINI_REPO:-https://github.com/ixoo/gemini-pda-arch/releases/download/$updates}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
get() { curl -fsSL --retry 6 --retry-all-errors -o "$2" "$url/${1##*/}"; }
# Before a device's first release there is nothing to compare with: all of it is new.
status=$(curl -sSL --retry 6 -o "$work/SHA256SUMS" -w '%{http_code}' "$url/SHA256SUMS")
if [ "$status" = 404 ] && [ "$device" = cosmo ]; then
	: >"$work/SHA256SUMS"
	first=1
else
	first=
	get SHA256SUMS "$work/SHA256SUMS"
	get SHA256SUMS.sig "$work/SHA256SUMS.sig"
fi
gpg -q --homedir "$work" --dearmor <"$here/packages/gemini-common/gemini.gpg" >"$work/key.gpg"
[ -n "$first" ] || gpgv -q --keyring "$work/key.gpg" "$work/SHA256SUMS.sig" "$work/SHA256SUMS" 2>"$work/log" ||
	{ cat "$work/log" >&2; echo "release-plan: the published SHA256SUMS is not signed by our key" >&2; exit 1; }

build=()
keep=(repo/gemini.db repo/gemini.files)
for recipe in "$here"/packages/*/PKGBUILD; do
	directory=$(basename "$(dirname "$recipe")")
	for other in "${others[@]}"; do
		# shellcheck disable=SC2053 # a pattern
		[[ "$directory" != $other ]] || continue 2
	done
	# shellcheck disable=SC1090,SC2128,SC2154 # this repository's own recipes
	read -r base version names < <(. "$recipe" && echo "${pkgbase:-$pkgname} $pkgver-$pkgrel ${pkgname[*]}")
	read -ra names <<<"$names"
	match=${version//./\\.}
	mapfile -t files < <(awk '{ print $2 }' "$work/SHA256SUMS" |
		grep -E "^(repo/($(IFS='|' && echo "${names[*]}"))-$match-(any|aarch64)\.pkg|sources/$base-$match\.src)\.tar\.[a-z]+$" || true)
	case ${#files[@]} in
	0) build+=("$directory") ;;
	$((${#names[@]} + 1)))
		keep+=("${files[@]}")
		[[ "$base" != *-boot ]] ||
			mapfile -t -O "${#keep[@]}" keep < <(awk '$2 ~ /^sources\// && $2 !~ /\.src\.tar\./ { print $2 }' "$work/SHA256SUMS")
		;;
	*) echo "release-plan: $base $version is published incompletely" >&2; exit 1 ;;
	esac
done
case " ${build[*]} " in
*" $device-boot "*) ;;
*" linux-$device "*) echo "release-plan: the new linux-$device needs a new $device-boot, which holds it" >&2; exit 1 ;;
esac
[ "${#build[@]}" -eq 0 ] || printf '%s\n' "${build[@]}"
[ "$#" -gt 0 ] || exit 0
mkdir -p "$1/repo" "$1/sources"
[ -z "$first" ] || exit 0
for file in "${keep[@]}"; do get "$file" "$1/$file"; done
printf '%s\n' "${keep[@]}" | awk 'NR == FNR { keep[$1]; next } $2 in keep' - "$work/SHA256SUMS" |
	(cd "$1" && sha256sum -c --quiet -)
