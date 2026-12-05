# Data checklist

The sync's rules are proven offline by `sync-assert`; what is left is the real Desktop, the real Organelle and the real launchd job. Five steps.

5 steps. How to read one: [the checklists' README](README.md). Why each thing behaves as it does: [data](../../ref/component/data.md).

- [ ] **1. The job runs**
  - **Check:** `launchctl list | grep cut-it-sync` and `tail ~/Library/Logs/cut-it-sync.log`.
  - **Pass if:** The job is listed, and the log has no error from the last minute.

- [ ] **2. A Desktop kit**
  - **Need:** A few samples named for what they are, a kick, a snare and a hat at least.
  - **Do:** Make a folder on the Desktop named `kit - try`, put the samples in it, and wait a minute.
  - **Pass if:** The folder is gone from the Desktop, and the phone's Drums screen lists the kit `try`, its kick bottom left and its hat in the right column. The folder still there after two minutes is the failure; the log says why.

- [ ] **3. A song saved on the Organelle**
  - **Do:** Change a step in the song playing, save it from the phone, and wait a minute.
  - **Check:** `git -C ~/Sites/cut-it-data log -1 --stat`.
  - **Pass if:** The last commit takes the Organelle's changes to that song.

- [ ] **4. A song edited in the repo**
  - **Need:** The rig idle: an edit on the Organelle at the same time wins over this one.
  - **Do:** In `~/Sites/cut-it-data/state/`, change a song's tempo line by hand, and wait a minute.
  - **Pass if:** Cut It restarts on the Organelle, and the song plays at the new tempo.

- [ ] **5. A kit rearranged**
  - **Do:** On the phone's Drums screen, hold a pad and drag it onto another.
  - **Pass if:** The two pads swap, sound and name, and the song plays each part on the pad it moved to. Within a minute the two samples in `~/Sites/cut-it-data/samples/<kit>/` have each other's numbers.
