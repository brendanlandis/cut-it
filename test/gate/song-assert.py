#!/usr/bin/env python3
"""The song store's analyzer -- ref/component/songs.md. Reads the first run's capture on stdin.

    song-assert.py [-v] --seed SONG --state DIR --after DIR --reload CAPTURE
                   --legacy DIR --legacy-seed LINE --songs CAPTURE --songs-state DIR
                   --songs-reload CAPTURE  < capture

It asserts on what leaves the patch and what lands on disk: the state bus, where a section starting
restores its parts; the tempo bus; the program changes, as the synths' layers send them, of which a
section sends none since its programs went (2026-11-28); the
Launchpad's frames, for the top row and the next arrow; the lists u_net sends the phone, for the
unsaved flag its save and discard follow; the stop bus; and the songs' files and their index.

  the play run    a song of three sections saved, booted on the drum page: section 1 starts at load;
                  stopped, a top-row button starts its section at once, every part; a
                  change is unsaved; the phone's revert and save; playing, a section with a
                  length hands over by itself on its own step 1; a section pressed is queued,
                  blinks, and starts when the pattern comes round; the arrows; a dark button
  the reload      what the first run left: the draft comes back, unsaved; revert
  the legacy run  a state directory from before sections: the auto file's pattern and synth
                  become section 1's, and the auto file lets the old keys go
  the songs run   three songs and a setlist saved: the Organelle's keys load songs, at once
                  when stopped and at the next bar while playing; a song left keeps its draft;
                  the next arrow blinks while one waits
  the songs reload  what the songs run left, booted again as a power cut leaves it: the song
                  loaded loads, and a song left with a change comes back with it, unsaved
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_grid as G                                           # noqa: E402

TAG = "SONG"
WINDOWS = ["LOADED", "PRESS-STOPPED", "EDIT", "REVERT", "EDIT-2", "SAVE", "PLAY", "HANDOVER",
           "QUEUE", "AT-LOOP", "STOP", "FORWARD", "BACK", "EMPTY-BUTTON", "FINAL-EDIT", "FLUSHED"]
RELOAD_WINDOWS = ["LOADED", "REVERT", "FLUSHED"]
SONGS_WINDOWS = ["LOADED", "KEY-STOPPED", "EDIT", "KEY-BACK", "PLAY", "KEY-BAR", "AT-BAR", "NEXT",
                 "BACK", "NEXT-AGAIN", "AT-NEXT-BAR", "KEY-STOP", "KEY-PAST", "FLUSHED"]
SONGS_RELOAD_WINDOWS = ["LOADED", "KEY-2", "DONE"]
FM, STRINGS = 49, 33            # the FM-1's and the Streichfett's Pd channels, args 5 and 4
PARTS = ["drums", "synth", "tempo", "velocity"]
# What a section started with no patches is given: the starting three, the other five rows empty. Five atoms
# a row, the last two the patch's engine and its color, 0 for none (u_patches' R.line).
SEEDED_PATCHES = ("drums sequencer sampler 1 1 chords harmony strings 1 2 melody melody fm 1 3".split()
                  + ["-", "-", "-", "0", "0"] * 5)
# While the transport runs the tempo waits for step 1, so it comes after the rest.
PARTS_RUNNING = ["drums", "synth", "velocity", "tempo"]
# The top row's eight, as g_grid paints them: dark, an arrow (palette 1), a section, the one
# playing.
DARK, ARROW, SEC, ON = 0, 1, G.SECTION_DIM, G.SECTION_ON


def args():
    p = argparse.ArgumentParser()
    for k in ("--seed", "--state", "--after", "--reload", "--legacy", "--legacy-seed", "--songs",
              "--songs-state", "--songs-reload"):
        p.add_argument(k, required=True)
    p.add_argument("-v", action="store_true")
    return p.parse_args()


def song(path):
    """A song file as [(name, length, {key: [atoms]})], or None."""
    try:
        lines = open(path, encoding="utf-8").read().splitlines()
    except IOError:
        return None
    out = []
    for ln in lines:
        w = ln.split()
        if not w:
            continue
        if w[0] == "section":
            out.append((" ".join(w[3:]), int(w[2]), {}))
        elif w[0] != "song" and out:
            out[-1][2][w[0]] = w[1:]
    return out


def restores(evs):
    return [e[1][1:] for e in evs if e[0] == "STATE" and e[1][:1] == ["restore"]]


def section_keys(evs):
    """The keys of the restores a section starting sent: the song's, never u_state's mode."""
    return [r[0] for r in restores(evs) if r[0] in PARTS]


def tempos(evs):
    return [float(e[1][0]) for e in evs if e[0] == "TEMPO" and e[1]]


def programs(evs):
    return [(int(e[1][0]), int(e[1][1])) for e in evs if e[0] == "PGMOUT"]


def errs(evs):
    return [e[1] for e in evs if e[0] == "ERR"]


def edges(frames, k):
    """The edge cells of the last whole frame painted by the end of window k."""
    upto = WINDOWS[:WINDOWS.index(k) + 1] if k in WINDOWS else [k]
    last = [f for f in frames if f.mark in ["(none)"] + upto and f.whole]
    return G.edges(last[-1]) if last else {}


def top(e):
    return [e.get(i) for i in G.TOP]


def main():
    opt = args()
    cap = A.require_capture(sys.stdin.read())
    seed = song(opt.seed)
    A.check("the seed is a song of three sections: intro, verse of two loops, chorus",
            seed and [(n, l) for n, l, _p in seed] == [("intro", 0), ("verse", 2), ("chorus", 0)],
            seed and [(n, l) for n, l, _p in seed])
    order, by = A.windows(cap, TAG, len(WINDOWS))
    W = lambda k: by.get(k, [])
    U = lambda k: A.unsaved(by, WINDOWS, k)
    frames = G.parse(cap.splitlines(), TAG)
    lay = G.drum_layout()

    print("\n--- the load: section 1 starts ---")
    A.check("⛔ at load, after u_state's restore, section 1 starts: every part it holds restored, "
            "in the keys' order", section_keys(W("PRE")) == PARTS,
            "the song's restores before the first window: %s" % section_keys(W("PRE")))
    A.check("... intro's tempo, 200, reaches the tempo bus", tempos(W("PRE"))[-1:] == [200.0],
            tempos(W("PRE")))
    # The seed's sections hold programs, as every song saved before 2026-11-28 does: retired, they
    # load as nothing (u_song's R.RETIRED), and no section sends a synth a program of its own.
    stale = [r for k in ["PRE"] + WINDOWS for r in restores(W(k)) if r[0] == "programs"]
    A.check("⛔ the seed's programs, a part retired, are left out as it loads: no section restores "
            "them, anywhere in the run", not stale, stale)
    A.check("... and intro sends no program", not programs(W("PRE")), programs(W("PRE")))
    e = edges(frames, "LOADED")
    A.check("⛔ the top row: section 1 playing on button 3, 2 and 3 lit as sections, the forward "
            "arrow lit and the back arrow dark", top(e) == [DARK, ARROW, ON, SEC, SEC, DARK, DARK,
                                                            DARK], top(e))
    A.check("⛔ ... and the lists the phone is sent say it isn't unsaved: the song is as saved",
            U("LOADED") == 0, U("LOADED"))
    page2 = [f for f in frames if f.whole and f.mark in WINDOWS]
    bad = [f for f in page2 if G.drum_page(f, lay)[0]]
    A.check("every frame from the first window is the drum page with the edges' colors, nothing "
            "else lit", page2 and not bad, bad and G.drum_page(bad[0], lay)[0])
    # The seed's patches go on the section as what it holds, not as a change to the song.
    patches = [ln.split() for ln in open(os.path.join(opt.after, "cut-it-song.txt"), encoding="utf-8")
               if ln.split()[:1] == ["patches"]]
    A.check("⛔ a section with no patches is seeded, and saved so: the seed's three, in the saved "
            "file, not as a change", patches and patches[0][1:16] == SEEDED_PATCHES[:15],
            patches)

    print("\n--- stopped, a section starts at once ---")
    A.check("⛔ button 4, stopped: verse starts at once, every part restored",
            section_keys(W("PRESS-STOPPED")) == PARTS, section_keys(W("PRESS-STOPPED")))
    got = [r for r in restores(W("PRESS-STOPPED")) if r[0] in ("synth", "velocity")]
    A.check("... its synth strings and velocity off among them", got == [["synth", "strings"],
                                                                         ["velocity", "off"]], got)
    A.check("... its tempo, 240, on the bus", tempos(W("PRESS-STOPPED")) == [240.0],
            tempos(W("PRESS-STOPPED")))
    A.check("⛔ verse's programs in its file, the FM-1's 20 and the Streichfett's 5, go to neither "
            "synth as it starts", programs(W("PRESS-STOPPED")) == [],
            "%s (pgmout is given the number plus one)" % programs(W("PRESS-STOPPED")))
    e = edges(frames, "PRESS-STOPPED")
    A.check("... and the top row shows it: verse playing on button 4, both arrows lit",
            top(e) == [ARROW, ARROW, SEC, ON, SEC, DARK, DARK, DARK], top(e))

    print("\n--- save and revert, from the phone ---")
    A.check("⛔ a change, the tempo 150, is unsaved: the flag the phone's save and discard follow",
            U("EDIT") == 1, U("EDIT"))
    A.check("⛔ revert: verse as saved, at once: its tempo 240 again, and still no program",
            tempos(W("REVERT")) == [240.0] and programs(W("REVERT")) == [],
            "tempo %s, programs %s" % (tempos(W("REVERT")), programs(W("REVERT"))))
    A.check("... and it is as saved again, and the log says so",
            U("REVERT") == 0 and ["info", "u_song", "reverted"] in errs(W("REVERT")),
            "unsaved %s, err %s" % (U("REVERT"), errs(W("REVERT"))))
    A.check("another change, the tempo 160, is unsaved again", U("EDIT-2") == 1, U("EDIT-2"))
    A.check("⛔ save: as saved, nothing restarts, and the log says so",
            U("SAVE") == 0 and not restores(W("SAVE"))
            and ["info", "u_song", "saved"] in errs(W("SAVE")),
            "unsaved %s, restores %s, err %s" % (U("SAVE"), restores(W("SAVE")), errs(W("SAVE"))))
    said = [e[1][0] for e in W("SAVE") if e[0] == "STATE" and e[1][:1] in (["sync"], ["saved"])]
    A.check("⛔ ... the parts asked first for what they hold back, and told after that the song is saved",
            said == ["sync", "saved"], said)

    print("\n--- playing: a length, and a queue ---")
    A.check("PLAY: verse plays its first loop, and nothing starts", not section_keys(W("PLAY")),
            section_keys(W("PLAY")))
    A.check("⛔ its length played, two loops, chorus starts by itself",
            section_keys(W("HANDOVER")) == PARTS_RUNNING and tempos(W("HANDOVER")) == [180.0],
            "restores %s, tempo %s" % (section_keys(W("HANDOVER")), tempos(W("HANDOVER"))))
    kits = [e[1][3:6] for e in W("HANDOVER") if e[0] == "STATE" and e[1][:3] == ["put", "song", "sampler"]]
    A.check("⛔ ... and the sampler, tweaked and saved with the song, stays as saved: it snaps back to the song "
            "saved, not to a sound from before it, and puts nothing", not kits, kits)
    A.check("... and no program: chorus's FM-1 7, in its file, is retired too",
            programs(W("HANDOVER")) == [], programs(W("HANDOVER")))
    # The playhead, track 1's step on the drum page, in each frame of the window once chorus's
    # lamp is lit: verse's last step, 8, where it handed over, then chorus's own step 1.
    heads = []
    for f in frames:
        if f.mark != "HANDOVER" or not f.whole or f.color(95) != ON:
            continue
        steps = G.drum_page(f, lay)[2]["step"]
        h = next((s for s, c in steps.items() if c == G.PLAYHEAD), None)
        if h is not None and (not heads or heads[-1] != h):
            heads.append(h)
    walk = heads[1:] if heads[:1] == [8] else heads
    A.check("⛔ ... on its own step 1: the playhead goes from verse's last step to 1, not on to 9",
            walk[:3] == [1, 2, 3], "playhead steps once chorus is lit: %s" % heads[:6])
    e = edges(frames, "HANDOVER")
    A.check("... and the top row shows chorus playing", top(e) == [ARROW, DARK, SEC, SEC, ON,
                                                                  DARK, DARK, DARK], top(e))
    A.check("⛔ button 3 while playing queues intro: nothing starts while chorus's loop plays on",
            not section_keys(W("QUEUE")), section_keys(W("QUEUE")))
    q = [f.color(93) for f in frames if f.mark == "QUEUE" and f.whole]
    p = [f.color(95) for f in frames if f.mark == "QUEUE" and f.whole]
    A.check("⛔ ... and blinks: button 3 full and dark by turns, on the beat, never dim",
            len(q) >= 3 and set(q) == {ON, DARK}, q)
    A.check("... while button 5, chorus, stays lit, playing", p and set(p) == {ON}, set(p))
    A.check("⛔ intro starts when the pattern comes round to its step 1: its parts and its tempo",
            section_keys(W("AT-LOOP")) == PARTS_RUNNING and tempos(W("AT-LOOP")) == [200.0],
            "restores %s, tempo %s" % (section_keys(W("AT-LOOP")), tempos(W("AT-LOOP"))))
    e = edges(frames, "AT-LOOP")
    A.check("... and lit solid, chorus dim", top(e) == [DARK, ARROW, ON, SEC, SEC, DARK, DARK, DARK],
            top(e))

    print("\n--- stopped again: the arrows, and a button with no section ---")
    A.check("forward, stopped: verse at once, at its saved tempo 160",
            section_keys(W("FORWARD")) == PARTS and tempos(W("FORWARD")) == [160.0],
            "restores %s, tempo %s" % (section_keys(W("FORWARD")), tempos(W("FORWARD"))))
    A.check("back: intro again, 200", tempos(W("BACK")) == [200.0], tempos(W("BACK")))
    A.check("button 7, which shows no section, does nothing",
            not restores(W("EMPTY-BUTTON")) and not errs(W("EMPTY-BUTTON")),
            "restores %s, err %s" % (restores(W("EMPTY-BUTTON")), errs(W("EMPTY-BUTTON"))))
    A.check("the last change, the tempo 170, is unsaved", U("FINAL-EDIT") == 1, U("FINAL-EDIT"))
    other = [x for k in order for x in errs(W(k)) if x[:1] != ["info"]]
    A.check("nothing else on err", not other, other)

    print("\n--- the files ---")
    saved = song(os.path.join(opt.after, "cut-it-song.txt"))
    draft = song(os.path.join(opt.after, "cut-it-song-draft.txt"))
    # Each section started with no patches was seeded with the starting three, in both files, and the
    # seed's programs, retired, are gone from both once they're written again.
    kept = [(n, l, {k: v for k, v in ps.items() if k != "programs"}) for n, l, ps in seed]
    A.check("⛔ written again, neither file holds the retired programs, which the seed's every section "
            "did", seed and all("programs" in ps for _n, _l, ps in seed)
            and saved and draft and not any("programs" in ps for _n, _l, ps in saved + draft),
            "seed %s, saved %s, draft %s" % ([sorted(ps) for _n, _l, ps in seed or []],
                                            [sorted(ps) for _n, _l, ps in saved or []],
                                            [sorted(ps) for _n, _l, ps in draft or []]))
    want = [(n, l, dict(ps, patches=SEEDED_PATCHES)) for n, l, ps in kept]
    want[1][2]["tempo"] = ["160"]
    A.check("⛔ the saved song is the save's: the three sections, verse at 160, each with its seeded patches",
            saved == want, "%s" % [(n, l, ps.get("tempo")) for n, l, ps in saved or []])
    want_d = [(n, l, dict(ps)) for n, l, ps in want]
    want_d[0][2]["tempo"] = ["170"]
    A.check("⛔ the draft, written as it changes, holds the change after it: intro at 170",
            draft == want_d, "%s" % [(n, l, ps.get("tempo")) for n, l, ps in draft or []])

    print("\n--- a reload ---")
    cap2 = open(opt.reload, encoding="utf-8", errors="replace").read()
    order2, by2 = A.parse(cap2, TAG)
    A.check("the reload's driver reached every window", order2 == RELOAD_WINDOWS, order2)
    R2 = lambda k: by2.get(k, [])
    frames2 = G.parse(cap2.splitlines(), TAG)
    A.check("⛔ the draft comes back: intro starts at load at its tempo 170, not the saved 200",
            section_keys(R2("PRE")) == PARTS and tempos(R2("PRE"))[-1:] == [170.0],
            "restores %s, tempo %s" % (section_keys(R2("PRE")), tempos(R2("PRE"))))
    U2 = lambda k: A.unsaved(by2, RELOAD_WINDOWS, k)
    A.check("⛔ ... unsaved from the load", U2("LOADED") == 1, U2("LOADED"))
    A.check("the phone's revert: the saved 200, as saved again", tempos(R2("REVERT")) == [200.0]
            and U2("FLUSHED") == 0, "tempo %s, unsaved %s" % (tempos(R2("REVERT")), U2("FLUSHED")))
    after = song(os.path.join(opt.state, "cut-it-song-draft.txt"))
    A.check("... and the draft on disk is the saved song again", after == want and
            song(os.path.join(opt.state, "cut-it-song.txt")) == want,
            [(n, ps.get("tempo")) for n, _l, ps in after or []])

    print("\n--- a first load after the update, from the auto file ---")
    legacy = open(opt.legacy_seed, encoding="utf-8").read().split()
    first = song(os.path.join(opt.legacy, "cut-it-song.txt"))
    fdraft = song(os.path.join(opt.legacy, "cut-it-song-draft.txt"))
    one = first[0][2] if first and len(first) == 1 else {}
    A.check("⛔ the pattern the auto file held is section 1's drums, put as it came: its 579 "
            "numbers, which the sequencer reads as any section's from before today's line",
            one.get("drums") == legacy[1:] and len(legacy) == 580,
            "section 1's drums: %s" % (len(one.get("drums") or []) or one.get("drums")))
    A.check("... and the synth choice and the velocity switch it held: strings, off",
            one.get("synth") == ["strings"] and one.get("velocity") == ["off"],
            "synth %s, velocity %s" % (one.get("synth"), one.get("velocity")))
    A.check("... saved as the song, one section, the draft the same", first and len(first) == 1
            and fdraft == first, "%d section(s)" % len(first or []))
    auto = [ln.split()[0] for ln in open(os.path.join(opt.legacy, "cut-it-auto.txt"))
            if ln.split()]
    A.check("... and the auto file lets the old keys go: the page alone", auto == ["page"], auto)
    ix = index(os.path.join(opt.legacy, "cut-it-songs.txt"))
    A.check("⛔ ... and the index: one song, song 1 in its files as they were, the opener of set 1",
            ix == ["next 2", "current 1", "chosen 1", "song 1", "set set 1", "entry 1"], ix)
    A.check("... as after the first run, which began from one song's files too",
            index(os.path.join(opt.state, "cut-it-songs.txt")) == ix,
            index(os.path.join(opt.state, "cut-it-songs.txt")))
    songs(opt)
    songs_reload(opt)
    return A.report()


def index(path):
    """The songs' index, its lines, or None."""
    try:
        return open(path, encoding="utf-8").read().splitlines()
    except IOError:
        return None


