#!/usr/bin/env python3
"""The phone link's headless gate -- ref/device/phone.md. No eyes, no phone, no hardware.

    python3 test/gate/phone-assert.py [-v] [--keep]     (run it as phone-assert.sh)

Generates its driver into its own scratch directory, binds the UDP port, then
launches Pd and reasons about the datagrams that arrived. -v also prints every
decoded datagram; --keep leaves the driver and Pd's console behind.

The port is bound before Pd starts: a UDP connect to a port with nothing
listening survives exactly one datagram (item 114), and the rest are dropped in
silence.
"""
import atexit
import os
import re
import shutil
import socket
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_osc                                                  # noqa: E402
import lib_pd                                                   # noqa: E402
import lib_scratch as S                                         # noqa: E402

decode = lib_osc.decode

PORT = 9995
ROOT = S.ROOT
UNET = os.path.join(ROOT, "Cut It", "u_net.pd")
KEEP = "--keep" in sys.argv
WORK = S.work_dir("phone")
DRIVE = os.path.join(WORK, "drive.pd")

# The coalescer's target. u_net flushes the tempo on a 50 ms tick, so a window of
# T seconds can hold at most 20*T packets, plus edge effects.
LIMIT_HZ = 20.0
HB_HZ = 2.0
ADDRS = {"/cutit/hb", "/cutit/ack", "/mark",
         # what the phone shows: c_steps' state, c_synth's choice and velocity switch, the
         # tempo, u_song's lists, c_melody's state and its loop's place, the one state with
         # no repeat, u_patches' page and patches, u_perform's controls in play, u_sound's
         # sounds and c_sampler's kits
         "/cutit/drums", "/cutit/synth", "/cutit/velocity", "/cutit/tempo",
         "/cutit/melody", "/cutit/here", "/cutit/notes",
         "/cutit/patches", "/cutit/perform", "/cutit/lists", "/cutit/sound", "/cutit/kits",
         "/cutit/once",
         # the driver's taps for the inbound half: u_net's outlets, err, and the presence
         # bus, which re-wire once wrote and must not now
         "/probe/drums", "/probe/synth", "/probe/tempo", "/probe/sections", "/probe/err",
         "/probe/presence", "/probe/patches", "/probe/perform", "/probe/start", "/probe/stop"}
# The state addresses, each sent on a change and again on every heartbeat.
STATE = ("/cutit/drums", "/cutit/synth", "/cutit/velocity", "/cutit/tempo",
         "/cutit/melody", "/cutit/notes", "/cutit/patches",
         "/cutit/perform", "/cutit/lists", "/cutit/sound", "/cutit/kits")
# The OLED's mirror, gone (Brendan, 2026-11-04): u_net reads nothing on disp, so
# none of these may ever leave it.
GONE = ["/cutit/param", "/cutit/status", "/cutit/alert"]
# The TouchOSC layout's pages, gone with it: the app reads the page from /cutit/patches and the
# songs and sections from /cutit/lists, so none of these may leave either.
OLD_PAGES = ["/cutit/mode", "/cutit/sections", "/cutit/songs"]
WINDOWS = ["idle", "dispsweep", "dispother", "tempo", "tpsweep", "idle2", "cmdwire",
           "cmdclear", "cmdfm1", "cmdbogus", "sendoff", "tmon", "sendon", "result",
           "tmoff", "sendoff2", "tmtwice", "tmoff2", "cmdsync", "cmdsnap", "cmdselect",
           "cmdnum", "cmdden", "cmddrunk", "cmdvol", "cmdpitch", "cmdtracklast", "cmdrand",
           "cmdswing", "cmdlast", "cmdchar",
           "cmddrumsnew", "cmdverbtype", "cmdrolled", "cmdsynth", "cmdsynthnew", "cmdtempo", "cmdtemponew", "cmdvel",
           "cmdvelnew", "tmmodeon", "tmmode", "drumstate", "cmdsecsel", "cmdsecnew",
           "cmdsecup", "cmdsecdown", "cmdseclen", "cmdsecdel", "cmdsecname", "cmdsecnew2",
           "cmdsongs", "liststate", "cmdpatches", "cmdperform", "cmdonce", "cmdonce2", "patchstate", "cmdplay", "cmdstop", "done"]


