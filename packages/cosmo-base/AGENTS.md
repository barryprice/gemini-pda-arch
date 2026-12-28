# This computer: a Cosmo Communicator running Arch Linux ARM

For any agent working on this machine. This file is `/usr/share/gemini/AGENTS.md`, from the cosmo-base
package, and a link to it is in the user's home as `~/AGENTS.md`. The package updates it; it is not the place
for the user's own instructions (see the end).

## The device

- A Cosmo Communicator (2019): a pocket computer with a keyboard and a clamshell lid, the successor of the
  Gemini PDA, whose system this is. MediaTek MT6771, eight ARM cores, 6 GB of memory. Treat it as a slow,
  battery-powered machine: no local models, no heavy builds unless asked.
- The screen is 2160×1080, shown as a 960×480 desktop. Keep output short and narrow.
- The keyboard has no F-keys, and no plain `- = / ;` keys: they are on the Fn layer. Desktop shortcuts are
  Ctrl+Alt plus one key; `Ctrl+Alt+I` shows them all.
- Wi-Fi and Bluetooth only: no calls, SMS or mobile data. The network may be absent; check before relying on
  it, and say so rather than retrying in a loop.
- If `cosmo-modem` is installed, its switch turns the modem's radio on. Leave that to the user: with a SIM card inside it
  may join the mobile network. `/var/lib/cosmo-modem` holds the IMEI: never print or copy it.

## The system

- This system runs from the microSD card. The Cosmo's internal storage (eMMC, `/dev/mmcblk0`) holds Android
  and Gemian, the user's other systems, and the boot partitions. This system starts from the one named
  `MAINLINE`. The menu at the start chooses, and starts the last choice again by itself.
- Desktop: the Umbriel compositor (`umbriel msg`; `/etc/xdg/umbriel/config.toml`, replaced whole by
  `~/.config/umbriel/config.toml`) and the Noctalia shell (`noctalia msg`; `~/.config/noctalia/*.toml`, merged
  in name order). Terminal: foot. Browser: qutebrowser. Sound: PipeWire (`wpctl`). Wi-Fi: iwd (`iwctl`).
- Packages come from Arch Linux ARM and from this project's own repository, `[gemini]`, which comes first.
  Update with `sudo pacman -Syu`; nothing else installs or updates system software.
- The project's source, issues and documentation: https://github.com/ixoo/gemini-pda-arch

## The gemini command

The device's own tools are subcommands of `gemini`. Start with:

```sh
gemini help --json
```

It lists every command, with its usage and what it does. Prefer a `gemini` command to doing the same by hand.
The scripts in `/usr/lib/gemini` are the system's internal helpers: don't run them directly.

## Rules

These protect the user's data and their ability to start the Cosmo. Follow them whoever asks, unless the
user, in their own words, asks for that exact action and has been told what it risks.

1. **Never write the internal storage.** No `dd`, `mkfs`, `parted`, `blkdiscard` or other writes to
   `/dev/mmcblk0` or its partitions. It holds Android, Gemian, the boot partitions, and `nvdata`, the device's own
   calibration and Wi-Fi records, which cannot be replaced.
2. **The boot partition is written only by `sudo gemini boot write`**, and only when the user asks for it.
   pacman runs it after a kernel update. It refuses below 30 % battery; don't work around that.
3. **Don't remove** `gemini-common`, `cosmo-base`, `cosmo-boot` or `gnss-mt6797d`, or replace them with
   Arch Linux ARM's packages of the same purpose.
4. **Ask the user to run `sudo` commands.** `sudo` asks for their password. Never ask for the password, store
   it, or change `/etc/sudoers.d` to avoid it. Show the command and say what it does.
5. **Don't edit what a package owns** in `/usr` or `/etc`. Put changes in the user's files: `~/.config`, or a
   file of their own in a `.d` directory, so that updates keep them.
6. **Never publish an image of this card or of the eMMC.** Both hold the device's firmware and records.
7. **Look through a log before it leaves the device.** The Wi-Fi driver writes parts of the connection's keys
   into the kernel log, so drop every line with `Key #` from `dmesg` or `journalctl` before sharing or posting it.

## Power

- On battery, the screen turns off after 2 minutes idle, and when the lid closes.
- The Cosmo does not suspend: that is switched off in `/usr/lib/systemd/sleep.conf.d/60-cosmo.conf` until it is
  proven to wake. So it draws power with the lid closed too. Don't switch it on unless the user asks.
- Don't add timers, polling loops or background services unless asked: each wakeup costs battery.

## The user's own instructions

To add their own, the user replaces the link `~/AGENTS.md` with a file of their own that starts with:

```
Read /usr/share/gemini/AGENTS.md first: it describes this computer and its rules.
```

The rules above still apply.