def songs(opt):
    print("\n--- several songs: the keys and the next arrow ---")
    cap = open(opt.songs, encoding="utf-8", errors="replace").read()
    order, by = A.parse(cap, TAG)
    A.check("the songs run's driver reached every window", order == SONGS_WINDOWS, order)
    W = lambda k: by.get(k, [])
    U = lambda k: A.unsaved(by, SONGS_WINDOWS, k)
    frames = G.parse(cap.splitlines(), TAG)

    def frames_in(k):
        return [f for f in frames if f.whole and f.mark == k]

    def last_edges(k):
        upto = ["(none)", "PRE"] + SONGS_WINDOWS[:SONGS_WINDOWS.index(k) + 1]
        fs = [f for f in frames if f.whole and f.mark in upto]
        return G.edges(fs[-1]) if fs else {}

    def stops(k):
        return [e for e in W(k) if e[0] == "STOP"]
    A.check("⛔ at load, night drive, the song loaded last: its section 1 restored, its tempo 200",
            section_keys(W("PRE")) == PARTS and tempos(W("PRE"))[-1:] == [200.0],
            "restores %s, tempo %s" % (section_keys(W("PRE")), tempos(W("PRE"))))
    A.check("... night drive is the setlist's last: the next arrow dark", last_edges("LOADED").get(G.NEXT) == 0,
            last_edges("LOADED").get(G.NEXT))
    A.check("⛔ key 2, stopped: hollow bell loads at once",
            section_keys(W("KEY-STOPPED")) == PARTS and tempos(W("KEY-STOPPED")) == [220.0],
            "restores %s, tempo %s" % (section_keys(W("KEY-STOPPED")), tempos(W("KEY-STOPPED"))))
    A.check("... and the log says so, the OLED nothing: info alone",
            errs(W("KEY-STOPPED")) == [["info", "u_song", "loaded-hollow-bell"]],
            errs(W("KEY-STOPPED")))
    A.check("a change to it is unsaved", U("EDIT") == 1, U("EDIT"))
    A.check("key 1, stopped: lantern at once, its tempo 240, and not unsaved: it is as saved",
            tempos(W("KEY-BACK")) == [240.0] and U("KEY-BACK") == 0,
            "tempo %s, unsaved %s" % (tempos(W("KEY-BACK")), U("KEY-BACK")))
    A.check("⛔ playing, key 2, at the next bar: nothing loads while lantern's pattern plays on",
            not section_keys(W("KEY-BAR")) and not stops("KEY-BAR"),
            section_keys(W("KEY-BAR")))
    g = [f.color(G.NEXT) for f in frames_in("KEY-BAR")]
    A.check("⛔ ... the next arrow blinks blue meanwhile, full and dark by turns, on the beat",
            len(g) >= 3 and set(g) == {G.NEXT_SONG, 0}, g)
    A.check("⛔ it loads when the pattern comes round: hollow bell, its change kept as its draft, "
            "230", section_keys(W("AT-BAR")) == PARTS_RUNNING and tempos(W("AT-BAR")) == [230.0],
            "restores %s, tempo %s" % (section_keys(W("AT-BAR")), tempos(W("AT-BAR"))))
    A.check("⛔ ... still unsaved; its last section, so the next arrow blue, steady",
            U("AT-BAR") == 1 and last_edges("AT-BAR").get(G.NEXT) == G.NEXT_SONG,
            "unsaved %s, next %s" % (U("AT-BAR"), last_edges("AT-BAR").get(G.NEXT)))
    A.check("⛔ the next arrow on the last section: nothing loads at once", not section_keys(W("NEXT")),
            section_keys(W("NEXT")))
    A.check("⛔ back takes it back: nothing loads through the pattern coming round, and it is steady",
            not section_keys(W("BACK")) and last_edges("BACK").get(G.NEXT) == G.NEXT_SONG,
            "%s, next %s" % (section_keys(W("BACK")), last_edges("BACK").get(G.NEXT)))
    g = [f.color(G.NEXT) for f in frames_in("NEXT-AGAIN")]
    A.check("... pressed again it blinks, queued for the bar",
            len(g) >= 3 and set(g) == {G.NEXT_SONG, 0}, sorted(set(map(str, g))))
    A.check("⛔ night drive loads as it comes round, at 200",
            section_keys(W("AT-NEXT-BAR")) == PARTS_RUNNING and tempos(W("AT-NEXT-BAR")) == [200.0],
            "restores %s, tempo %s" % (section_keys(W("AT-NEXT-BAR")), tempos(W("AT-NEXT-BAR"))))
    A.check("⛔ key 1, playing, then STOP: no bar is coming, so lantern loads at once, ready for PLAY",
            tempos(W("KEY-STOP")) == [240.0], tempos(W("KEY-STOP")))
    A.check("a key past the setlist's end does nothing", W("KEY-PAST") and not (
            restores(W("KEY-PAST")) or stops("KEY-PAST") or errs(W("KEY-PAST"))), W("KEY-PAST"))
    other = [x for k in order for x in errs(W(k)) if x[:1] != ["info"]]
    A.check("nothing else on err", not other, other)
    ix = index(os.path.join(opt.songs_state, "cut-it-songs.txt"))
    A.check("⛔ the index on disk: lantern loaded, the songs and the setlist as they were",
            ix == ["next 4", "current 2", "chosen 1", "song 1", "song 2", "song 3", "set gig",
                   "entry 2", "entry 3", "entry 1"], ix)
    draft = song(os.path.join(opt.songs_state, "cut-it-song-3-draft.txt"))
    saved = song(os.path.join(opt.songs_state, "cut-it-song-3.txt"))
    A.check("⛔ hollow bell's own files: its draft at 230, its save at 220",
            draft and saved and draft[0][2].get("tempo") == ["230"]
            and saved[0][2].get("tempo") == ["220"],
            "draft %s, saved %s" % (draft and draft[0][2].get("tempo"),
                                    saved and saved[0][2].get("tempo")))



