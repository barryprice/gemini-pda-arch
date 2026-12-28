# SPDX-License-Identifier: MIT
"""That the package has each file of the input method, and a checksum for each source."""
import subprocess
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
PKGBUILD = (BASE / "PKGBUILD").read_text()
FILES = ("input-method-plugin.toml", "input-method-indicator.luau", "ime-watch",
         "fcitx5-config", "fcitx5-profile", "fcitx5-classicui.conf")


class Package(unittest.TestCase):
    def test_every_file_is_a_source_and_installed(self):
        script = f'''srcdir=/nowhere; set +u; . "{BASE}/PKGBUILD"; printf '%s\\n' "${{source[@]}}"; echo; '''
        script += '''echo "${#source[@]} ${#sha256sums[@]}"'''
        text = subprocess.run(["bash", "-c", script], capture_output=True, text=True, check=True).stdout
        sources, counts = text.split("\n\n", 1)
        package = PKGBUILD[PKGBUILD.index("package()"):]
        for name in FILES:
            self.assertIn(name, sources.splitlines())
            self.assertIn(name, package)
        self.assertEqual(*counts.split())


if __name__ == "__main__":
    unittest.main()
