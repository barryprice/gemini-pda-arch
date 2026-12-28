#!/bin/bash
# SPDX-License-Identifier: MIT
# Put a signed OUTPUT_DIR on the release that a device's updates come from. Needs gh.
# usage: card/publish-packages.sh OUTPUT_DIR [packages|packages-cosmo]
# The Gemini's is packages. packages-cosmo is made at its first use, marked as a pre-release.
# Only what changed is sent, and the package lists last: they name the files before them.
# An old version's files stay, for lists that were read before; remove them by hand.
set -euo pipefail
[ "$#" -ge 1 ] && [ "$#" -le 2 ] && [ -f "$1/SHA256SUMS.sig" ] || { sed -n '4p' "$0" >&2; exit 2; }
cd "$1"
tag=${2:-packages}
release=("$tag" -R ixoo/gemini-pda-arch)
if [ "$tag" = packages-cosmo ]; then
	# Nothing a Gemini reads may change, whatever the call was.
	! compgen -G 'repo/*gemini-b*' >/dev/null && ! compgen -G 'repo/linux-gemini*' >/dev/null || { echo "publish-packages: there are Gemini packages in $1" >&2; exit 1; }
	gh release view "${release[@]}" >/dev/null 2>&1 ||
		gh release create "${release[@]}" --prerelease --latest=false --title 'Packages for the Cosmo Communicator (preview)' \
			--notes 'What a Cosmo Communicator downloads. To install it, take the installer of the newest Cosmo preview.'
elif [ "$tag" != packages ]; then
	echo "publish-packages: $tag is no release of packages" >&2
	exit 2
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
