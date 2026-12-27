# SPDX-License-Identifier: MIT
"""The file server that the Cosmo's modem expects, working on a copy of its files.

The modem keeps its settings and calibration in files and asks the main processor for them over CCCI
channel 14. Planet's Android answers with ccci_fsd, straight from the nvdata and protect partitions.
This answers the same requests from a directory that holds a copy, so a mistake or a modem that writes
cannot reach a partition. It contains no vendor code: the behaviour was taken from ccci_fsd's replies
to test messages.

A message is little-endian: 1 << 31 if more pieces follow, its length, the channel, a buffer number,
the operation, then the number of items and each item as length, data and padding to four bytes. A
long message comes in pieces of up to 3456 bytes, each with the first five words repeated.
"""

import codecs
import errno
import fnmatch
import os
import shutil
import struct
import tempfile
import time

import ext4_read

CHANNEL = 14
HEAD = struct.Struct("<5I")
PIECE, LARGEST, MORE = 0xD80, 0x4000, 1 << 31
BUFFERS, HANDLES = 5, 0x81

# Drive letters and where Android has them. Others (W: DSP image, U: logs, T: updates) hold nothing here.
PARTS = {"nvdata": "nvdata", "protect1": "protect_f", "protect2": "protect_s"}
DRIVES = {"Z": "nvdata/md", "X": "protect_f/md", "Y": "protect_s/md", "V": "nvdata/md_cmn"}
EMPTY_DRIVES = "WUT"

READ_ONLY, CREATE, CREATE_ALWAYS = 0x100, 0x10000, 0x20000

PARAM, TOO_MANY, NO_MORE, NOT_FOUND = -2, -5, -6, -9
BAD_HANDLE, DENIED, FAILED, NO_DRIVE = -10, -16, -18, -19
DIRECTORY = 0x10


class Error(Exception):
    def __init__(self, code):
        super().__init__(code)
        self.code = code


def code_of(error):
    return {errno.EMFILE: TOO_MANY, errno.EACCES: DENIED, errno.ENOENT: NOT_FOUND}.get(error.errno, FAILED)


def u32(value):
    return struct.pack("<I", value & 0xFFFFFFFF)


def number(item, offset=0):
    return int.from_bytes(item[offset:offset + 4], "little")


def signed(value):
    return value - (1 << 32) if value >> 31 else value


def text(item):
    """A UTF-16 file name up to its zero."""
    return item[:len(item) & ~1].decode("utf-16-le", "replace").split("\0")[0]


def take(image, target):
    """Copy the modem's files out of the partitions to a new directory target, which appears only when all is
    copied. image(partition) returns a partition's content. Yields (partition, files, whether it was in use)."""
    place = os.path.dirname(target)
    new = tempfile.mkdtemp(dir=place)
    try:
        for part, folder in PARTS.items():
            top, count, seen = os.path.join(new, folder), 0, set()
            os.mkdir(top, 0o700)
            try:
                disk = ext4_read.Ext4(image(part))
                for name, when, content in disk.walk():
                    if name.split("/")[0] not in ("md", "md_cmn"):
                        continue
                    if ".." in name.split("/") or name.lower() in seen:
                        raise ValueError("odd name")
                    seen.add(name.lower())      # a Mac takes names that differ only in case for one
                    path = os.path.join(top, name)
                    if content is None:
                        os.mkdir(path, 0o700)
                    else:
                        with open(path, "xb") as file:
                            file.write(content)
                            file.flush()
                            os.fsync(file.fileno())
                        os.utime(path, (when, when))
                        count += 1
            except ValueError as error:
                raise ValueError("%s: %s" % (part, error)) from None
            yield part, count, disk.needs_replay
        shutil.rmtree(target, ignore_errors=True)
        os.rename(new, target)
    finally:
        shutil.rmtree(new, ignore_errors=True)


# Python would read these from the disk at the first request that needs them, while the modem waits.
codecs.lookup("utf-16-le")
time.localtime()


