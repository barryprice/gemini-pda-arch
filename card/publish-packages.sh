#!/bin/bash
# SPDX-License-Identifier: MIT
# Put a signed OUTPUT_DIR on the release that a device's updates come from. Needs gh.
# usage: [DEVICE=cosmo] card/publish-packages.sh OUTPUT_DIR
# The Gemini's is packages, the Cosmo's packages-cosmo, which is made at its first use.
# Only what changed is sent, and the package lists last: they name the files before them.
# An old version's files stay, for lists that were read before; remove them by hand.
set -euo pipefail
# shellcheck source=card/devices.sh
. "$(dirname "$0")/devices.sh"
[ "$#" -eq 1 ] && [ -f "$1/SHA256SUMS.sig" ] || { sed -n '4p' "$0" >&2; exit 2; }
cd "$1"
# A mistaken call must not give a device the other one's packages.
compgen -G "repo/$device-base-*" >/dev/null || { echo "publish-packages: $1 does not hold the packages for the $device" >&2; exit 1; }
release=("$updates" -R ixoo/gemini-pda-arch)
if [ "$device" = cosmo ] && ! gh release view "${release[@]}" >/dev/null 2>&1; then
	gh release create "${release[@]}" --prerelease --latest=false --title 'Packages for the Cosmo (used by the installer and by updates)' \
		--notes 'What a Cosmo Communicator downloads, with the sources of everything. To install, take the installer of the latest release.'
fi
there=$(gh release view "${release[@]}" --json assets -q '.assets[]|.name+" "+.digest')
send() {
	local file changed=()
	for file; do
		grep -qxF "${file##*/} sha256:$(shasum -a 256 "$file" | cut -d' ' -f1)" <<<"$there" || changed+=("$file")
	done
	[ "${#changed[@]}" -eq 0 ] || gh release upload "${release[@]}" --clobber "${changed[@]}"
}
for file in repo/*.pkg.tar.*; do
	[[ "$file" == *.sig || -f "$file.sig" ]] || { echo "publish-packages: $file is not signed" >&2; exit 1; }
done
send sources/* repo/*.pkg.tar.*
send repo/gemini.* SHA256SUMS SHA256SUMS.sig
