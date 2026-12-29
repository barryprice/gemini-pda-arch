# SPDX-License-Identifier: MIT
# shellcheck shell=bash disable=SC2034
# Which packages belong to which device. Read by the other scripts here, with DEVICE=gemini or cosmo.
# The recipes are in packages/, and most are for both. Each device still has a list of published packages
# of its own, so a release for one never changes what the other one downloads.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
device=${DEVICE:-gemini}
# In the order in which they build: mpv builds against libplacebo, a -boot package holds its linux
# package, and a -base package depends on the rest.
shared=(umbriel noctalia libplacebo mpv gnss-mt6797d libva-v4l2-request libcamera gemini-common
	gemini-japanese)
case $device in
gemini) updates=packages ALL=(ttf-biz-ud-gothic "${shared[@]}" linux-gemini gemini-boot gemini-base) ;;
cosmo) updates=packages-cosmo ALL=("${shared[@]}" cosmo-modem linux-cosmo cosmo-boot cosmo-base) ;;
*) echo "$0: $device is no device" >&2; exit 2 ;;
esac
# The directory of a package's recipe.
recipe() { echo "$here/packages/$1"; }
