Arch Linux ARM on a microSD card, with a mainline Linux 7.4 kernel and a Wayland desktop. **It now works on both devices: the Gemini PDA and the Cosmo Communicator.** Your Gemian stays as it is, and so does Android on a Cosmo.

**Already installed on a Gemini?** There is nothing to do. This release brings no new packages for the Gemini: they are those of [v2.5.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.5.0).

> **This is unfinished software. You use it at your own risk.** It can lose your data, stop working or damage your device, and it comes with no warranty and no promise of support. Back up your device first. Don't rely on it for calls, alarms or anything important.

**[How to install it](https://github.com/ixoo/gemini-pda-arch#install-it).** The steps are the same for both. You need a Gemini or a Cosmo with Gemian, a microSD card of 8 GB or more, which is erased, the charger and about half an hour. To undo it, run `sudo ./gemini-install restore` in Gemian.

## New

- **The Cosmo Communicator.** The same installer sees which device it runs on, and gives the Cosmo its own kernel and setup. The desktop, the keys and the `gemini` commands are the Gemini's.
- **The installer** says more clearly what it does, and no longer shows warnings that need no answer. On a Gemini with a larger Wi-Fi calibration record, it now takes that one too.

## What works

**On the Gemini:** display and touch, the keyboard with its Fn layer, sound, Wi-Fi, Bluetooth audio, the front camera in the browser, GPS under open sky, hardware video decoding, sleep, and updates with `pacman`. The [support matrix](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/HARDWARE_SUPPORT.md) has each one with its limits. Not there: calls, SMS and mobile data, the rear camera if your model has one, WPA3 and company Wi-Fi networks, and an external display.

**On the Cosmo:** display and touch, the keyboard with its Fn layer, the speakers, Wi-Fi, both cameras, GPS under open sky, hardware video decoding, a charge limit of 80 %, and Japanese typing. Not there: calls, SMS and mobile data, **sleep**, **the SSD2092 screen that some have (the installer stops there)**, FM radio, the fingerprint reader, WPA3 and company Wi-Fi networks. A switch for the modem is there, experimental and off. [All of it](https://github.com/ixoo/gemini-pda-arch#on-the-cosmo).

## Signed, with a post-quantum signature too

The installer and each device's package list, which holds the checksum of every package, have two signatures: Ed25519, which `pacman` checks, and ML-DSA-87, a post-quantum one. The installer and the installed system want both. [Fingerprints and how to check the installer](https://github.com/ixoo/gemini-pda-arch#signatures). Packages from Arch Linux ARM itself, most of the system, have conventional signatures only.

## What was tested

- **On one Cosmo,** with the NT36672 screen and Planet's bootloader still locked: the installer from Gemian, the first start with its pages, the desktop, `restore`, and then Gemian and Android again. It was a trial build, signed with trial keys. Giving the free start slot its name was tried on a copy of a partition table only: that Cosmo's had it already.
- **The Cosmo's modem,** without a SIM card: 20 short starts in a row, among them some with fresh settings, after a full power-off and after a sleep of 60 s. No crash. With a SIM card nothing was tried.
- **On the author's Gemini:** the new installer's questions only, in Gemian. It recognised the Gemini and its three boot partitions, and stopped at "no" without changing them or the card. No card was made with it on a real Gemini yet, and `restore` was not run there.
- **The Gemini's packages** are unchanged; [v2.5.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.5.0) says how they were tested. Neither the SSD2092 screen nor its touch has been seen working on a real Gemini yet.

If you try it, the [testing guide](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/TESTING_GUIDE.md) says what helps most, and how to report it.

The packages and the sources of everything are in the releases [packages](https://github.com/ixoo/gemini-pda-arch/releases/tag/packages), the Gemini's, and [packages-cosmo](https://github.com/ixoo/gemini-pda-arch/releases/tag/packages-cosmo).