# ------------------------------------------------------------------- collection
def collect():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    sock.bind(("127.0.0.1", PORT))
    sock.settimeout(0.25)

    packets, stop = [], threading.Event()

    def reader():
        while not stop.is_set():
            try:
                data, _ = sock.recvfrom(4096)
            except socket.timeout:
                continue
            except OSError:
                break
            packets.append((time.time(), data))

    th = threading.Thread(target=reader, daemon=True)
    th.start()

    print("listening on 127.0.0.1:%d, launching pd ..." % PORT)
    cap = os.path.join(WORK, "capture.txt")
    # A watchdog for a hang, well past the drive's 66 s: in the suite's parallel run, eight engines' load
    # (2026-11-28) took it past 90 s.
    S.run(cap, 120, "-nogui", "-noaudio", "-nomidi", "-path", "mac-stubs",
          "-path", "Cut It", DRIVE)
    time.sleep(0.4)          # drain anything still in flight
    stop.set()
    th.join(timeout=2)
    sock.close()
    return packets, open(cap, encoding="utf-8", errors="replace").read()


# ----------------------------------------------------------------------- checks
MARK_T = {}     # each window's mark, when it arrived


def windows(packets):
    """Split the stream into [(mark, [(t, addr, args), ...]), ...]."""
    out, cur, name = [], [], None
    for t, data in packets:
        m = decode(data)
        if m is None:
            continue
        addr, args = m
        if addr == "/mark":
            if name is not None:
                out.append((name, cur))
            name, cur = (args[0] if args else "?"), []
            MARK_T[name] = t
        else:
            cur.append((t, addr, args))
    if name is not None:
        out.append((name, cur))
    return out


def reads_disp():
    """u_net's receives of disp, by record: a [r disp] or [receive disp] box."""
    return [r for r in lib_pd.read(UNET)
            if re.match(r"^#X obj -?\d+ -?\d+ (r|receive) disp;$", r)]


def cleanup():
    if KEEP:
        print("kept " + WORK)
    else:
        shutil.rmtree(WORK, ignore_errors=True)


