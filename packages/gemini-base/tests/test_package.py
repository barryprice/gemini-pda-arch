# SPDX-License-Identifier: MIT
"""That the package holds the modem's files, and that gemini-common's mobile network plugin knows them."""
import re
import subprocess
import tomllib
import unittest

from fake_at import BASE

COMMON = BASE.parent / "gemini-common"
PKGBUILD = (BASE / "PKGBUILD").read_text()
LIBRARY = ("modem_carriers.py", "modem_store.py", "carriers.json", "carrier-hints.json")
FILES = (*LIBRARY, "carriers.LICENSE", "modem-switch", "modem-setup", "sudoers-modem", "modem.conf", "modem.rules")


def conf():
    return dict(line.split("=", 1) for line in (BASE / "modem.conf").read_text().splitlines()
                if line and not line.startswith("#"))


class Package(unittest.TestCase):
    def test_every_file_is_a_source_and_installed(self):
        script = f'''srcdir=/nowhere; set +u; . "{BASE}/PKGBUILD"; printf '%s\\n' "${{source[@]}}"; echo; '''
        script += '''echo "${#source[@]} ${#sha256sums[@]}"; printf '%s\\n' "${backup[@]}"; echo "${license[*]}"'''
        text = subprocess.run(["bash", "-c", script], capture_output=True, text=True, check=True).stdout
        sources, rest = text.split("\n\n", 1)
        package = PKGBUILD[PKGBUILD.index("package()"):]
        for name in FILES:
            self.assertIn(name, sources.splitlines())
            self.assertIn(name, package)
        counts = rest.split("\n")[0].split()
        self.assertEqual(counts[0], counts[1])
        self.assertIn("etc/sudoers.d/21-gemini-modem", rest)
        self.assertIn("Apache-2.0", rest)

    def test_the_modem_shows_only_where_it_is(self):
        # gemini-common's plugin and noctalia's Mobile tab look for /usr/share/gemini/modem.conf.
        self.assertIn('ln -s /run/gemini/modem.conf "$pkgdir/usr/share/gemini/modem.conf"', PKGBUILD)
        rules = (BASE / "modem.rules").read_text()
        self.assertIn('KERNEL=="mt6797-md1-fs-provider"', rules)
        self.assertIn("/usr/lib/gemini/modem.conf /run/gemini/modem.conf", rules)
        for unit in ("gemini-modem.service", "gemini-modem-calibration.service"):
            self.assertIn("ConditionPathExists=/dev/mt6797-md1-fs-provider", (BASE / unit).read_text())

    def test_the_modem_is_not_started_at_boot(self):
        # Only mt6797-modem.py may start it, while mobile data is on.
        wants = re.findall(r"target\.wants/(gemini-modem[a-z-]*\.service)", PKGBUILD)
        self.assertEqual(wants, ["gemini-modem.service"])
        self.assertNotIn("[Install]", (BASE / "gemini-modem-calibration.service").read_text())
        others = [path.name for path in BASE.iterdir() if path.suffix in (".service", ".target", ".rules", ".install")
                  and path.name != "gemini-modem-calibration.service"
                  and "gemini-modem-calibration" in path.read_text()]
        self.assertEqual(others, [])

    def test_the_conf_names_the_daemons_files(self):
        c = conf()
        self.assertEqual(c["BACKEND"], "data")
        modem = (BASE / "mt6797-modem.py").read_text()
        self.assertIn(c["STATE"].rsplit("/", 1)[1], modem)
        self.assertEqual(c["SWITCH"], "/usr/lib/gemini/modem-switch")
        for word in ("on", "off"):
            self.assertIn(f"/usr/lib/gemini/modem-switch {word}", (BASE / "sudoers-modem").read_text())
        rules = {rule["match"]["app_id"]: rule for rule in tomllib.loads((COMMON / "umbriel.toml").read_text())["window_rule"]}
        self.assertTrue(rules[f"^{c['SETTINGS']}$"]["default_floating"])

    def test_the_plugin_knows_every_state(self):
        service = (COMMON / "mobile-service.luau").read_text()
        modem = (BASE / "mt6797-modem.py").read_text()
        states = set(re.findall(r'write_state\("([a-z-]+)"', modem))
        self.assertEqual(states, {"off", "connecting", "connected", "failed", "choose", "no-sim"})
        table = re.search(r"local DATA_VIEW = \{(.*)\}", service).group(1)
        for state in states:
            self.assertRegex(table, rf'(\["{state}"\]|\b{state}\b) = "')

    def test_every_failure_has_words(self):
        modem = (BASE / "mt6797-modem.py").read_text()
        reasons = re.findall(r'^    "([a-z-]+)": "', modem[modem.index("FAILURE_TEXT = {"):], re.M)
        self.assertTrue(reasons)
        for language in ("en", "ja"):
            words = (COMMON / f"mobile-{language}.json").read_text()
            for reason in reasons:
                self.assertIn(f'"error.data.{reason}"', words)


if __name__ == "__main__":
    unittest.main()
