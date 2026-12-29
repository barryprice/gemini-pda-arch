Arch Linux ARM on a microSD card, with a mainline Linux 7.4 kernel and a Wayland desktop. **It now works on both devices: the Gemini PDA and the Cosmo Communicator.** Your Gemian stays as it is, and so does Android on a Cosmo.

**Already installed on a Gemini?** Run `sudo pacman -Syu`, switch the Gemini off, and start it as always: hold the side key throughout, and press Esc until it vibrates. You get a new kernel and nearly everything below. If something is wrong afterwards, [go back to the kernel before it](https://github.com/ixoo/gemini-pda-arch#if-a-new-kernel-doesnt-start).

> **This is unfinished software. You use it at your own risk.** It can lose your data, stop working or damage your device, and it comes with no warranty and no promise of support. Back up your device first. Don't rely on it for calls, alarms or anything important.

**[How to install it](https://github.com/ixoo/gemini-pda-arch#install-it).** The steps are the same for both. You need a Gemini or a Cosmo with Gemian, a microSD card of 8 GB or more, which is erased, the charger and about half an hour. To undo it, run `sudo ./gemini-install restore` in Gemian.

## New for the Cosmo

- **The Cosmo Communicator.** The same installer sees which device it runs on, and gives the Cosmo its own kernel and setup. The desktop, the keys and the `gemini` commands are the Gemini's.

## New for the Gemini

- **Wi-Fi:** WPA3-Personal, protected management frames, roaming between access points, radar channels on 5 GHz, and quicker answers on a quiet link. From Vasilis Papavasiliou and ozero.
- **Wi-Fi on a Gemini without a factory address:** the larger calibration record that some have is taken, and one that holds no address gets a fixed one of its own. Found by Barry Price.
- **The SSD2092 screen that some Geminis have works,** touch included. Its owner reported that for v2.5.0; the warnings about it are gone.
- **GPS** uses GLONASS satellites as well.
- **Japanese:** the setup and the desktop in Japanese, typing with conversion, and the print of your keys drawn on the page where you choose them. You can have Japanese keys with an English desktop.
- **Kept from now on:** the boot image that an update replaces, in `/var/lib/gemini/boot-previous.img`.
- **Experimental: mobile data on the Gemini 4G (X25),** by ozero, on work by georgewhewell and hzykiss. The installer asks whether to load the modem's driver, and no is the default; a Gemini that is already installed stays without it until you [turn it on](https://github.com/ixoo/gemini-pda-arch#gemini-4g-x25-modem). It ran on one Gemini 4G with Linux 7.3.8, and **not yet with the Linux 7.4 in this release: 4G owners wanted.** Switching mobile data off switches the radio off; the modem itself stays on until you restart, and the Gemini doesn't sleep as deeply until then. No calls, SMS or SIM PIN.

## New for both

- **The installer** says more clearly what it does, and no longer shows warnings that need no answer.
- **One set of packages** for nearly everything, so that the Gemini and the Cosmo get the same fixes at the same time.

## What works

**On the Gemini:** display and touch, the keyboard with its Fn layer, sound, Wi-Fi, Bluetooth audio, the front camera in the browser, GPS under open sky, hardware video decoding, sleep, a charge limit of 80 %, and updates with `pacman`. The [support matrix](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/HARDWARE_SUPPORT.md) has each one with its limits. Not there: calls, SMS, the rear camera if your model has one, company Wi-Fi networks, and an external display.

**On the Cosmo:** display and touch, the keyboard with its Fn layer, the speakers, Wi-Fi, both cameras, GPS under open sky, hardware video decoding, a charge limit of 80 %, and Japanese typing. Not there: calls, SMS and mobile data, **sleep**, **the SSD2092 screen that some have (the installer stops there)**, FM radio, the fingerprint reader, WPA3 and company Wi-Fi networks. A switch for the modem is there, experimental and off. [All of it](https://github.com/ixoo/gemini-pda-arch#on-the-cosmo).

## Known problems

- **Both: don't touch the keys during the start.** With a key pressed, the device stays in a small rescue shell, on purpose. Type `poweroff` there and start again.
- **Cosmo: no calls.** The earpiece is silent, and the modem has only run without a SIM card.
- **Cosmo: no sleep.** It is switched off, so switch the Cosmo off when you put it away. Battery life was not measured.
- **Cosmo: the USB network to a computer can stop** after a short break in the connection. Unplug the cable and plug it in again, sometimes more than once. A fix is planned for the next update. Wi-Fi isn't affected.
- **Gemini 4G:** mobile data was not tried with this kernel, and is off unless you turn it on.
- **Gemini: if the new kernel doesn't start,** start Gemian, without the side key, and [go back to the one before it](https://github.com/ixoo/gemini-pda-arch#if-a-new-kernel-doesnt-start). You don't need a computer, only the page on another screen.

## Signed, with a post-quantum signature too

The installer and each device's package list, which holds the checksum of every package, have two signatures: Ed25519, which `pacman` checks, and ML-DSA-87, a post-quantum one. The installer and the installed system want both. [Fingerprints and how to check the installer](https://github.com/ixoo/gemini-pda-arch#signatures). Packages from Arch Linux ARM itself, most of the system, have conventional signatures only.

## What was tested

- **On one Cosmo,** with the NT36672 screen and Planet's bootloader still locked: the installer from Gemian, the first start with its pages, the desktop, `restore`, and then Gemian and Android again. It was a trial build, signed with trial keys. The packages of this release were then installed on it as an update, and it started normally once, in 17 s, with no failed service and no new kernel message. Measured there, without anyone watching or listening: both cameras, a 720p video with sound, Bluetooth, the start and stop of the GPS service, and five minutes of all eight cores at work, held at 77 to 80 °C. Giving the free start slot its name was tried on a copy of a partition table only: that Cosmo's had it already.
- **The Cosmo's modem,** without a SIM card: 20 short starts in a row, among them some with fresh settings, after a full power-off and after a sleep of 60 s. No crash. With a SIM card nothing was tried.
- **On the author's Gemini,** a model with Wi-Fi only: the installer's questions, in Gemian. Then the update from v2.5.0, the way back to it, and the update again: all packages and the boot image were replaced each time, and after going back no setting differed. The new kernel started, with the desktop, the graphics chip, touch, keyboard, sound card, camera and Wi-Fi found, no failed service, and no kernel error that v2.5.0 didn't have. It slept for one minute, woke by itself and was back on Wi-Fi. Once in ten hours the microSD card stopped answering for a moment and came back by itself, without a read or write error; whether that is the new kernel or the card isn't known.
- **A new Gemini card** was only started in an emulator, not on a real Gemini.
- **The Wi-Fi changes and mobile data** were tested by their authors on Gemini 4Gs with Linux 7.3.8, not with 7.4.
- **Not tried:** a Gemini 4G with this release, and the SSD2092 screen with this kernel.

If you try it, the [testing guide](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/TESTING_GUIDE.md) says what helps most, and how to report it.

The packages and the sources of everything are in the releases [packages](https://github.com/ixoo/gemini-pda-arch/releases/tag/packages), the Gemini's, and [packages-cosmo](https://github.com/ixoo/gemini-pda-arch/releases/tag/packages-cosmo).
