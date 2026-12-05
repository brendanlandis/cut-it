---
name: docs
description: Writing or editing documentation for Cut It — anything under ref/, AGENTS.md, or a plan- document. Carries the page schema, how a Trap is written, the five permitted markers, the anchor syntax for facts the patch also holds, and what to do with material that fits no section. Use before adding or restructuring any documentation page.
---

# Writing documentation for Cut It

## Why this is unusual

**Agents wrote 100% of these docs**, and that is what shaped the rules below. A session editing one
page has no way to know the same fact sits in seven others — it would have to grep for a fact it
does not know exists. Restatement is the only thing a cold context *can* do.

So **"one home per fact" cannot be a convention people follow.** It has to be a structure you fall
into, plus a program that catches drift. That program is `test/gate/docs-check.py`. **Run it rather than
trying to remember any of this:**

```sh
python3 test/gate/docs-check.py -v
```

## Where a page goes

**The directory is the kind.**

| Where | Holds | Schema |
|-------|-------|--------|
| `ref/device/` | How Cut It **uses** one physical thing each, and nothing else. **Fixed set** — the hardware decides it. What the thing *is* is in Reference, below | `device` |
| Reference | **What is true of an outside device, app, plugin or service, whoever uses it** — specs, MIDI, behavior, measurements, traps. One page per thing, `used_by: [cut-it]`, on Regular Notebook, through `robot` (the `projects` skill). Not in this repo, and only its page names are gated. A new device fact goes here, never on a `ref/device/` page | frontmatter + free |
| `ref/component/` | One instrument concern each. **This is what v0.4 grows** | `component` |
| `ref/` | Cross-cutting: `conventions`, `architecture`, `README` | `rules` / `freeform` |
| Cut It's cards | Everything open. **`ref/` states what IS; the board states what's OPEN.** Regular Notebook's board: a card per project, active or done, loosies in Cut It's inbox. A page cites one as `cut-it/<slug>` or `cut-it/inbox`, and the gate resolves it there | — |
| `plan-*.md` | The old home of what's open. `plan-v04.md` is the last one and is being moved onto the board by hand; do not add to it | — |

⚠️ Adding a page means adding it to `ref/README.md`'s index. The gate asserts the index lists
exactly what exists.

## The page schemas

Line 1 declares the schema. `##` is the fixed skeleton and must appear exactly, in this order;
`###` inside a section is free. The directory decides which: `ref/component/` pages are `component`,
`ref/device/` pages are `device`.

```markdown
<!-- schema: component -->
# Tempo
**Files:** `Cut It/u_tempo.pd` · **Gate:** `test/gate/tempo-assert.sh` · **Checklist:** `test/checklists/tempo.md`

## What it is     one or two paragraphs
## Facts          schema'd tables, every one with an Evidence column
## Traps          what will bite you
## Design         how Cut It builds it, and why
## Open           unknowns only, each naming its owner: `cut-it/<slug>`, `cut-it/inbox`, or NO PLAN OWNS THIS
```

**What it is / Facts / Traps are about the THING. Design is about US.** That distinction is why
`Design` exists — decisions are neither measured behavior nor something that will bite you, and they
were being crammed into `Facts`.

### A device page is Cut It's side only

