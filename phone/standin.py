#!/usr/bin/env python3
"""A stand-in for the Organelle, for the app run in the iOS Simulator.

    python3 phone/standin.py                      answer on 127.0.0.1:9001, send to 127.0.0.1:8001
    python3 phone/standin.py --page patch:2       start on row 2's patch page (perform, songs, patch:<row>, setup:<row>)
    python3 phone/standin.py --port 9101 --app-port 8101    for a second copy, launched with -port 9101 -listen 8101

A Simulator build sends to 127.0.0.1 (Link.host), so it reaches this rather than the rig. This speaks u_net's
side of ref/device/phone.md's wire format: every state the app reads, on each change and every 500 ms, with the
heartbeat; the answer to each press (/cutit/once) and to a line check's verdict (/cutit/ack). It starts from a
song of five patches, one of each behavior, on the performance page, and logs each message the app sends, one
line each, a press once however often the app sends it again.

The states come from the patch's own Lua, run by phone/standin.lua: the page and the patches move as the
instrument moves them (u_patches), and the songs, sounds, controls in play and the one sampler take their presses too.
The generator sends its first state only. Nothing here touches the network beyond 127.0.0.1.
"""
import argparse
import os
import re
import shutil
import socket
import struct
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# The Lua the gates run, as phone/state-at.py finds it.
LUA_BIN = os.environ.get("LUA") or shutil.which("lua5.4") or shutil.which("lua") or "lua"
NUMBER = re.compile(r"^-?(\d+\.?\d*|\.\d+)(e-?\d+)?$")


def pad(b):
    return b + b"\0" * (4 - len(b) % 4)


def encode(path, args):
    tags, body = ",", b""
    for a in args:
        if isinstance(a, (int, float)):
            tags += "f"
            body += struct.pack(">f", float(a))
        else:
            tags += "s"
            body += pad(str(a).encode())
    return pad(path.encode()) + pad(tags.encode()) + body


def decode(data):
    def string(at):
        end = data.index(b"\0", at)
        return data[at:end].decode("utf-8", "replace"), (end // 4 + 1) * 4
    path, at = string(0)
    tags, at = string(at)
    args = []
    for t in tags[1:]:
        if t == "f":
            args.append(struct.unpack(">f", data[at:at + 4])[0])
            at += 4
        elif t == "i":
            args.append(struct.unpack(">i", data[at:at + 4])[0])
            at += 4
        elif t == "s":
            s, at = string(at)
            args.append(s)
        else:
            raise ValueError("tag %r" % t)
    return path, args


def word(a):
    """An atom as Pd prints it: 3, not 3.0."""
    if isinstance(a, float) and a == int(a):
        return str(int(a))
    return str(a)


def atom(w):
    """A word from the Lua as Pd would hold it: a number where it reads as one."""
    if NUMBER.match(w):
        f = float(w)
        return int(f) if f == int(f) else f
    return w


class Rules:
    """phone/standin.lua: a press in, every state out."""

    def __init__(self, page):
        self.lua = subprocess.Popen([LUA_BIN, os.path.join("phone", "standin.lua"), page], cwd=ROOT, text=True,
                                    stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=1)
        self.once = []
        self.states = self.read()

    def read(self):
        """Every state, kept for the heartbeat; a line "!" first is a message sent once, kept in self.once."""
        states = []
        for line in self.lua.stdout:
            line = line.rstrip("\n")
            if line == ".":
                return states
            parts = line.split("\t")
            if parts[0] == "!":
                self.once.append((parts[1], [atom(w) for w in parts[2:]]))
            else:
                states.append((parts[0], [atom(w) for w in parts[1:]]))
        sys.exit("standin: the Lua stopped (phone/standin.lua)")

    def tell(self, words):
        self.lua.stdin.write("\t".join(words) + "\n")
        self.states = self.read()


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--port", type=int, default=9001, help="where the app sends (its -port), 9001")
    ap.add_argument("--app-port", type=int, default=8001, help="where the app listens (its -listen), 8001")
    ap.add_argument("--page", default="perform", help="the page on show at the start")
    opts = ap.parse_args()

    rules = Rules(opts.page)
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("127.0.0.1", opts.port))
    sock.settimeout(0.05)
    app = ("127.0.0.1", opts.app_port)
    print("standin: on 127.0.0.1:%d, sending to 127.0.0.1:%d, page %s" % (opts.port, opts.app_port, opts.page),
          flush=True)

    # What isn't Lua in the patch: c_synth's choice and velocity switch, u_tempo, c_sampler's kits.
    synth, velocity = "fm", "on"
    beat, heard, test_mode = 0, set(), 0

    def send(path, args):
        try:
            sock.sendto(encode(path, args), app)
        except OSError:
            pass  # the app not listening yet

    def everything():
        send("/cutit/hb", [beat, test_mode])
        for path, args in rules.states:
            send(path, args)
        send("/cutit/synth", [synth])
        send("/cutit/velocity", [velocity])
        send("/cutit/tempo", [120])
        send("/cutit/kits", ["drums", "drums"])
        send("/cutit/here", [-1, -1])

    everything()
    due = time.monotonic() + 0.5
    while True:
        try:
            data, _ = sock.recvfrom(65536)
        except socket.timeout:
            data = None
        except OSError:
            data = None  # the app not listening yet: macOS reports a send's refusal on the next receive
        if data:
            try:
                path, args = decode(data)
            except (ValueError, IndexError, struct.error):
                print("%s  ?? %d bytes" % (time.strftime("%H:%M:%S"), len(data)), flush=True)
                continue
            words = [word(a) for a in args]
            stamp = time.strftime("%H:%M:%S") + ".%03d" % (time.time() % 1 * 1000)
            if path != "/cutit":
                print("%s  %s %s (not /cutit: dropped)" % (stamp, path, " ".join(words)), flush=True)
                continue
            if words[:1] == ["once"] and len(words) >= 2:
                # u_once: answered every time, acted on once.
                seq, words = words[1], words[2:]
                send("/cutit/once", [float(seq)])
                if seq in heard:
                    continue
                heard.add(seq)
                print("%s  press  %s" % (stamp, " ".join(words)), flush=True)
                if words[:1] == ["result"]:
                    send("/cutit/ack", ["result"])
                elif words[:2] == ["synth", "fm"] or words[:2] == ["synth", "strings"]:
                    synth = words[1]
                elif words[:1] == ["velocity"] and words[1:2] in (["on"], ["off"]):
                    velocity = words[1]
            else:
                print("%s  send   %s" % (stamp, " ".join(words)), flush=True)
            rules.tell(words)
            for path, args in rules.once:
                send(path, args)
            rules.once = []
            everything()
        if time.monotonic() >= due:
            beat += 1
            everything()
            due += 0.5


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