def songs_reload(opt):
    """The songs run's state booted again, with nothing but what its draft timer wrote: a song
    left with a change keeps it on disk, which its record alone holds while another is loaded
    (u_song.lua, 2026-11-28), and it comes back with it."""
    print("\n--- the songs run's state, booted again as a power cut leaves it ---")
    cap = open(opt.songs_reload, encoding="utf-8", errors="replace").read()
    order, by = A.parse(cap, TAG)
    A.check("the songs reload's driver reached every window", order == SONGS_RELOAD_WINDOWS, order)
    W = lambda k: by.get(k, [])
    U = lambda k: A.unsaved(by, SONGS_RELOAD_WINDOWS, k)
    A.check("⛔ lantern loads, the song loaded when the power went: its section 1, 240, as saved",
            section_keys(W("PRE")) == PARTS and tempos(W("PRE"))[-1:] == [240.0]
            and U("LOADED") == 0,
            "restores %s, tempo %s, unsaved %s" % (section_keys(W("PRE")), tempos(W("PRE")),
                                                   U("LOADED")))
    A.check("⛔ key 2: hollow bell comes back with its change, 230, its draft, and unsaved",
            section_keys(W("KEY-2")) == PARTS and tempos(W("KEY-2")) == [230.0]
            and U("KEY-2") == 1,
            "restores %s, tempo %s, unsaved %s" % (section_keys(W("KEY-2")), tempos(W("KEY-2")),
                                                   U("KEY-2")))
    other = [x for k in ["PRE"] + order for x in errs(W(k)) if x[:1] != ["info"]]
    A.check("nothing else on err", not other, other)


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
