# SPDX-License-Identifier: MIT
"""Reads directories and files out of an ext4 image, for computers that cannot mount one.

It only reads. The journal is not replayed, as with the mount option noload, so an image taken from a
mounted partition can lack its last few seconds.
"""

import stat
import struct


class Ext4:
    def __init__(self, data):
        self.data = data
        sb = data[1024:2048]
        if len(sb) < 1024 or sb[56:58] != b"\x53\xef":
            raise ValueError("not an ext4 image")
        self.block = 1024 << struct.unpack_from("<I", sb, 24)[0]
        self.per_group, = struct.unpack_from("<I", sb, 40)
        self.inode_size, = struct.unpack_from("<H", sb, 88)
        incompat, = struct.unpack_from("<I", sb, 96)
        # file types, journal to replay, extents, 64 bit, flexible groups, checksum seed
        if incompat & ~0x22c6 or not incompat & 0x40:
            raise ValueError("ext4 features 0x%x are not known here" % incompat)
        self.needs_replay = bool(incompat & 4)
        self.wide = bool(incompat & 0x80)
        self.group_size = struct.unpack_from("<H", sb, 254)[0] if self.wide else 32
        self.groups = (struct.unpack_from("<I", sb, 20)[0] + 1) * self.block

    def part(self, start, size):
        if start < 0 or start + size > len(self.data):
            raise ValueError("a block is outside the image")
        return self.data[start:start + size]

    def inode(self, number):
        group, index = divmod(number - 1, self.per_group)
        entry = self.part(self.groups + group * self.group_size, self.group_size)
        table, = struct.unpack_from("<I", entry, 8)
        if self.wide and self.group_size >= 64:
            table |= struct.unpack_from("<I", entry, 40)[0] << 32
        return self.part(table * self.block + index * self.inode_size, self.inode_size)

    def extents(self, node, depth=0):
        magic, count, _, level = struct.unpack_from("<4H", node)
        if magic != 0xF30A or depth > 5 or 12 + 12 * count > len(node):
            raise ValueError("a file's map is damaged")
        for i in range(count):
            entry = node[12 + 12 * i:24 + 12 * i]
            if level:
                low, high = struct.unpack_from("<IH", entry, 4)
                yield from self.extents(self.part((high << 32 | low) * self.block, self.block), depth + 1)
            else:
                first, length, high, low = struct.unpack("<IHHI", entry)
                if length <= 32768:         # longer means reserved but never written: zeros
                    yield first, length, high << 32 | low

    def content(self, inode):
        size = struct.unpack_from("<I", inode, 4)[0] | struct.unpack_from("<I", inode, 108)[0] << 32
        flags, = struct.unpack_from("<I", inode, 32)
        if size == 0:
            return b""
        if not flags & 0x80000 or size > len(self.data):
            raise ValueError("a file is stored in a way not known here")
        out = bytearray(-(-size // self.block) * self.block)
        for first, length, where in self.extents(inode[40:100]):
            piece = self.part(where * self.block, length * self.block)
            out[first * self.block:first * self.block + len(piece)] = piece
        return bytes(out[:size])

    def entries(self, inode):
        data, at = self.content(inode), 0
        while at + 8 <= len(data):
            number, length, name = struct.unpack_from("<IHB", data, at)
            if length < 8:
                raise ValueError("a directory is damaged")
            text = data[at + 8:at + 8 + name]
            if number and name and text not in (b".", b".."):
                yield text.decode("utf-8", "surrogateescape"), number
            at += length

    def walk(self, path="", number=2, depth=0):
        """(path, modification time, content) for each file, content None for a directory. Links are left out."""
        if depth > 20:
            raise ValueError("directories are too deep")
        for name, child in self.entries(self.inode(number)):
            inode = self.inode(child)
            mode, = struct.unpack_from("<H", inode)
            when, = struct.unpack_from("<I", inode, 16)
            where = path + name
            if "/" in name or "\0" in name:
                raise ValueError("odd name")
            if stat.S_ISDIR(mode):
                yield where, when, None
                yield from self.walk(where + "/", child, depth + 1)
            elif stat.S_ISREG(mode):
                yield where, when, self.content(inode)
