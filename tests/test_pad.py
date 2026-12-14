#!/usr/bin/env python3
import pathlib, sys, tempfile, unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "app"))
import pad as p

ev = lambda *events: b"".join(p.EVENT.pack(0, 0, *e) for e in events)
key = lambda code, value=1: ev((p.KEY, code, value))
up = lambda value: ev((p.ABS, p.Y, value))


class Fake:
    """An Xbox controller: sticks -32768..32767, triggers 0..1023."""
    def __init__(self):
        self.now = {c: 0 for c in (0, 1, 2, 3, 4, 5, 16, 17)}
        self.down, self.did = set(), []
    def axis(self, code):
        if code not in self.now: return None
        return (self.now[code], *((0, 1023) if code in (2, 5) else (-1, 1) if code > 15 else (-32768, 32767)))
    def pressed(self): return set(self.down)
    def send(self, events): self.did.append(events)
    def grab(self, on): self.did.append(on)


class Tests(unittest.TestCase):
    def setUp(self):
        self.dev = Fake(); self.pad = p.Pad(self.dev)

    def test_only_the_home_button_while_closed(self):
        self.assertEqual(self.pad.feed(key(p.SOUTH) + key(p.EAST) + up(-32768), 0), [])
        self.assertEqual(self.pad.feed(key(p.MODE) + key(p.MODE, 0), 0), ["guide"])
        self.assertEqual(self.dev.did, [])

    def test_lets_go_before_it_takes_the_controller(self):
        self.dev.down = {p.MODE, p.SOUTH}; self.dev.now.update({1: -30000, 3: 400, 5: 1023, 17: 1})
        self.pad.hold(True)
        self.assertEqual(self.dev.did, [[(p.KEY, p.SOUTH, 0), (p.KEY, p.MODE, 0), (p.ABS, 1, 0), (p.ABS, 5, 0), (p.ABS, 17, 0), (p.SYN, 0, 0)], True])
        # What was held says nothing until it has been let go.
        self.assertEqual(self.pad.feed(key(p.MODE) + key(p.SOUTH) + up(-30000), 0), [])
        self.assertEqual(self.pad.feed(up(0) + up(-30000) + key(p.SOUTH, 0) + key(p.SOUTH), 1), ["act", "up"])
        self.assertEqual(self.pad.feed(key(p.MODE, 0) + key(p.MODE), 1.1), ["guide"])
        self.pad.hold(False); self.pad.hold(False); self.assertEqual(self.dev.did[2:], [False])
        self.assertEqual(self.pad.feed(key(p.EAST), 9), [])

    def test_nothing_held_nothing_sent(self):
        self.pad.hold(True); self.assertEqual(self.dev.did, [True])
        self.assertEqual(self.pad.feed(key(p.EAST), 0), ["back"])

    def test_repeat(self):
        self.pad.hold(True); hat = lambda v: ev((p.ABS, p.HAT_Y, v))
        self.assertEqual(self.pad.feed(hat(1), 0), ["down"]); self.assertEqual(self.pad.feed(b"", 0.39), [])
        self.assertEqual(self.pad.feed(b"", 0.41), ["down"]); self.assertEqual(self.pad.feed(b"", 0.45), [])
        self.assertEqual(self.pad.feed(b"", 0.53), ["down"]); self.assertEqual(self.pad.feed(hat(-1), 0.54), ["up"])
        self.assertEqual(self.pad.feed(hat(0), 0.6), []); self.assertEqual(self.pad.feed(b"", 9), [])

    def test_a_stick_by_its_edge_doesnt_flutter(self):
        self.pad.hold(True); self.pad.feed(up(0), 0)
        self.assertEqual(self.pad.feed(up(21000), 0), ["down"])
        self.assertEqual(self.pad.feed(up(18000) + up(21000), 0.1), []); self.assertEqual(self.pad.feed(up(5000), 0.2), [])

    def test_never_a_keyboard(self):
        with tempfile.TemporaryDirectory() as d:
            for n, keys in enumerate(("7cdb000000000000 0 0 0 0", "10000 0 ffffffffffffffff fffffffffffffffe", "1000000000000000 0 0 0 0", "0")):
                caps = pathlib.Path(d, f"event{n}/device/capabilities"); caps.mkdir(parents=True); (caps / "key").write_text(keys + "\n")
            self.assertEqual(list(p.controllers(d)), ["/dev/input/event0"])


if __name__ == "__main__":
    unittest.main()
