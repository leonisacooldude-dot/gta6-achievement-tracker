#!/usr/bin/env python3
"""Listens to game controllers for the panel. Started by shell.qml.

Says one word a line: guide (the Xbox, PS or home button), and while the panel is open up, down, act, back.
Is told one word a line: hold (the panel has opened: from now on the game doesn't get the controller) and
free. If this program ends, however it ends, the system gives the controller back by itself.

Only devices with a home button and an A button are opened, never a keyboard or mouse.
"""
import fcntl, os, pathlib, select, struct, sys, time

EVENT = struct.Struct("llHHi")
SYN, KEY, ABS = 0, 1, 3
SOUTH, EAST, MODE = 0x130, 0x131, 0x13C
Y, HAT_Y = 0x01, 0x11
STICKS, TRIGGERS, HATS = (0x00, 0x01, 0x03, 0x04), (0x02, 0x05), range(0x10, 0x18)
GRAB = 0x40044590                                       # EVIOCGRAB
FIRST, AGAIN = 0.4, 0.11                                # seconds until a held direction repeats
LOOK = 2                                                # seconds between looks for new controllers


def has(words, bit):
    """A bit of a capability list in sysfs: hex words, the lowest last."""
    words = words.split()[::-1]
    return bit // 64 < len(words) and bool(int(words[bit // 64], 16) >> bit % 64 & 1)


def controllers(root="/sys/class/input"):
    for event in pathlib.Path(root).glob("event*"):
        try:
            keys = (event / "device/capabilities/key").read_text()
        except OSError:
            continue
        if has(keys, MODE) and has(keys, SOUTH):
            yield "/dev/input/" + event.name


class Device:
    """The system's side of a controller."""

    def __init__(self, path):
        self.fd = os.open(path, os.O_RDWR | os.O_NONBLOCK | os.O_CLOEXEC)

    def read(self):
        return os.read(self.fd, EVENT.size * 64)

    def axis(self, code):
        """(value, lowest, highest) or None."""
        data = bytearray(24)
        try:
            fcntl.ioctl(self.fd, 0x80184540 + code, data)       # EVIOCGABS
        except OSError:
            return None
        value, low, high = struct.unpack("6i", data)[:3]
        return (value, low, high) if high > low else None

    def pressed(self):
        data = bytearray(96)
        fcntl.ioctl(self.fd, 0x80604518, data)                  # EVIOCGKEY
        return {i for i in range(0x100, 0x300) if data[i // 8] >> i % 8 & 1}

    def send(self, events):
        """To everybody who has the controller open, as if it came from the controller."""
        os.write(self.fd, b"".join(EVENT.pack(0, 0, *e) for e in events))

    def grab(self, on):
        fcntl.ioctl(self.fd, GRAB, int(on))

    def close(self):
        os.close(self.fd)


class Pad:
    def __init__(self, device):
        self.device, self.held = device, False
        self.ranges = {c: a[1:] for c in (Y, HAT_Y) if (a := device.axis(c))}
        self.old = set()                                # buttons down since before the panel opened
        self.stick = self.hat = self.way = 0            # -1 up, 1 down
        self.centred, self.next = True, 0.0

    def rest(self):
        """The events that let go of everything, so the game doesn't go on with what was held."""
        dev, out = self.device, []
        out += [(KEY, code, 0) for code in sorted(self.old)]
        pulls = dev.axis(0x03) and dev.axis(0x04)       # without a right stick there, 2 and 5 are the stick
        for code in (*STICKS, *TRIGGERS, *HATS):
            if not (a := dev.axis(code)):
                continue
            value, low, high = a
            calm = 0 if low < 0 else low if code in TRIGGERS and pulls else (low + high + 1) // 2
            if abs(value - calm) > (high - low) * 0.02:
                out.append((ABS, code, calm))
        return out + [(SYN, 0, 0)] if out else []

    def hold(self, on):
        if on == self.held:
            return
        if on:
            self.old = self.device.pressed()
            self.stick = self.hat = self.way = 0
            self.centred = False
            if events := self.rest():
                self.device.send(events)
        try:
            self.device.grab(on)
        except OSError:
            pass                                        # somebody else has it to themselves: still usable
        self.held = on
        if not on:
            self.old = set()

    def feed(self, data, now):
        """Events from the controller -> words."""
        words = []
        for i in range(0, len(data) - EVENT.size + 1, EVENT.size):
            _, _, kind, code, value = EVENT.unpack_from(data, i)
            if kind == KEY and value == 0:
                self.old.discard(code)
            elif kind == KEY and value == 1 and code not in self.old:
                if code == MODE:
                    words.append("guide")
                elif self.held and code in (SOUTH, EAST):
                    words.append("act" if code == SOUTH else "back")
            elif kind == ABS and code in self.ranges:
                low, high = self.ranges[code]
                place = (value - low) / (high - low) * 2 - 1
                if code == HAT_Y:
                    self.hat = (place > 0.5) - (place < -0.5)
                else:
                    edge = 0.35 if self.stick else 0.6  # lets go later than it starts
                    self.stick = (place > edge) - (place < -edge)
                    self.centred = self.centred or self.stick == 0
        return words + self.turn(now)

    def turn(self, now):
        """The direction held: once at the start, then again and again."""
        way = (self.hat or (self.stick if self.centred else 0)) if self.held else 0
        if way != self.way:
            self.way, self.next = way, now + FIRST
        elif way and now >= self.next:
            self.next = now + AGAIN
        else:
            return []
        return [{-1: "up", 1: "down"}[way]] if way else []


def main():
    pads, hold, looked = {}, False, -LOOK
    while True:
        now = time.monotonic()
        if now - looked >= LOOK:
            looked = now
            for path in controllers():
                if path not in pads:
                    try:
                        pads[path] = Pad(Device(path))
                        pads[path].hold(hold)
                    except OSError:
                        pads.pop(path, None)            # not ours to read, or gone again
        moving = any(p.way for p in pads.values())
        ready, _, _ = select.select([0, *(p.device.fd for p in pads.values())], [], [], 0.03 if moving else LOOK)
        words = []
        if 0 in ready:
            said = os.read(0, 4096)
            if not said:
                return                                  # the app has closed
            for word in said.decode(errors="replace").split():
                hold = {"hold": True, "free": False}.get(word, hold)
        for path, pad in list(pads.items()):
            try:
                pad.hold(hold)
                data = pad.device.read() if pad.device.fd in ready else b""
                words += pad.feed(data, time.monotonic())
            except BlockingIOError:
                pass
            except OSError:                             # unplugged or asleep
                pad.device.close()
                del pads[path]
        if words:
            print("\n".join(words), flush=True)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