⛔ **Decided 2026-11-02 (Brendan): a `ref/device/` page holds only how Cut It uses the device.** What
the device *is* — its facts, its measurements, its traps — is on its Reference page
(`~/Sites/!reference/<slug>.md`), which the page names by that path in backticks: the path Reference
had as a folder, which the gate still resolves against its pages (a markdown link would fail the
gate's dangling check). So a device page has no What it is, Facts or Traps:

```markdown
<!-- schema: device -->
# Korg nanoKONTROL (mk1)
**Files:** `Cut It/m_nano.pd` · **Gate:** `test/gate/nano-assert.sh` · **Checklist:** `test/checklists/nanokontrol.md`

A paragraph: which Reference page is the device, and the one decision this page turns on.

## Design         how Cut It uses it, and why; a trap in Cut It's own code is written here, as a Trap
## Open           Cut It's own unknowns, each naming its owner
```

A device fact found while working on Cut It goes on the Reference page, never here, even when only
Cut It cares about it today.

⚠️ **On a component page `Design` is last because most of it is forward-referencing** — "the reject outlet is the normal
path in `u_store`" means nothing before `Facts` says what `u_store` matches. **But the ONE decision
that makes the page legible goes in `What it is`, at the top**, and is then stated properly in
`Design`. Every page does this already: `tempo` opens *"`u_tempo` is the master REFERENCE, and it is
not the clock"*, `state` opens *"it knows nothing about what any key MEANS"*, `map` opens
*"table-driven and mode-dependent"*. **A page whose `What it is` is pure description reads as a list
of parts.** This one is a form, not a gate — nothing can check that the right decision was chosen.

⚠️ **`Design` holds what is DECIDED, not what is planned.** A table of features that do not exist is
intent, and belongs on a card.

⚠️ **Every path on that line must exist**, so a page cannot outlive the abstraction it documents.
`none` is a legitimate answer to `Gate` or `Checklist`.

⛔ **A GATE AND A CHECKLIST ARE DIFFERENT ORACLES, which is why the page declares both.** A gate's
verdict comes from a **program** — headless, on the Mac, unattended, any output is a failure. A
checklist's comes from a **person's eyes**, on the device, with the rig plugged in, judging *"Pass if
the third pad is green"*. Neither substitutes for the other: **Phase 6 passed 25/25 on the Mac twice and shipped three
bugs.** Declaring only one leaves the other kind of coverage invisible, and the gate now fails if a
page names neither.

## How a Trap is written

**A claim and its fix. Nothing about how it was found** — that is git's job. Keep the *mechanism*
where the fix needs it; drop the history, the cost, and what the docs used to say.

```markdown
### <the claim, as a heading>

<what goes wrong, and the mechanism if the fix needs it>

**Fix:** <what to do instead>
```

⚠️ **This is a form, not a line-count target.** Applied to the SP-404's device page (gone with the
device, 2026-11-04) it came out exactly line-neutral. Pages get more scannable, not shorter.

## The markers — the project's only permitted emoji

| Glyph | Means, exactly |
|-------|----------------|
| ✅ | Verified on this hardware |
| 📄 | Manufacturer documentation |
| ⬜ | Unknown or unverified. **Only inside `Open`** |
| ⛔ | A trap: ignoring it breaks something **silently** |
| ⚠️ | An operational rule: never do this to the rig or the device |

⛔ **A check mark never means "built".** An evidence marker never rots; a completion marker silently
becomes false — which is how the old conventions doc came to assert `u_map` used no lookup table and
kept saying it until Phase 9 contradicted it. **The gate fails on a ✅ in any heading.**

In tables the evidence class is a **column value** — `verified` / `doc` / `unknown` — so no fact row
can omit it. In prose the glyph is used directly.

**Corrections get no marker and usually get deleted.** "X was recorded here and it is FALSE" goes
once the false claim is gone; the trap that produced it survives, the retraction does not.

## Facts the patch also holds

Anchor them and the two cannot drift:

```markdown
<!-- check: pd-route "Cut It/u_map.pd" tempo -->

| Destination | `<arg>` means | Value means | Evidence | Item |
|-------------|---------------|-------------|----------|------|
| `tempo`     | unused        | 10–500 BPM  | verified | —    |
```

The table immediately below must equal that `route` box's arguments, row n its argument n. Add a
destination to the route and not to the page, or the other way round, and the gate goes red —
before deploy, before hardware. The other kinds read a patch's `[text define]` (`pd-text`), a Lua
list (`lua-list`; the SP-404's pad map was the one, until the device left the rig) and `wire.sh`'s
`aconnect` lines (`sh-aconnect`).

## Item numbers are FACT IDS, and frozen

`item 228` is not "the 228th thing measured" — it is the ID of the `pgmout` row (now in Reference,
`~/Sites/!reference/pure-data.md`). About 180 citations across the project resolve by grep, in this repo
and in Cut It's Reference pages; the device facts' item numbers moved there unchanged.

⛔ **Item numbers are frozen (Brendan, 2026-11-02).** The ones that exist stay as IDs and keep
resolving; **a new fact takes no number** — it is cited by its page and heading. So the `Item`
column is optional: keep it where it holds an existing number, and leave it off a new table.

## Material that fits no section

**Do not cram it in, and do not drop it.**

1. Move it **verbatim** into `ref/_unfiled.md`.
2. Work out what shape it wants — a new `##` in the schema, a new schema, or a page of its own —
   and what else in the repo would belong in that shape. **One instance is an exception; three are a
   missing section.**
3. **Ask, with the proposal.** Not "where does this go?" but "here is the passage, here is the shape
   I think it wants, here is what else would move into it."

The gate fails while anything is parked there, so the question cannot be quietly skipped. `Design`
was added exactly this way.

## Before calling a page done

```sh
python3 test/gate/docs-check.py        # the doc gate
./test/run.sh                     # every gate, ~1 min. Read RESULT:, do not grep for it
```

⚠️ **Prove nothing was lost.** When moving material, probe 30–50 distinctive facts from the removed
source against the new page and check each survives. That has caught a real omission twice.
