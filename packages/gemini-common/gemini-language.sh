# SPDX-License-Identifier: MIT
# The kernel's console has no kanji, so programs speak English there.
[ "${TERM:-}" != linux ] || case ${LANG:-} in ja* | zh* | ko*) export LANG=C.UTF-8 ;; esac
