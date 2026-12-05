<!-- schema: freeform -->
# `ref/` — one page per device or component

**A page is either a physical device or one component, one instrument concern.** Its page here holds how Cut It
uses it and what Cut It chose. ⛔ **What is true of an outside device or program — what it is, its
specs and MIDI, what was measured, what will bite you — lives in Reference** (Regular Notebook's,
one Markdown page per thing), and a `ref/device/` page links
to it and holds **only Cut It's side**: its design and its own unknowns. **A new device fact goes on
its Reference page, not here.** `robot pages --used-by cut-it` lists Cut It's
(`~/Sites/app.regularnotebook.com/bin/robot`).

**A device-major layout gives a fact exactly one place it can go**, which is the only thing that
resists drift, because the docs are written by agents who cannot know what the other files already
say — a topic-major layout spreads one device over four files, one session at a time.

## The index

<!-- check: index -->

| Kind | Where | Pages |
|------|-------|-------|
| **Devices** — how Cut It uses one physical thing each | `ref/device/` | `fm1` · `launchpad` · `nanokey` · `nanokontrol` · `organelle` · `phone` · `streichfett` |
| **Components** — one instrument concern each | `ref/component/` | `audio` · `boot` · `data` · `debug` · `display` · `error` · `map` · `patches` · `presence` · `sequencer` · `songs` · `state` · `synths` · `tempo` |
| **Cross-cutting** | `ref/` | `architecture` · `conventions` · `workflow` · `device-os` · `wifi` · `rig` · `README` |
| **Parking** | `ref/` | `_unfiled` — must be empty |

**The directory is the kind**, so `ls` answers the question and `docs-check.py` asserts that
`device/` holds only `schema: device` pages (Design and Open) and `component/` only `schema: component`. The table above is checked against what
actually exists, so it cannot go stale.

⚠️ **v0.4 grows `component/`, not `device/`.** The device set is fixed by the hardware; the filter
stages, drum mode, recorder and capture each become a component page.


## Writing a page — use the `docs` skill

⛔ **Invoke the `docs` skill before adding or restructuring any page here.** It carries the page
schema, how a Trap is written, the five markers and exactly what each means, the anchor syntax for
facts the patch also holds, and what to do with material that fits no section.

It loads on demand, so it costs nothing in a session that only *reads* documentation.

**And `test/gate/docs-check.py` enforces all of it** — run the gate rather than trying to remember it:

```sh
python3 test/gate/docs-check.py -v
```

| Check | What it asserts |
|-------|-----------------|
| `pd-text`, `pd-route`, `lua-list`, `sh-aconnect` | An anchored table equals what the code holds: a `[text define]`, a `route` box's arguments, a Lua list, or `wire.sh`'s `aconnect` lines |
| shape | Every `ref/` page declares a schema and keeps to it |
| index | The table above lists exactly the pages that exist |
| dangling | Every pointer to a document resolves |
| `C-NN` | Every rule cited anywhere exists, and the `pd` skill's copy matches the doc |
| ⬜ | Every open item sits under `Open`, on every page, whatever its schema, and names its owner |
| `cut-it/<slug>` | Every card ref is a card of Cut It's on the board, active or done; read with one `robot export` a run, and red if robot can't reach the board |
| Reference | Every `!reference/<slug>.md`, the old name for a Reference page, is one of `robot pages`, read once a run, and red the same way |

## The standard for v0.4

**Written down because it is what keeps the next hundred pages from costing what the last ones
did.** v0.4 grows `ref/component/` — one page per filter stage, the drum mode, the recorder.

- ⛔ **An `e_` page is written AFTER the stage is hardware-verified, not before.** A pre-written
  page is how a completion marker silently becomes false.
- **An `e_` page holds what it is, its parameters, and its traps.** No rationale essay, no evidence
  ledger, no history — **git is the journal**.
- **A rejected alternative gets one sentence, not a section.**
- **A measured number goes on the page and is cited from the patch**, never the reverse. A `.pd`
  comment has no link syntax, so it cites a bare page path — which is what makes the number
  write-once instead of write-twice. ⛔ **Item numbers are frozen** (Brendan, 2026-11-02): the
  existing `item NNN` IDs still resolve, and a new fact takes none.

⚠️ **This standard is for NEW material only.** The component pages describe code that is mostly
re-derivable; the hardware facts that cannot be re-derived from the code are in Reference, which an
agent handed this project cold must read (`used_by: [cut-it]`). **Item numbers are carried over there
unchanged:** `item NNN` resolves by `grep` in `ref/` and in Cut It's Reference pages.
