An early preview of Arch Linux ARM on a microSD card for the Cosmo Communicator, with a mainline Linux 7.4 kernel and the Gemini PDA's desktop. Your Android and Gemian stay as they are.

> **This is unfinished software. You use it at your own risk.** It can lose your data, stop working or damage your device, and it comes with no warranty and no promise of support. Back up your Cosmo first. Don't rely on it for calls, alarms or anything important.

**[How to install it](https://github.com/ixoo/gemini-pda-arch#on-a-cosmo-communicator).** You need a Cosmo with Gemian and a free start slot, the NT36672 screen, a microSD card of 8 GB or more, which is erased, the charger and about half an hour. The bootloader can stay locked. To undo it, run `sudo ./gemini-install restore` in Gemian.

## What works, on the one Cosmo that it was tried on

Display and touch, the keyboard with its Fn layer, the speakers, Wi-Fi, Bluetooth scanning, both cameras with autofocus and flash, GPS under open sky, hardware video decoding of H.264 and HEVC, a charge limit of 80 %, and Japanese typing.

## Known limits

- The SSD2092 screen is not supported: the installer stops there.
- Sleep is switched off, and battery life was not measured.
- The Mobile switch is experimental and off after each start. It has never been tried with a SIM card: with one inside, the modem may join the network.
- No calls, texts or mobile data; no FM radio, fingerprint reader or notices on the cover display.
- Not tried: headphones, a wall charger, Bluetooth audio, HDMI, NFC cards.
- Wi-Fi with WPA3 and company networks don't work.

TO FILL IN BEFORE A RELEASE: how the installer was tested on a Cosmo, and where the kernel's sources are.