class Files:
    """Answers requests from `root`, which has nvdata/, protect_f/ and protect_s/ as the partitions do.
    `log` gets one line for each request: names and sizes, never contents.
    The modem crashes if an answer takes seconds, so `root` had better not be on a slow disk."""

    def __init__(self, root, log=lambda line: None):
        self.root, self.log = os.path.realpath(root), log
        self.handles = {}           # number -> file descriptor, or list of entries still to find
        self.pieces = {}            # buffer number -> message so far

    # Messages -------------------------------------------------------------------------

    def receive(self, message):
        """One message from the modem; returns the messages to send back."""
        if len(message) < HEAD.size:
            raise ValueError("short message")
        more, length, channel, buffer, operation = HEAD.unpack_from(message)
        if channel & 0xFFFF != CHANNEL or length != len(message) or buffer >= BUFFERS:
            raise ValueError("not a file request")
        body = self.pieces.pop(buffer, b"") + message[HEAD.size:]
        if len(body) > LARGEST:
            raise ValueError("request too long")
        if more & MORE:
            self.pieces[buffer] = body
            return []
        reply = b"".join(self.answer(operation, body))
        out = []
        for start in range(0, len(reply), PIECE):
            piece = reply[start:start + PIECE]
            last = start + PIECE >= len(reply)
            out.append(HEAD.pack(0 if last else MORE, HEAD.size + len(piece), channel + 1, buffer,
                                 operation | 0xFFFF0000) + piece)
        return out

    def answer(self, operation, body):
        items, offset = [], 4
        try:
            count = number(body)
            if count > 6:
                raise ValueError("too many items")
            for _ in range(count):
                length = number(body, offset)
                if offset + 4 + length > len(body):
                    raise ValueError("item outside its message")
                items.append(body[offset + 4:offset + 4 + length])
                offset += 4 + (length + 3 & ~3)
        except ValueError as error:
            self.log("0x%X: %s" % (operation, error))
            items, operation = [], 0
        name, does = OPERATIONS.get(operation, ("unknown 0x%X" % operation, None))
        try:
            out = does(self, *items) if does else PARAM
        except Error as error:
            out = error.code
        except OSError as error:
            out = code_of(error)
        except TypeError:           # wrong number of items
            out = PARAM
        if isinstance(out, int):
            # Reading and measuring replies keep their shape when they fail.
            out = [out] + {0x1003: [u32(0), b""], 0x1004: [u32(0)], 0x1009: [u32(0)], 0x101F: [u32(0)],
                           0x1012: [bytes(52), b""], 0x1013: [bytes(52), b""]}.get(operation, [])
        out = [u32(item) if isinstance(item, int) else item for item in out]
        self.log("%s%s: %s" % (name, self.described(operation, items),
                               signed(number(out[0])) if out else "done"))
        yield u32(len(out))
        for item in out:
            yield u32(len(item)) + item + bytes(-len(item) % 4)

    @staticmethod
    def described(operation, items):
        if operation in NAMED and items:
            return " " + " ".join(text(item) for item in items[:NAMED[operation]])
        return " " + " ".join("%d" % number(item) if len(item) == 4 else "(%d bytes)" % len(item)
                              for item in items) if items else ""

    # Names ----------------------------------------------------------------------------

    def path(self, name):
        """Where a name such as Z:\\NVRAM\\x is, always inside the root."""
        name = name.replace("\\", "/")
        drive, colon, rest = name.partition(":")
        if ".." in rest:
            raise Error(DENIED)
        if not colon or drive not in DRIVES:
            raise Error(NOT_FOUND if colon and len(drive) == 1 and drive in EMPTY_DRIVES else NO_DRIVE)
        path = os.path.normpath(os.path.join(self.root, DRIVES[drive], rest.lstrip("/")))
        real = os.path.join(os.path.realpath(os.path.dirname(path)), os.path.basename(path))
        if not (real + "/").startswith(self.root + "/") or os.path.islink(real):
            raise Error(DENIED)
        return path

    def new_handle(self, value):
        for handle in range(1, HANDLES):
            if handle not in self.handles:
                self.handles[handle] = value
                return handle
        if isinstance(value, int):
            os.close(value)
        raise Error(TOO_MANY)

    def file(self, item):
        value = self.handles.get(number(item))
        if not isinstance(value, int):
            raise Error(BAD_HANDLE)
        return value

    # Operations -----------------------------------------------------------------------

    def open(self, name, flags):
        flags = number(flags)
        if flags & CREATE_ALWAYS:
            mode = os.O_RDWR | os.O_CREAT | os.O_TRUNC
        elif flags & CREATE:
            mode = os.O_RDWR | os.O_CREAT
        else:
            mode = os.O_RDONLY if flags & READ_ONLY else os.O_RDWR
        return self.new_handle(os.open(self.path(text(name)), mode | os.O_NOFOLLOW, 0o600))

    def seek(self, handle, offset, whence):
        fd = self.file(handle)
        if number(whence) > 2:
            return PARAM
        return os.lseek(fd, signed(number(offset)), number(whence))

    def read(self, handle, size):
        data = os.read(self.file(handle), min(number(size), LARGEST - 64))
        return [0, len(data), data]

    def write(self, handle, data, size):
        return [0, os.write(self.file(handle), data[:number(size)])]

    def close(self, handle):
        fd = self.file(handle)
        del self.handles[number(handle)]
        os.close(fd)
        return 0

    def close_all(self):
        for value in self.handles.values():
            if isinstance(value, int):
                os.close(value)
        self.handles.clear()
        return 0

    def make_directory(self, name):
        os.mkdir(self.path(text(name)), 0o700)
        return 0

    def remove_directory(self, name):
        os.rmdir(self.path(text(name)))
        return 0

    def file_size(self, handle):
        return [0, os.fstat(self.file(handle)).st_size]

    def folder_size(self, name, _flags):
        """In whole blocks of 4 KiB."""
        path = self.path(text(name))
        if not os.path.isdir(path):
            os.stat(path)
            return PARAM
        total = 0
        for place, _, names in os.walk(path):
            total += sum((os.stat(os.path.join(place, n)).st_size + 4095) // 4096 * 4096 for n in names)
        return total

    def rename(self, old, new):
        os.rename(self.path(text(old)), self.path(text(new)))
        return 0

    def move(self, old, new, flags):
        """ccci_fsd copies for flag 1, leaves the old file in place, and refuses the rest."""
        flags, source, target = number(flags), self.path(text(old)), self.path(text(new))
        if source == target or not flags & 3 or flags > 3:
            return PARAM
        if not flags & 1:
            return FAILED
        if os.path.isdir(source):
            return -1
        with open(source, "rb") as file:
            data = file.read()
        with open(target, "wb") as file:
            file.write(data)
        return 0

    def count(self, name, _flags):
        """ccci_fsd returned 0 for every directory tried."""
        path = self.path(text(name))
        os.stat(path)
        return 0 if os.path.isdir(path) else PARAM

    def disk_info(self, name, _flags):
        self.path(text(name))
        return [0, bytes(84)]

    def delete(self, name):
        os.unlink(self.path(text(name)))
        return 0

    def attributes(self, name):
        path = self.path(text(name))
        os.stat(path)
        return DIRECTORY if os.path.isdir(path) else 0

    def entry(self, path):
        """A FAT directory entry with an empty short name, then 20 zero bytes."""
        stat = os.stat(path)
        folder = os.path.isdir(path)
        t = time.localtime(stat.st_mtime)
        clock = t.tm_hour << 11 | t.tm_min << 5 | t.tm_sec // 2
        day = max(t.tm_year - 1980, 0) << 9 | t.tm_mon << 5 | t.tm_mday
        size = 4096 if folder else stat.st_size
        return bytes(11) + struct.pack("<BBBHHHHHHHI", DIRECTORY if folder else 0, 1, 0, clock, day, 0, 0,
                                       clock, day, 0, size) + bytes(20)

    def next_entry(self, found):
        while found:
            path = found.pop(0)
            if os.path.exists(path):
                return [self.entry(path), (os.path.basename(path) + "\0").encode("utf-16-le")]
        raise Error(NO_MORE)

    def find_first(self, name, needed, _mask, _size):
        path = self.path(text(name))
        place, pattern = os.path.split(path)
        found = [os.path.join(place, n) for n in sorted(os.listdir(place)) if fnmatch.fnmatchcase(n, pattern)]
        if needed[:1] and needed[0] & DIRECTORY:
            found = [p for p in found if os.path.isdir(p)]
        first = self.next_entry(found)
        return [self.new_handle(found)] + first

    def search(self, handle):
        value = self.handles.get(number(handle))
        if not isinstance(value, list):
            raise Error(BAD_HANDLE)
        return value

    def find_next(self, handle, _size):
        return [0] + self.next_entry(self.search(handle))

    def find_close(self, handle):
        self.search(handle)
        del self.handles[number(handle)]
        return 0

    def nothing(self, *_items):
        return 0

    def delete_files(self, name, flags):
        """Empties a directory of its files (4). ccci_fsd does nothing for 0x10; the rest is not known."""
        flags, path = number(flags), self.path(text(name))
        if flags not in (4, 0x10):
            return PARAM
        if flags == 0x10:
            return 0
        os.stat(path)
        if not os.path.isdir(path):
            return PARAM
        names = [os.path.join(path, n) for n in sorted(os.listdir(path))]
        files = [n for n in names if os.path.isfile(n)]
        for file in files:
            os.unlink(file)
        return len(files)

    def cluster_size(self, drive):
        return 4096 if chr(number(drive) & 0xFF) in DRIVES else -4

    def no_otp(self, *_items):
        return [-12, 0]

    def read_at_once(self, name, request):
        """Open, measure, seek, read and close in one request; bits 0 to 4 of the first word choose."""
        steps, flags, offset, whence, size = (number(request, o) for o in (0, 12, 20, 24, 32))
        done, result, length, data = 0, 0, 0, b""
        try:
            handle = self.open(name, u32(flags))
        except (Error, OSError) as error:
            result = error.code if isinstance(error, Error) else code_of(error)
            return [u32(0) + u32(result), 0, 0, b""]
        fd, seeked = self.handles.pop(handle), False
        try:
            done = 1
            if steps & 2:
                length, done = os.fstat(fd).st_size, done | 2
            if steps & 4:
                if whence > 2:
                    return [u32(done) + u32(PARAM), length, 0, b""]
                os.lseek(fd, signed(offset), whence)
                done |= 4
            seeked = True
            if steps & 8:
                data, done = os.read(fd, min(size, LARGEST - 128)), done | 8
        except OSError as error:
            return [u32(done) + u32(code_of(error)), length, -1 if seeked and steps & 8 else 0, b""]
        finally:
            os.close(fd)
        # ccci_fsd reports no steps when the modem forgot to ask for the close.
        return [u32(done | 16 if steps & 16 else 0) + u32(result), length, len(data), data]


OPERATIONS = {
    0x1001: ("open", Files.open), 0x1002: ("seek", Files.seek), 0x1003: ("read", Files.read),
    0x1004: ("write", Files.write), 0x1005: ("close", Files.close), 0x1006: ("close all", Files.close_all),
    0x1007: ("make directory", Files.make_directory), 0x1008: ("remove directory", Files.remove_directory),
    0x1009: ("size", Files.file_size), 0x100A: ("folder size", Files.folder_size),
    0x100B: ("rename", Files.rename), 0x100C: ("move", Files.move), 0x100D: ("count", Files.count),
    0x100E: ("disk info", Files.disk_info), 0x100F: ("delete", Files.delete),
    0x1010: ("attributes", Files.attributes), 0x1012: ("find first", Files.find_first),
    0x1013: ("find next", Files.find_next), 0x1014: ("find close", Files.find_close),
    0x1015: ("lock", Files.nothing), 0x1018: ("delete files", Files.delete_files),
    0x1019: ("clear disk flag", Files.nothing), 0x101B: ("cluster size", Files.cluster_size),
    0x101C: ("set disk flag", Files.nothing), 0x101F: ("OTP size", Files.no_otp),
    0x1022: ("read at once", Files.read_at_once),
}
# How many of the first items are names, for the log.
NAMED = {0x1001: 1, 0x1007: 1, 0x1008: 1, 0x100A: 1, 0x100B: 2, 0x100C: 2, 0x100D: 1, 0x100E: 1, 0x100F: 1,
         0x1010: 1, 0x1011: 1, 0x1012: 1, 0x1018: 1, 0x1019: 1, 0x1021: 1, 0x1022: 1}
