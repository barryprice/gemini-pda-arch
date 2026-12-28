#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Compose the Cosmo Communicator's boot image, for its MAINLINE partition.

The kernel, its device tree and its modules come from a linux-cosmo package, the RAM root's base from
release/build-parent.sh, and the init from release/, as in the Gemini's public image
(compose-station.py --public). All modules go in, since the card's system loads them from here.
There are no keys, no SSH and no firmware in it.

usage: compose-cosmo.py PACKAGE PARENT_INITRAMFS TOOLS OUTPUT_DIR
"""
import hashlib
import json
import lzma
import runpy
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
station = runpy.run_path(str(HERE/'build-station-initramfs.py'))
DIR, FILE, CONSOLE = station['DIR'], station['FILE'], station['CONSOLE']
# boot-write and gemini-install know our images by this name.
NAME = 'cosmo-arch'
# fbcon: the panel is used turned. cma: the cameras' buffers. The two ignore_unused keep the clocks
# and the regulators that the bootloader left on for hardware without a driver yet. pd_ignore_unused
# must stay out: with it the Cosmo refuses to sleep. slab_debug, slab_max_order: the bootloader puts
# debugging values for both before our part, which triple small allocations; the last ones win.
# g_ether: a computer on the USB cable sees the same network card at every start, not a new one each time.
CMDLINE = ('bootopt=64S3,32N2,64N2 cma=256M console=tty0 clk_ignore_unused regulator_ignore_unused '
           'fbcon=rotate:3 fbcon=font:TER16x32 loglevel=3 panic=10 '
           'slab_debug=- slab_max_order=3 '
           'g_ether.dev_addr=42:00:15:19:83:01 g_ether.host_addr=42:00:15:19:83:00')
# The bootloader's limits: the partition, the memory it keeps for the RAM root, and the command line.
SLOT, RAMDISK_MAX, CMDLINE_MAX = 32 << 20, 16 << 20, 511
# What the init and the card's system cannot do without.
CONFIG = ['CONFIG_MODULES=y', 'CONFIG_EXT4_FS=y', 'CONFIG_MMC_MTK=y', 'CONFIG_RD_XZ=y', 'CONFIG_DEVTMPFS=y',
          'CONFIG_TMPFS=y', 'CONFIG_DRM_FBDEV_EMULATION=y', 'CONFIG_WATCHDOG_HANDLE_BOOT_ENABLED=y',
          'CONFIG_CRYPTO_USER_API_HASH=y', 'CONFIG_CRYPTO_USER_API_SKCIPHER=y', 'CONFIG_KEY_DH_OPERATIONS=y']


def sha(data):
    return hashlib.sha256(data).hexdigest()


def ramdisk(parent, modules, builtin, tools, release):
    files = {n: (m.mode, m.data) for n, m in station['parse_newc'](Path(parent).read_bytes()).items()}
    private = [n for n, (mode, _) in files.items() if not mode & DIR and n.startswith(('lib/', 'etc/dropbear', 'root/'))]
    assert not private, ('a public parent holds', private)
    first = HERE/'release'
    files['init'] = (FILE | 0o755, (first/'init').read_bytes())
    # backlight-policy knows the Gemini's backlight, keyboard and CPUs only, and remote-shell its USB address
    # and serial switch.
    inittab = [line for line in (first/'inittab').read_text().splitlines(True)
               if 'backlight-policy' not in line and 'remote-shell' not in line]
    files['etc/inittab'] = (FILE | 0o644, ''.join(inittab).encode())
    files['etc/profile'] = (FILE | 0o644, (first/'profile').read_bytes())
    files['etc/passwd'] = (FILE | 0o644, b'root:x:0:0:root:/root:/bin/sh\n')
    files['etc/shells'] = (FILE | 0o644, b'/bin/sh\n')
    for name in ['console-shell', 'setterm']:
        files['bin/' + name] = (FILE | 0o755, (HERE/'initramfs'/name).read_bytes())
    files['bin/flash-boot'] = (FILE | 0o755, (HERE.parent/'packages/gemini-boot/flash-boot').read_bytes())
    for name in ['regulatory.db', 'regulatory.db.p7s']:
        files['lib/firmware/' + name] = (FILE | 0o644, (Path(tools)/name).read_bytes())
    # The Cosmo's keys are the Gemini's.
    mode, keymap = files['etc/gemini-us.bkeymap']
    files['etc/gemini-us.bkeymap'] = (mode, station['console_switch_keys'](keymap))
    for name in ['card', 'newroot', 'tmp', 'lib/modules', 'lib/modules/' + release]:
        files[name] = (DIR | 0o755, b'')
    for module in modules:
        name = f'lib/modules/{release}/{module.name}'
        assert name not in files, ('two modules have the name', module.name)
        files[name] = (FILE | 0o644, module.read_bytes())
    # What is built in, so that modprobe finds it there instead of reporting it missing.
    for path in builtin:
        files[f'lib/modules/{release}/{path.name}'] = (FILE | 0o644, path.read_bytes())
    files[CONSOLE[0]] = (CONSOLE[1], b'')
    for name in files:
        folder = name.rpartition('/')[0]
        assert not folder or files.get(folder, (0,))[0] & DIR, ('no directory for', name)
    archive = station['newc'](sorted((n, mode, data) for n, (mode, data) in files.items()))
    data = subprocess.run(['xz', '--format=xz', '--check=crc32', '-9e', '--threads=1', '-c'],
                          check=True, capture_output=True, input=archive).stdout
    assert lzma.decompress(data) == archive
    return data


def main(package, parent, tools, output):
    package, output = Path(package), Path(output)
    config = (package/'kernel.config').read_text().splitlines()
    missing = [line for line in CONFIG if line not in config]
    assert not missing, ('the kernel lacks', missing)
    modules = sorted(package.glob('modules/lib/modules/*/**/*.ko'))
    releases = {m.parts[m.parts.index('modules') + 3] for m in modules}
    assert len(releases) == 1, releases
    release = releases.pop()
    builtin = [package/'modules/lib/modules'/release/name for name in ['modules.builtin', 'modules.builtin.modinfo']]
    dtb = package/'dtbs/mediatek/cosmo-full.dtb'
    assert b'__symbols__' in dtb.read_bytes(), "the bootloader's overlay needs the device tree's symbols"
    assert len(CMDLINE) <= CMDLINE_MAX
    # Voltages measured on one Cosmo may be too low for another: they go in that one's /etc/gemini/boot-options.
    assert 'cosmo_cpu_voltages' not in CMDLINE
    output.mkdir(mode=0o700)
    ram = output/'initramfs.img'
    ram.write_bytes(ramdisk(parent, modules, builtin, tools, release))
    assert ram.stat().st_size <= RAMDISK_MAX, ram.stat().st_size
    boot = output/'boot.img'
    subprocess.run([sys.executable, str(HERE/'tools/build-android-boot-v0.py'),
                    '--kernel', str(package/'Image.gz'), '--ramdisk', str(ram), '--dtb', str(dtb),
                    '--name', NAME, '--cmdline', CMDLINE,
                    '--kernel-addr', '0x40080000', '--ramdisk-addr', '0x55000000',
                    '--second-addr', '0x40f00000', '--tags-addr', '0x54000000',
                    '--output', str(boot)], check=True, stdout=subprocess.DEVNULL)
    raw = boot.read_bytes()
    assert len(raw) <= SLOT, len(raw)
    padded = output/'mainline-padded.img'
    padded.write_bytes(raw + bytes(SLOT - len(raw)))
    record = {'release': release, 'cmdline': CMDLINE, 'image_gz_sha256': sha((package/'Image.gz').read_bytes()),
              'dtb_sha256': sha(dtb.read_bytes()), 'modules': len(modules), 'initramfs_bytes': ram.stat().st_size,
              'initramfs_sha256': sha(ram.read_bytes()), 'boot_img_bytes': len(raw),
              'mainline_sha256': sha(padded.read_bytes())}
    (output/'cosmo.json').write_text(json.dumps(record, indent=2) + '\n')
    print(json.dumps(record, indent=2))


if __name__ == '__main__':
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
