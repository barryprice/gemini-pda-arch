Arch Linux ARM on a microSD card for the Gemini PDA, with a mainline Linux 7.3.8 kernel and a Wayland desktop. Your Gemian stays as it is.

**Already installed?** Run `sudo pacman -Syu`. The kernel is the same as in v2.4.0.

## New

- **Apps start faster after a restart.** The first launch after a start read its files from the card in small pieces, which is slow: qutebrowser took 12 to 13 s. Now, at shutdown, the Gemini notes which parts of the system's files are in memory, the ones of the apps you used, and after the next login it reads them back in the background, in big pieces, in about 10 s. qutebrowser opened 20 s after login then started in 5.6 s. What it reads is ordinary file cache, which the kernel gives back as soon as apps need the memory; it is at most 700 MB. It learns from your use: nothing to set up, and a new card starts it on its third start, once the first start has installed the packages. After an update with `pacman`, that start's shutdown notes nothing, since the update filled the cache with files nobody used.

Everything else is as in [v2.4.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.4.0), with each Gemini's own Bluetooth address and faster GPS fixes, [v2.3.2](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.3.2), [v2.3.1](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.3.1), with faster Wi-Fi and the settings that follow the charger, and [v2.3.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.3.0), with the new `gemini` command.

> **This is unfinished software. You use it at your own risk.** It can lose your data, stop working or damage your device, and it comes with no warranty and no promise of support. Back up your Gemini first. Don't rely on it for calls, alarms or anything important.

**[How to install it](https://github.com/ixoo/gemini-pda-arch#install-it).** You need a Gemini with Gemian, a microSD card of 8 GB or more, which is erased, the charger and about half an hour. To undo it, run `sudo ./gemini-install restore` in Gemian.

## What works

Display and touch, the keyboard with its Fn layer, sound, Wi-Fi, Bluetooth audio, the front camera in the browser, GPS under open sky, hardware video decoding, sleep, and updates with `pacman`. The [support matrix](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/HARDWARE_SUPPORT.md) has each one with its limits.

**Not there:** calls, SMS and mobile data, the rear camera if your model has one, WPA3 and company Wi-Fi networks, and an external display.

## Signed, with a post-quantum signature too

The installer and the package list, which holds the checksum of every package, have two signatures: Ed25519, which `pacman` checks, and ML-DSA-87, a post-quantum one. The installer and the installed system want both. [Fingerprints and how to check the installer](https://github.com/ixoo/gemini-pda-arch#signatures). Packages from Arch Linux ARM itself, most of the system, have conventional signatures only.

## What was tested

New in this release, on the author's Gemini, with a trial build of it:

- **Faster starts:** with the trial build, after the file cache was emptied, qutebrowser started in 13.2 s; after the cache was filled back, in 5.5 s, against 4.7 s with everything in memory. With a first version, which read the same kind of list made by opening qutebrowser, foot and mpv, a login with an empty cache, with qutebrowser opened 20 s later, took 12.3 s without it and 5.6 s with it; opened 10 s after login, while the files were still being read, 10.3 s. The notes at shutdown took 4 to 11 s. After `pacman -U`, the shutdown noted nothing, as it should. A real restart was not tried: the Gemini was restarted from its desktop session instead, with the cache emptied by hand.
- **A new card, in the emulated Gemini:** it did not get through the first start's pages: the test's typed commands landed in the page that asks for the city. This release does not change those pages; the same test on v2.4.0's packages was still running when this was written.

[v2.4.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.4.0) says how its Bluetooth address and GPS changes were tested.

Apart from copying the Bluetooth record, the installer has not changed since [v2.3.0](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.3.0), whose notes say how it was tested. It was not run again on a Gemini with these packages. [v2.3.1](https://github.com/ixoo/gemini-pda-arch/releases/tag/v2.3.1) says how its changes were tested.

`boot3` is untried on a real Gemini.

Before v2.1.0, whose installer differs only in the names of the files it uses:

- On the author's Gemini, a Wi-Fi model: the installer from Gemian, the first start with its pages, the desktop, and Gemian again after it, with the right date. It was a trial build of v2.1.0, signed with trial keys and from before the choice of boot partition; its card needed one correction by hand, which the installer now makes itself.
- On a copy of a real Gemian, in a virtual machine: the whole installation, the saving of `boot2`, and `restore`, which put it back byte for byte. The installer refused changed packages, missing signatures and a list without a valid post-quantum signature, and left `boot2` alone. The choice of boot partition, with nine combinations of what the three can hold, ran on stand-ins for them, and on the author's Gemini up to the question about erasing the card.
- In the emulated Gemini: the first start of the card that the installer made, to the desktop, also after the power was cut while the packages installed; then updates, with the same refusals, and the writing of the boot image.
- On the same Gemini: the same kernel patches and the same desktop, in daily use, from a boot image with more debugging options and a card set up by hand.

Details are in the [test record](https://github.com/ixoo/gemini-pda-experiments/tree/main/2026-12-14-gemini-installer). `restore` has run on one real Gemini, after v2.1.0. Never tested on the 4G model, or on any other unit. If you try it, the [testing guide](https://github.com/ixoo/gemini-pda-mainline/blob/main/docs/TESTING_GUIDE.md) says what helps most, and how to report it.

The [packages release](https://github.com/ixoo/gemini-pda-arch/releases/tag/packages) holds the packages and the sources of everything.