def main():
    sys.stdout.reconfigure(line_buffering=True)
    os.chdir(ROOT)
    S.require_pd()
    S.require("Cut It/u_net.pd")
    os.makedirs(WORK)
    atexit.register(cleanup)
    S.drive("test/gate/phone-assert-drive-gen.py", DRIVE)

    packets, log = collect()
    wins = windows(packets)
    got = {n: rows for n, rows in wins}

    print("\n%d datagrams, %d windows: %s\n"
          % (len(packets), len(wins), ", ".join(n for n, _ in wins)))
    if A.verbose:
        for name, rowset in wins:
            print("  -- %s" % name)
            for t, a, g in rowset:
                print("     %.3f  %s %s" % (t - packets[0][0], a, " ".join(map(str, g))))
        print()

    if not any(a.startswith("/cutit/") for _, a, _ in
               [(t, a, g) for _, rows in wins for t, a, g in rows]):
        print("NO /cutit/* DATAGRAMS AT ALL -- u_net is absent, failed to")
        print("create, or never connected. Pd said:\n")
        print(log)
        return 2

    def rows(win, addr=None):
        r = got.get(win, [])
        return [x for x in r if addr is None or x[1] == addr]

    def span(win):
        r = got.get(win, [])
        return (r[-1][0] - r[0][0]) if len(r) > 1 else 0.0

    # -- the OLED's mirror is gone (Brendan, 2026-11-04) ---------------------
    A.check("⛔ u_net reads nothing on disp: the OLED's traffic is not the phone's",
            not reads_disp(), "u_net still has %s" % reads_disp())
    gone = sorted({a for _, rowset in wins for _, a, _ in rowset if a in GONE})
    A.check("⛔ NOTHING ever leaves as /cutit/param, /cutit/status or /cutit/alert",
            not gone, "saw %s -- the phone copying the OLED again" % gone)
    old = sorted({a for _, rowset in wins for _, a, _ in rowset if a in OLD_PAGES})
    A.check("⛔ nor as /cutit/mode, /cutit/sections or /cutit/songs, which nothing reads",
            not old, "saw %s -- the TouchOSC layout's pages again" % old)

    # -- shape ---------------------------------------------------------------
    seen = sorted({a for _, rowset in wins for _, a, _ in rowset})
    A.check("shape: only known OSC addresses", all(a in ADDRS for a in seen),
            "saw " + ", ".join(seen))
    A.check("shape: all %d windows arrived" % len(WINDOWS),
            [n for n, _ in wins] == WINDOWS, ", ".join(n for n, _ in wins))

    hbs = [g[0] for _, rowset in wins for _, a, g in rowset
           if a == "/cutit/hb" and g]
    A.check("heartbeat counter is strictly monotonic",
            hbs == sorted(hbs) and len(set(hbs)) == len(hbs),
            "%d beats" % len(hbs))

    def args(win, addr):
        return [g for _, a, g in rows(win, addr) if a == addr]

    # -- idle: the heartbeat, and the empty tempo store ------------------------
    for win in ("idle", "idle2"):
        n_hb = len(rows(win, "/cutit/hb"))
        t = span(win) or 2.0
        A.check("%s: heartbeat at ~2 Hz" % win, abs(n_hb / t - HB_HZ) < 0.9,
                "%d beats in %.1f s" % (n_hb, t))
    early = args("idle", "/cutit/tempo")
    A.check("idle: before any BPM the tempo's repeat carries nothing, on every heartbeat",
            len(early) >= 2 and all(g == [] for g in early), early[:4])

    # -- what the OLED is told reaches nothing ---------------------------------
    for win in ("dispsweep", "dispother"):
        extra = sorted({a for _, a, _ in rows(win)} - {"/cutit/hb"} - set(STATE))
        A.check("⛔ %s: disp traffic puts nothing on the wire but the heartbeat's repeats" % win,
                not extra and all(g == [] for g in args(win, "/cutit/tempo")),
                "saw %s, tempo %s" % (extra, args(win, "/cutit/tempo")[:3]))

    # -- the tempo -------------------------------------------------------------
    first = next((t for t, a, g in got.get("tempo", []) if a == "/cutit/tempo" and g == [120.0]),
                 None)
    A.check("tempo: u_tempo's 120 leaves as /cutit/tempo 120 within a tick",
            first is not None and first - MARK_T["tempo"] < 0.12,
            "%s ms after it went in" % (None if first is None
                                        else round((first - MARK_T["tempo"]) * 1000)))
    A.check("tempo: and again on every heartbeat, 120 each time",
            len(args("tempo", "/cutit/tempo")) >= 3
            and all(g == [120.0] for g in args("tempo", "/cutit/tempo")),
            args("tempo", "/cutit/tempo")[:5])
    sw = args("tpsweep", "/cutit/tempo")
    A.check("tpsweep: the sweep reached the wire", len(sw) >= 15, "%d packets" % len(sw))
    A.check("⛔ tpsweep: 401 BPMs coalesced to <= ~20 Hz", len(sw) <= LIMIT_HZ * 2.0 + 20,
            "%d packets for 401 BPMs -- a knob-1 sweep is some 200 a second" % len(sw))
    A.check("tpsweep: TRAILING EDGE -- the last tempo is 400",
            bool(sw) and sw[-1] == [400.0], "got %s" % (sw[-1] if sw else None))
    rep = args("idle2", "/cutit/tempo")
    A.check("idle2: the tempo repeats on the heartbeat, the last value and no other",
            2 <= len(rep) <= 6 and all(g == [400.0] for g in rep), rep)

    # -- the inbound half, window by window -----------------------------------
    # Exact counts: "at least one ack" passes a route that fires every branch.
    def one(win, addr, want, label):
        got_ = args(win, addr)
        A.check("%s: %s" % (win, label), len(got_) == 1 and got_[0] == want,
                "wanted exactly one %s %s, got %s" % (addr, want, got_))

    def none_of(win, addrs, label):
        got_ = {a: args(win, a) for a in addrs}
        A.check("%s: %s" % (win, label), not any(got_.values()),
                "; ".join("%s %s" % (a, v) for a, v in got_.items() if v) or "(silent)")

    CMD = ["/probe/presence", "/probe/drums", "/probe/synth", "/probe/tempo", "/probe/sections",
           "/cutit/ack"]

    for win, cmd in (("cmdwire", "re-wire"), ("cmdclear", "clear-alert"),
                     ("cmdfm1", "test-note m_fm1")):
        none_of(win, CMD, "⛔ %s, a remote-screen button no longer, REACHES NOTHING -- no ack, "
                "no bus, no outlet (Brendan, 2026-11-04)" % cmd)
        A.check("%s: the link was LIVE while it was ignored" % win,
                len(args(win, "/cutit/hb")) >= 2,
                "%d heartbeats in that window" % len(args(win, "/cutit/hb")))
    held = [g for w in ("cmdclear", "cmdfm1") for g in args(w, "/cutit/tempo")]
    A.check("the held state rides through them: the tempo still repeats 400",
            held and all(g == [400.0] for g in held), held[:3])

    # Six malformed commands: two selectors off the list, the test notes of
    # three devices, a bare `404` (route reads it as a float), and a well-formed
    # tempo under another OSC root.
    none_of("cmdbogus", CMD,
            "⛔ SIX WRONG COMMANDS REACH NOTHING AT ALL -- no ack, no bus, no outlet")
    A.check("cmdbogus: the link was LIVE while they were ignored",
            len(args("cmdbogus", "/cutit/hb")) >= 2,
            "%d heartbeats in that window" % len(args("cmdbogus", "/cutit/hb")))

    one("cmddrumsnew", "/probe/drums", ["reload", 2.0],
        "⛔ a drums command u_net has never heard of goes to c_steps whole, to refuse")
    none_of("cmddrumsnew", ["/cutit/ack", "/probe/synth", "/probe/tempo", "/probe/presence"],
            "and is not acknowledged, and reaches nothing else")

    # -- test mode, and the checklist page's two commands ---------------------
    def hb_flags(win):
        return [g[1] if len(g) > 1 else None for g in args(win, "/cutit/hb")]

    for win in ("idle", "cmdclear", "sendoff"):
        f = hb_flags(win)
        A.check("%s: the heartbeat says test mode is off" % win,
                f and all(v == 0 for v in f), f)
    none_of("sendoff", CMD, "⛔ send is no command now: with test mode off it reaches nothing, "
            "and nothing answers")

    one("tmon", "/probe/err", ["warn", "u_net", "test-mode-on"],
        "flipping test mode on warns, so the OLED and the log both say so")
    # A flip sends a heartbeat at once, so the phone turns to its checklists at the tap; the
    # 2 Hz beat alone left it waiting up to half a second.
    for win, flag in (("tmon", 1), ("tmoff", 0)):
        first = next((t for t, a, g in got.get(win, []) if a == "/cutit/hb"
                      and len(g) > 1 and g[1] == flag), None)
        A.check("%s: the heartbeat saying so arrives at once, not at the next beat" % win,
                first is not None and first - MARK_T[win] < 0.06,
                "%s ms after the flip" % (None if first is None
                                          else round((first - MARK_T[win]) * 1000)))
    f = hb_flags("tmmodeon")
    A.check("tmmodeon: test mode on again", f and all(v == 1 for v in f), f)
    f = hb_flags("tmmode")
    A.check("⛔ tmmode: a mode chosen in test mode turns it off, so its page comes back",
            f and all(v == 0 for v in f), f)
    one("tmmode", "/probe/err", ["info", "u_net", "test-mode-off"], "and says so, as a flip does")
    for win in ("tmon", "sendon", "result"):
        f = hb_flags(win)
        A.check("%s: the heartbeat says test mode is on" % win,
                f and all(v == 1 for v in f), f)
    none_of("sendon", CMD, "⛔ nor with it on: nothing from the phone reaches the buses "
            "(Brendan, 2026-11-04)")

    one("result", "/probe/err", ["info", "phone", "tempo-2-pass"],
        "a result is logged as info phone <verdict>")
    one("result", "/cutit/ack", ["result"], "and acknowledged")

    one("tmoff", "/probe/err", ["info", "u_net", "test-mode-off"],
        "flipping it off is logged, and draws nothing")
    f = hb_flags("sendoff2")
    A.check("sendoff2: the heartbeat says test mode is off again",
            f and all(v == 0 for v in f), f)
    none_of("sendoff2", CMD, "and send still reaches nothing")

    one("tmtwice", "/probe/err", ["warn", "u_net", "test-mode-on"],
        "⛔ two flips at once are one: a doubled key press turns test mode on and leaves it")
    f = hb_flags("tmtwice")
    A.check("tmtwice: and the heartbeat says on", f and all(v == 1 for v in f), f)
    one("tmoff2", "/probe/err", ["info", "u_net", "test-mode-off"],
        "a flip after the 300 ms turns it off")
    f = hb_flags("done")
    A.check("done: the heartbeat says off", f and all(v == 0 for v in f), f)

    one("cmdselect", "/probe/drums", ["select", 3.0], "drums select 3 leaves for c_steps")
    none_of("cmdselect", ["/cutit/ack"], "and is not acknowledged: the screens' state says it")
    state = [float(v) for v in [1, 12, 2, 1, 16, 5] + [16] * 14 + [0, 1] + [0] * 14
             + [7, 8, 30, 62] + [0, -6] + [0] * 14 + [0, 7] + [0] * 14 + [0, 40] + [0] * 14]
    sent = args("drumstate", "/cutit/drums")
    A.check("drumstate: c_steps' 88 numbers leave as /cutit/drums, at once and on the heartbeat",
            len(sent) >= 2 and all(g == state for g in sent),
            "%d sent: %s" % (len(sent), sent[:1]))
    # The app's patches and controls in play: each command out its own outlet, whole, and each
    # state back, at once and on the heartbeat, as every other.
    one("cmdpatches", "/probe/patches", ["left", 2.0], "patches left 2 goes to u_patches, whole")
    print("\n--- a press, once ---")
    said = args("cmdonce", "/cutit/once")
    A.check("⛔ a press sent as once: answered with its number", said == [[7.0]], said)
    said = args("cmdonce", "/probe/perform")
    A.check("⛔ ... and through, as if it had come plain", said == [["ctl", 2.0, "melody", "smooth", 0.25]], said)
    A.check("⛔ sent again: answered again, and not through", args("cmdonce2", "/cutit/once") == [[7.0]]
            and not args("cmdonce2", "/probe/perform"), (args("cmdonce2", "/cutit/once"),
                                                         args("cmdonce2", "/probe/perform")))
    one("cmdperform", "/probe/perform", ["ctl", 2.0, "melody", "smooth", 0.5],
        "perform ctl goes to u_perform, whole")
    sent = args("patchstate", "/cutit/patches")
    A.check("⛔ patchstate: u_patches' state leaves as /cutit/patches, at once and on the heartbeat",
            len(sent) >= 2 and all(g == ["drums", "behavior", 1.0] for g in sent), sent[:3])
    sent = args("patchstate", "/cutit/perform")
    A.check("⛔ patchstate: u_perform's leaves as /cutit/perform, at once and on the heartbeat",
            len(sent) >= 2 and all(g == [1.0] for g in sent), sent[:3])
    sent = args("drumstate", "/cutit/synth")
    A.check("⛔ drumstate: c_synth's choice leaves as /cutit/synth fm, at once and on the heartbeat",
            len(sent) >= 2 and all(g == ["fm"] for g in sent), sent[:3])
    sent = args("drumstate", "/cutit/velocity")
    A.check("⛔ drumstate: its velocity switch leaves as /cutit/velocity off, at once and on the "
            "heartbeat", len(sent) >= 2 and all(g == ["off"] for g in sent), sent[:3])
    sent = args("patchstate", "/cutit/kits")
    A.check("⛔ patchstate: c_sampler's kits leave as /cutit/kits, the one playing first, at once and "
            "on the heartbeat", len(sent) >= 2
            and all(g == ["drums", "808x", "drums"] for g in sent), sent[:3])
    early = [g for w in ("idle", "cmdwire", "liststate") for g in args(w, "/cutit/kits")]
    A.check("before c_sampler says anything, the repeats carry no kits",
            early and all(g == [] for g in early), early[:3])
    A.check("done: every state still repeats, so a phone that comes back late catches up",
            min(len(args("done", a)) for a in STATE) >= 2,
            ", ".join("%d" % len(args("done", a)) for a in STATE))
    early = [g for w in ("idle", "cmdwire", "tmmode") for a in ("/cutit/synth", "/cutit/velocity")
             for g in args(w, a)]
    A.check("before c_synth says anything, the repeats carry no choice and no switch",
            early and all(g == [] for g in early), early[:3])

    # -- the songs page's PLAY and STOP (ref/component/songs.md) -------------------
    one("cmdplay", "/probe/start", [], "⛔ transport start is a bang on the start bus")
    one("cmdstop", "/probe/stop", [], "⛔ transport stop is a bang on the stop bus")
    starts = [(w, a) for w in WINDOWS for a in ("/probe/start", "/probe/stop") for _ in args(w, a)]
    A.check("... and nothing else in the run reaches either bus",
            starts == [("cmdplay", "/probe/start"), ("cmdstop", "/probe/stop")], starts)
    none_of("cmdplay", CMD, "and reaches nothing else, unacknowledged: the drums' state says it")

    # -- the sections (ref/component/songs.md) ------------------------------------
    for win, cmd, rest in (("cmdsecsel", "select", [2.0]),
                           ("cmdsecnew", "copy", []), ("cmdsecup", "up", []),
                           ("cmdsecdown", "down", []), ("cmdseclen", "length", [8.0]),
                           ("cmdsecdel", "delete", []), ("cmdsecname", "name", ["verse 2"]),
                           ("cmdsecnew2", "shuffle", [])):
        said = " ".join([cmd] + ["%s" % (("%g" % v) if isinstance(v, float) else v)
                                 for v in rest])
        one(win, "/probe/sections", [cmd] + rest,
            "⛔ sections %s leaves for u_song as %s" % (said, said)
            if cmd in ("name", "shuffle") else "sections %s leaves for u_song" % said)
        none_of(win, ["/cutit/ack"], "and is not acknowledged: u_song refuses it"
                if cmd == "shuffle" else "and is not acknowledged: the lists say it")
        none_of(win, ["/probe/drums", "/probe/synth", "/probe/tempo", "/probe/presence"],
                "and reaches nothing else")

    # -- the songs and setlists (ref/component/songs.md) --------------------------
    cmds = [["songs", "select", 2.0], ["songs", "load"], ["songs", "new"],
            ["songs", "name", "hollow bell"], ["songs", "add"], ["songs", "delete"],
            ["songs", "entry", 3.0], ["songs", "up"], ["songs", "down"],
            ["songs", "starts", "go"], ["songs", "new-set"], ["songs", "remove"],
            ["songs", "set-name", "friday"], ["songs", "shuffle"]]
    heard = args("cmdsongs", "/probe/sections")
    A.check("⛔ cmdsongs: each songs command leaves for u_song as it came, songs in front, in "
            "order, a name with a space one string", heard == cmds,
            "wanted %d, got %d: %s" % (len(cmds), len(heard), heard[:4]))
    none_of("cmdsongs", ["/cutit/ack"], "and none is acknowledged: the lists say it")
    none_of("cmdsongs", ["/probe/drums", "/probe/synth", "/probe/tempo", "/probe/presence"],
            "and they reach nothing else")
    lists_ = [1.0, 2.0, "gig", "friday", 1.0, 2.0, "lantern", "-", "night drive", "loaded",
              2.0, 3.0, "lantern", "-", "night drive", "loaded", "hollow bell", "next bar",
              "night drive", 1.0, 2.0, 0.0, 2.0, 3.0, "intro", 4.0, 0.0] + [0.0] * 8 + [
              "verse 2", 8.0, 1.0] + [0.0] * 8 + ["chorus", 0.0, 0.0] + [0.0] * 8
    sent = args("liststate", "/cutit/lists")
    A.check("⛔ liststate: u_song's lists leave as /cutit/lists, at once and on the heartbeat, "
            "a name with a space one string", len(sent) >= 2 and all(g == lists_ for g in sent),
            "%d sent: %s" % (len(sent), sent[:1]))
    first = next((t for t, a, g in got.get("liststate", [])
                  if a == "/cutit/lists" and g == lists_), None)
    A.check("⛔ liststate: the first of them as u_song says so, not at the next heartbeat",
            first is not None and first - MARK_T["liststate"] < 0.06,
            "%s ms after it went in" % (None if first is None
                                        else round((first - MARK_T["liststate"]) * 1000)))
    early = [g for w in ("idle", "cmdwire", "drumstate") for g in args(w, "/cutit/lists")]
    A.check("before u_song says anything, the repeats carry no lists",
            early and all(g == [] for g in early), early[:3])

    one("cmdsynth", "/probe/synth", ["synth", "strings"], "synth strings leaves for c_synth")
    none_of("cmdsynth", ["/cutit/ack", "/probe/drums", "/probe/tempo", "/probe/presence"],
            "and is not acknowledged -- /cutit/synth says it -- and reaches nothing else")
    one("cmdsynthnew", "/probe/synth", ["synth", "organ"],
        "⛔ a synth u_net has never heard of goes to c_synth whole, to refuse")
    none_of("cmdsynthnew", ["/cutit/ack"], "and is not acknowledged")

    one("cmdtempo", "/probe/tempo", ["tempo", 133.0], "⛔ tempo 133 leaves for u_tempo")
    none_of("cmdtempo", ["/cutit/ack", "/probe/drums", "/probe/synth", "/probe/presence"],
            "and is not acknowledged -- the tempo that comes back says it -- and reaches "
            "nothing else")
    one("cmdtemponew", "/probe/tempo", ["tempo", "fast"],
        "a tempo that is no number goes to u_tempo whole, to refuse as bad-tempo")
    none_of("cmdtemponew", ["/cutit/ack"], "and is not acknowledged")

    one("cmdvel", "/probe/synth", ["velocity", "off"], "⛔ velocity off leaves for c_synth")
    none_of("cmdvel", ["/cutit/ack", "/probe/drums", "/probe/tempo", "/probe/presence"],
            "and is not acknowledged -- /cutit/velocity says it -- and reaches nothing else")
    one("cmdvelnew", "/probe/synth", ["velocity", "loud"],
        "a setting u_net has never heard of goes to c_synth whole, to refuse as bad-velocity")
    none_of("cmdvelnew", ["/cutit/ack"], "and is not acknowledged")

    for win, cmd, rest in (("cmdsync", "sync", []), ("cmdsnap", "snap", []),
                           ("cmdnum", "num", [1.0]), ("cmdden", "den", [-1.0]),
                           ("cmddrunk", "drunk", [30.0]), ("cmdvol", "vol", [3.0, -6.0]),
                           ("cmdpitch", "pitch", [3.0, 7.0]),
                           ("cmdtracklast", "set-track-last", [3.0, 9.0]),
                           ("cmdrand", "randomness", [3.0, 40.0]),
                           ("cmdswing", "set-swing", [62.0]),
                           ("cmdlast", "set-last", [12.0]),
                           ("cmdchar", "char", [3.0, 2.0]),
                           ("cmdverbtype", "verb-type", [2.0]),
                           ("cmdrolled", "rnd-pitch", [3.0, 1.0])):
        said = " ".join([cmd] + ["%g" % v for v in rest])
        one(win, "/probe/drums", [cmd] + rest, "drums %s leaves for c_steps as %s" % (said, said))
        none_of(win, ["/cutit/ack"], "and is not acknowledged: the screens' state says it")
        none_of(win, ["/probe/synth", "/probe/tempo", "/probe/presence"],
                "and reaches nothing else")

    rc = 1 if A.report() else 0
    if rc:
        print("\n--- pd output ---\n" + log)
    return rc


if __name__ == "__main__":
    sys.exit(main())
