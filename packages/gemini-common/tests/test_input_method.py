# SPDX-License-Identifier: MIT
"""The input method's icon, gemini-japanese's fcitx5 defaults, and how both start."""
import configparser
import tomllib
import unittest
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
JAPANESE = BASE.parent / "gemini-japanese"

ICON = "gemini/input-method:indicator"


def ini(name):
    config = configparser.ConfigParser(interpolation=None)
    config.optionxform = str
    config.read_string((JAPANESE / name).read_text())
    return config


class InputMethod(unittest.TestCase):
    def test_the_bar_has_the_icon_first(self):
        config = tomllib.loads((BASE / "noctalia.toml").read_text())
        self.assertEqual(config["bar"]["default"]["end"][0], ICON)
        self.assertIn("gemini/input-method", config["plugins"]["enabled"])
        self.assertIn(ICON, config["widget"])

    def test_the_mobile_networks_bar_keeps_it(self):
        # Its lists replace those of noctalia.toml whole.
        config = tomllib.loads((BASE / "noctalia-mobile.toml").read_text())
        self.assertEqual(config["bar"]["default"]["end"][0], ICON)
        self.assertIn("gemini/input-method", config["plugins"]["enabled"])

    def test_the_plugin_is_what_the_bar_names(self):
        plugin = tomllib.loads((BASE / "input-method-plugin.toml").read_text())
        self.assertEqual(f"{plugin['id']}:{plugin['widget'][0]['id']}", ICON)
        self.assertEqual(plugin["widget"][0]["entry"], "indicator.luau")

    def test_the_icon_follows_the_watcher_and_does_not_poll(self):
        script = (BASE / "input-method-indicator.luau").read_text()
        self.assertIn('noctalia.runStream("exec /usr/lib/gemini/ime-watch"', script)
        self.assertNotIn("setUpdateInterval", script)
        self.assertRegex(script, r'\bon = \{ label = "あ"')
        self.assertRegex(script, r'\boff = \{ label = "A"')
        self.assertIn("barWidget.setVisible(false)", script)

    def test_a_click_switches(self):
        script = (BASE / "input-method-indicator.luau").read_text()
        self.assertIn('{ "fcitx5-remote", "-t" }', script[script.index("function onClick()"):])

    def test_one_state_for_all_windows(self):
        self.assertEqual(ini("config")["Behavior"]["ShareInputState"], "All")

    def test_the_printed_keys_switch(self):
        # Fn+Q, Fn+かな and Fn+英数 on the Japanese keyboard; gemini-common's keymaps puts them there.
        config = ini("config")
        self.assertEqual(config["Hotkey/TriggerKeys"]["0"], "Zenkaku_Hankaku")
        self.assertEqual(config["Hotkey/ActivateKeys"]["0"], "Hiragana_Katakana")
        self.assertEqual(config["Hotkey/DeactivateKeys"]["0"], "Eisu_toggle")
        keymaps = (BASE / "keymaps").read_text()
        for key in ("Zenkaku_Hankaku", "Hiragana_Katakana", "Eisu_toggle"):
            self.assertIn(key, keymaps)

    def test_xwayland_stays_off(self):
        # In the file, not as an option: D-Bus and a restart by hand start fcitx5 too.
        self.assertEqual(sorted(ini("config")["Behavior/DisabledAddons"].values()), ["xcb", "xim"])

    def test_only_its_own_autostart_entry_starts_it(self):
        # systemd runs fcitx5's XDG autostart entry; a second start races with it.
        config = tomllib.loads((BASE / "umbriel.toml").read_text())
        self.assertNotIn("fcitx5", " ".join(config["general"]["autostart"]))


if __name__ == "__main__":
    unittest.main()
