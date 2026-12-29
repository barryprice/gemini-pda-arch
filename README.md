# gemini-pda-arch

> **This is unfinished software. You use it at your own risk.** It has been tested on one Gemini and
> one Cosmo. It can lose your data, stop working or damage your device, and it comes with no warranty and no
> promise of support. Back up your device first. Don't rely on it for calls, alarms or anything important.

This repository builds an Arch Linux ARM system that works on both of Planet Computers' pocket computers with a
keyboard and a MediaTek chip: the **Gemini PDA** (MT6797) and the **Cosmo Communicator** (MT6771). It runs on a
mainline Linux kernel, with the Umbriel compositor and the Noctalia desktop.
[pdalinux.com](https://pdalinux.com) shows it.

What works and what doesn't: [on the Gemini](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/HARDWARE_SUPPORT.md)
and [on the Cosmo](#on-the-cosmo). The Gemini's device facts and the safety rules are in
[gemini-pda-mainline](https://github.com/ixoo/gemini-pda-mainline). The kernels are in
[gemini-pda-linux](https://github.com/ixoo/gemini-pda-linux) and
[cosmo-communicator-linux](https://github.com/ixoo/cosmo-communicator-linux).

## Install it

The steps are the same for both. You need:

- a Gemini PDA or a Cosmo Communicator that starts Gemian, its Debian system, with Wi-Fi working;
- a microSD card of 8 GB or more, which is **erased**;
- the charger, and about half an hour.

Everything happens on the device; no computer is needed. The installer sees which of the two it runs on. It
makes the card from Arch Linux ARM's own files, takes the Wi-Fi and other firmware from your own Gemian, and
writes one boot partition, after saving what it holds. Gemian itself stays as it is, and so does Android on a
Cosmo.

**Which boot partition?** On a **Gemini** you choose. It has three, and the keys you hold when you switch it on
choose one:

| Partition | Keys | The new system can go there |
| --- | --- | --- |
| `boot` | Esc alone | No, not yet |
| `boot2` | Hold the side key, press Esc until the Gemini vibrates, keep holding the side key | Yes |
| `boot3` | Hold the side key and Esc together | Yes |

Both `boot2` and `boot3` have now been started on a real Gemini (`boot3` on a 4G model, 2026-12-26). The
installer shows what each one holds now. Choose the one whose system you don't need: it is replaced, and
`restore` puts it back. The installer never replaces the only copy of the Gemian that you run it from.

A **Cosmo** shows a menu when you switch it on, and the new system goes to the fourth entry, `MAINLINE`. If that one
still has the name it came with, `EMPTY_NORMAL_BOOT_4`, the menu can't start it. The installer then stops and
asks you to run `sudo ./gemini-install name-slot` once, which changes the name in the storage's partition table, and to
start Gemian again. That one step has only been tried on a copy of such a table. If a system of yours is in the
fourth entry already, there is no room for this one, unless its name is `MAINLINE`: then the installer saves it first.

**Screen panel.** Both devices were made with two different screens, and at start the loader records which one it
found. In Gemian, check which one yours has:

    tr -d '\0' < /proc/device-tree/chosen/atag,videolfb | strings

- A name with `nt36672`, a Novatek NT36672, works: it is the one that the system is made on.
- A name with `ssd2092`, a Solomon SSD2092:
  - on a Gemini it works since v2.5.0, with its touch, on the one Gemini that has
    [tried it](https://github.com/ixoo/gemini-pda-arch/issues/5).
  - on a Cosmo it **does not work yet**, and the installer stops without changing anything.

[Display and panel](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/hardware/display-panel.md)
has the details for the Gemini.

1. Read the [safety rules](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/SAFETY.md) and
   back up your device.
2. In Gemian, open a terminal and get the installer from the
   [latest release](https://github.com/ixoo/gemini-pda-arch/releases):

   ```
   curl -fLO https://github.com/ixoo/gemini-pda-arch/releases/latest/download/gemini-installer.tar.gz
   tar xf gemini-installer.tar.gz
   cd gemini-installer
   sudo ./gemini-install
   ```

   To download Arch Linux ARM from a closer mirror, set `ARCH_MIRROR` to its base URL, the one under
   which `os/` and `aarch64/` are served: `sudo ARCH_MIRROR=http://... ./gemini-install`. The
   installer uses it for the archive and for the card's package mirror list.

3. Read what it says, and answer its questions: whether to go on; on a Gemini, whether it has the
   4G modem and you want to load its driver (no, unless you type yes), and which boot partition; and whether to erase
   the card. It downloads about 1.5 GB. At the end it says how to start the new system, and how Gemian.
4. Start the new system. Unplug the charger and switch the device off: a Gemini with its charger in starts again by
   itself, in a charging mode that cannot start the new system. Then switch it on:
   - **`boot2`:** hold the silver side key, then press Esc as well until the Gemini vibrates. Let go of Esc, and
     keep the side key held until the screen shows something.
   - **`boot3`:** hold the silver side key and Esc together until the screen shows something.
   - **Cosmo:** choose `MAINLINE` in the menu that shows for a few seconds. The menu starts its last choice again by
     itself, so later starts need no choice.

   Then connect the charger again. On a Gemini, use the same keys each time you want this system. Once the screen shows
   something, don't touch the keyboard until the desktop or the setup is there: with a key pressed, the start stays in a small
   rescue shell on purpose. Type `poweroff` there and start again.
5. The first start installs the packages, which takes a few minutes, then asks for your keyboard, your city, a
   user name and a password. Join your Wi-Fi from the bar once the desktop is up.

If the power goes during the first start, start again the same way: it repeats the step. If it stops with an
error twice, start Gemian and run the installer again.

**To start Gemian**, use the keys that the installer named: without the side key, on most Geminis. On a Cosmo, choose
it in the menu, where its name is usually `DEBIAN_KDE`. If a Cosmo starts over and over, choose that, or Android.
If it hangs, pull the cable and hold the power key.

**To undo it**, start Gemian and run `sudo ./gemini-install restore` in the same folder. It puts back
what the boot partition held. On a Cosmo, choose another system in the menu at the next start.

**To update**, run `sudo pacman -Syu`. When that brings a new kernel, it also writes the new boot image, and a
note on the desktop asks you to start again. Keep the device on until `pacman` is done. Where it can't write
it, for instance with the battery below 30 %, the note says why; run `sudo gemini boot write` later.

It writes the partition that this system runs from. On a Gemini, to use the other one, name it: `sudo gemini boot write boot3`.
It saves what that one holds first, and never replaces the Gemian that the installer found.

Kernel options for your device only go in a file, `/etc/gemini/boot-options`: `sudo gemini boot write` adds its lines to the image's own
options, now and after each update. Without the file, or with the wrong option taken out again, it writes the plain image.

### If a new kernel doesn't start

Go back to the one before it. It is on the card, as
`/var/lib/gemini/boot-previous.img`. Start Gemian and run there, with `boot3` if you chose that one, or `MAINLINE` on a Cosmo:

```sh
sudo mkdir -p /mnt/arch
sudo mount /dev/mmcblk1p1 /mnt/arch
cd /mnt/arch/var/lib/gemini
sudo sh /mnt/arch/usr/lib/gemini/flash-boot boot-previous.img "$(sha256sum boot-previous.img | cut -d' ' -f1)" boot2
```

If the card has no `usr/lib/gemini/flash-boot`, it is older than that name: use `/mnt/arch/usr/bin/flash-boot2` instead.

### Build a kernel module

Install `linux-gemini-headers`, or `linux-cosmo-headers` on a Cosmo, and `base-devel`. Then, in the module's directory:

```sh
make -C /usr/lib/modules/$(uname -r)/build M=$PWD modules
sudo make -C /usr/lib/modules/$(uname -r)/build M=$PWD modules_install
```

It stays in `/usr/local/lib/modules` on the card, for this one kernel: after a kernel update, build it again.
Nothing loads it by itself; use `modprobe`, or name it in a file in `/etc/modules-load.d`.

### Gemini 4G (X25) modem

The kernel includes the MT6797 modem driver, but the modem is turned on only in the boot image of a Gemini 4G
(`boot2-4g.img`). Both models hand over the same data at start, so `gemini-install` asks whether this Gemini
has the 4G modem and you want to load its driver. The answer is no unless you type yes; it is written to
`/etc/gemini/model` as `4g` (yes) or `wifi` (no), and `gemini boot write` takes the image that it names. On any
other Gemini the modem's drivers are never loaded. A system installed before this has no such file and gets the
image without the modem. To load the modem's driver later, on a Gemini 4G:

```sh
echo 4g | sudo tee /etc/gemini/model
sudo gemini boot write
```

To stop loading it, do the same with `wifi`. Either way, it takes effect at the next start.

**The modem is off until mobile data goes on**, so until then the Gemini keeps its deep sleep. Turning it on reads
this unit's own stock `nvdata`, `protect1` and `protect2` partitions read-only, registers the calibration in RAM and
starts the modem; nothing needs to be copied from Gemian or uploaded.

**Mobile data** has an icon in the bar, a tile and a Mobile tab in the control centre, as on the Cosmo: the signal,
or crossed out when it is off. The tile, the tab's switch and Fn+F switch mobile data on or off; the tab's
"Connection settings" opens the page to change its connection, which `gemini modem setup` opens in any terminal.

Each time it goes on, the SIM is read again. A SIM that worked before gets its own settings back, and a SIM
with only one possible connection is connected at once. For the others, choose your plan from the list, or enter
the APN by hand. Nothing is ever tried with the settings of another SIM. After putting in another SIM, switch
mobile data off and on; no restart is needed. Off switches the radio off as well. The modem itself then runs on without
it until you restart the Gemini, because the driver can't stop it; after the restart it is not started at all.

From a terminal or a script:

```
sudo gemini modem connect
printf '%s\n' PASSWORD | sudo gemini modem connect --apn APN --auth 3 --user USER --password-stdin
sudo gemini modem disconnect
```

`sudo gemini modem status` shows the saved settings (without logins), the modem's state, and the `wwan0` address,
route and DNS. The settings are in `/etc/gemini/modem.json` (root only).

The network mode (the modem's `AT+ERAT`) is `3,4` unless you set another one, which then holds for every SIM and
every connection:

```
sudo gemini modem connect --erat 3,4
```

It connects again with that value and, if that works, keeps it in `/etc/gemini/modem-options.json`. You can also
write that file yourself, as `{"erat": "3,4"}`, and switch mobile data off and on. Delete it to go back to the
default. If the file has a mistake, the default is used, and `gemini modem status` says so.

Wi-Fi is preferred while both are on, for IPv6 as well: 4G gets IPv6 only while nothing else is connected. So where
Wi-Fi has only IPv4, nothing goes over 4G for it. After Wi-Fi comes or goes, this takes up to 10 seconds.
The list of connections comes from LineageOS and Android (Apache-2.0) and is updated by hand with
`card/update-carriers.py`; only Rakuten Mobile and IIJmio were tried on a Gemini. Voice, SMS, eSIM, CDMA and SIM
PIN are not supported, and while the modem is on, the Gemini sleeps with s2idle, which costs more battery than deep
sleep. The connection was tested on one Gemini 4G with Linux 7.3.8. Linux 7.4, starting the modem only when it is
wanted, and IPv6 over 4G were not tried on a Gemini yet.

**The device's own commands** are under one name, `gemini`, on both. `gemini help` lists them, and `gemini help --json`
gives the same list as data, for scripts and agents. They were renamed once; [MIGRATING.md](MIGRATING.md) has the
old names.

**For AI agents** on the device, `~/AGENTS.md` describes the device, the `gemini` command and the rules that
keep the device's own storage safe. It is a link to the packaged file, [the Gemini's](packages/gemini-base/AGENTS.md) or [the Cosmo's](packages/cosmo-base/AGENTS.md), which
follows updates; to add your own instructions, replace the link with your own file, as its last section says.

The card has no known password and no SSH server running. To start one, now and at every start, run
`sudo systemctl enable --now sshd`.

### On the Cosmo

It is newer than the Gemini's, and has been tried on one Cosmo, with Planet's bootloader still locked.

**Works:** display and touch, the keyboard with its Fn layer, the speakers, Wi-Fi, both cameras with autofocus and flash,
GPS under open sky, hardware video decoding of H.264 and HEVC, a charge limit of 80 %, Japanese typing, and going back to Gemian
and Android.

**Doesn't work yet:**

- calls, texts and mobile data; the earpiece is silent;
- sleep: it is switched off, so switch the Cosmo off when you put it away. Battery life was not measured;
- the SSD2092 screen, FM radio, the fingerprint reader, recording video by hardware, and notices on the cover display;
- WPA3 and company Wi-Fi networks;
- a steady USB network to a computer: after a short break in the connection, unplug the cable and plug it in again.

**Off until you want it:** the time and the battery on the cover display while the lid is closed. What it costs in battery was
not measured. Switch it on with `sudo systemctl enable --now cosmo-cover`.

**Not tried:** headphones, a wall charger, Bluetooth audio, HDMI, NFC cards.

**The Mobile switch is experimental.** If the installer finds the Cosmo's modem and its settings, the desktop's panel has a
Mobile tab with a switch, also on Fn+F. The modem is off after each start until you switch it on. Off
means off: its power goes too, so switching it on takes about 20 seconds each time. It has only run without a SIM
card: with one inside it may join the mobile network, and your provider's costs and rules apply. It works on a copy of your Cosmo's own modem settings, in `/var/lib/cosmo-modem` on the card. That copy holds your
IMEI: don't share it. To do without the switch: `sudo pacman -Rs cosmo-modem`, `sudo rm -r /var/lib/cosmo-modem`,
then restart.

### Signatures

The installer and this project's package list, which holds the SHA-256 of every package, are signed twice,
and both signatures have to be right:

| Key | Checked by | Fingerprint |
| --- | --- | --- |
| [Ed25519](packages/gemini-common/gemini.gpg) | `gpg` and `pacman`, which also want it on each package | `6E15 F2F8 8A6F 92C3 DA4F  FFD4 044B 6640 31D7 E6C8` |
| [ML-DSA-87](packages/gemini-common/gemini-mldsa.pub), a post-quantum signature (FIPS 204) | OpenSSL 3.5 or later, through [verify-list](packages/gemini-common/verify-list) | SHA-256 of the key in DER form: `c21e23a9 5d2ea8ba de1d6607 e33f5707 bf23f6d9 ab38c120 9902fd5b 1e71f43a` |

There are two because `pacman` uses GnuPG, whose version in Arch has no post-quantum signatures. The
installer checks both before it uses a package, and stops if one is missing or wrong. The installed system has
both keys: `pacman` checks the first at every update, and a pacman hook the second, before anything is installed.

This covers what this project makes. Most of the system comes from Arch Linux ARM, and its packages, like the
few tools taken from Alpine Linux, have conventional signatures only.

To check the installer itself before you run it, get its signature and the key, and compare the fingerprint
that `gpg` shows with the one above. `gpg` also warns that it doesn't know whose key it is.

```
curl -fLO https://github.com/ixoo/gemini-pda-arch/releases/latest/download/gemini-installer.tar.gz.sig
curl -fLO https://raw.githubusercontent.com/ixoo/gemini-pda-arch/main/packages/gemini-common/gemini.gpg
gpg --import gemini.gpg
gpg --verify gemini-installer.tar.gz.sig
```

The post-quantum one needs a newer OpenSSL than Gemian's, so check it on a computer, with
`gemini-installer.tar.gz.mldsa` from the same release and `gemini-mldsa.pub` from this repository:

```
openssl pkeyutl -verify -pubin -inkey gemini-mldsa.pub -rawin \
    -in gemini-installer.tar.gz -sigfile gemini-installer.tar.gz.mldsa
```

## What is here

| Path | What it does |
| --- | --- |
| [install/](install) | What runs on the device: the installer, the first start's package step, and the copy of the firmware from Gemian |
| [packages/](packages) | Arch recipes: `gemini-common` (first start, power, desktop defaults, for both devices), `gemini-japanese` (Japanese typing and font, installed when Japanese or its keyboard is chosen), `gemini-base` (the Gemini's own part of that), `linux-gemini` (the kernel, and its headers), `gemini-boot` (the boot image, which holds that kernel, and its writer), the GNSS daemon, the VA-API video driver, another Japanese font, and patched Umbriel, Noctalia, libcamera, libplacebo and mpv. For the Cosmo: `cosmo-base`, `linux-cosmo`, `cosmo-boot` and `cosmo-modem` |
| [card/](card) | Builds, signs and publishes the packages and the pacman repository; also a script that takes the firmware from Planet Computers' own download |
| [image/](image) | Builds the boot image: a kernel, a device tree and a small system in memory that starts the card |
| [image/release/](image/release) | The public version of that small system, from Alpine Linux packages |

## Make a release

GitHub builds, signs and publishes it, with [release.yml](.github/workflows/release.yml):

1. Raise `pkgver` or `pkgrel` of each package that changed. Only those are built; the others stay as they are
   published. For another kernel, put the commit of
   [gemini-pda-linux](https://github.com/ixoo/gemini-pda-linux) in `linux-gemini`'s recipe, and raise both its
   version and `gemini-boot`'s. The Cosmo's is the same with
   [cosmo-communicator-linux](https://github.com/ixoo/cosmo-communicator-linux), `linux-cosmo` and `cosmo-boot`.
2. Name the devices whose packages the release brings in [release-devices](card/release-devices): `gemini`, `cosmo`, or
   both on one line. The installer is for both in any case. The other device's packages stay as they are: each has a
   list of its own, in the releases `packages` and `packages-cosmo`.
3. Write [RELEASE_NOTES.md](RELEASE_NOTES.md), commit, and push a tag such as `v2.0.1`.
4. When the build is done, GitHub asks the maintainer. Once approved, the last job signs everything and
   publishes it: the packages first, then the release with the installer.

To try a build first, run the workflow by hand, on the Actions page. It publishes nothing, and leaves the packages in
the run's `out-gemini` or `out-cosmo` file, to install on that device with `sudo pacman -U FILE`. **Do that before you approve a release:** an
approved one reaches every device of that kind with its next update.

Test those packages in the emulated Gemini of [gemini-pda-qemu](https://github.com/ixoo/gemini-pda-qemu) too, before
the tag. [emulator-test.sh](card/emulator-test.sh) makes a new card from them as the installer does, and it has to get
through its first start to the desktop. It runs on any Linux host with pacman, as root, and takes some 40 minutes:

```
sudo card/emulator-test.sh out/repo ../gemini-pda-qemu /tmp/emulator
```

The card has no firmware, and the emulator has no radios, sound or sleep. The workflow runs the same test when
asked, with `emulate` ticked; it is off by default, as it takes long.

The signing keys are two secrets of the `release` environment, `ED25519_KEY` and `MLDSA_KEY`, which no job gets
before the approval. The build never has them.

## Keep up with Arch

Our repository comes first in `pacman.conf`, so our patched package stays installed even when Arch has a newer
one. Every Monday [arch-check.yml](.github/workflows/arch-check.yml) compares the published packages with Arch
Linux ARM's, and opens an issue when one is behind or needs a library that Arch no longer has. Then:

1. Take Arch's new recipe, put our patches on it, and set `pkgrel` to Arch's with `.1` after it.
2. Run the release workflow by hand, and try what it built.
3. [Release it](#make-a-release).

## Build it yourself

On an arm64 Linux host, `sudo card/build-packages.sh CACHE OUTPUT` builds every package, in an Arch Linux ARM
root of its own. On an x86_64 host with rootless Docker and buildx, `card/build-packages-container.sh CACHE
OUTPUT [PACKAGE...]` builds the same target packages in a privileged builder container: it builds the
host-tools image with buildx, extracts static `qemu-aarch64` from `multiarch/qemu-user-static`, and
registers it in the container's own binfmt_misc so the target chroot runs under QEMU user emulation. Pass
`LOCAL_LINUX_REPO=/path/to/gemini-pda-linux` (default: the sibling checkout) to build `linux-gemini` from
a local commit that is not on GitHub yet. Emulation is slow for the kernel compile, so prefer the managed
x86_64 cross build (`gemini-pda-linux/scripts/kernel build`) and pass its artifact directory as
`PREBUILT_LINUX=~/artifacts/gemini-pda/linux-7.4-gemini-HASH`: `linux-gemini` is then packaged from
those native aarch64 outputs without compiling the kernel under QEMU (the prebuilt mode produces
`linux-gemini` only; `linux-gemini-headers` comes from a normal build).

1. `sudo card/build-packages.sh CACHE OUTPUT` builds every package, in an Arch Linux ARM root of its own.
   `gemini-boot` gets its boot image from `linux-gemini`, and `cosmo-boot` from `linux-cosmo`, through
   `image/release/build-image.sh`.
   For the Cosmo, run `sudo DEVICE=cosmo card/build-packages.sh CACHE OUTPUT`, with another `OUTPUT`.
   `OUTPUT/repo` is the pacman repository and `OUTPUT/sources` holds the sources of what is in it.
2. `cat KEY.asc KEY.pem | card/sign-release.sh OUTPUT` packs the installer and signs it, the packages and
   their list, with your own Ed25519 and ML-DSA keys. First replace `gemini.gpg`, `gemini-trusted` and
   `gemini-mldsa.pub` in `packages/gemini-common`, before step 1.

Each package also builds by itself with `makepkg` in its directory, except the `-boot` and `-base` ones, for
which `build-packages.sh` adds files.

To try a build before it is published, serve `OUTPUT/repo` over HTTP and give its address to the
installer: `sudo GEMINI_REPO=http://... ./gemini-install`.

Without `--public`, `compose-station.py` makes the author's own image, from a private base that holds keys
and firmware.

No firmware, keys or calibration data are in this repository or in the packages. Never publish a card that
was installed: it holds your device's firmware.

## History

The files and their history come from gemini-pda-mainline, where they were under `experiments/` until
December 2026. Commits kept only these files, so they have new hashes. A comment or commit message that
names a path under `experiments/` means [gemini-pda-experiments](https://github.com/ixoo/gemini-pda-experiments);
`configs/` or a patch number means [gemini-pda-linux](https://github.com/ixoo/gemini-pda-linux); `docs/`, or a
commit that is not here, means gemini-pda-mainline. "The owner" is the project's author, and "the station" is their Gemini.

## Checks

`./check` looks for personal paths, keys, MAC addresses, images and firmware, and runs ShellCheck. Run
it before you commit.

## Contributing

There is no agreement to sign. Your contribution has the license of the file it changes, and
[MIT](LICENSE) for a new file that states none. Sign off every commit with `git commit -s`: it
certifies that you may submit the work under that license
([Developer Certificate of Origin](https://developercertificate.org/)).

## License

[MIT](LICENSE), with two exceptions:

- a file that states another license has that one;
- a patch has the license of the code it changes.

A package recipe's license is separate from that of the program it builds.

No firmware is included. This project is not affiliated with Planet Computers, MediaTek, Google or
Arch Linux ARM.
