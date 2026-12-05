#!/bin/sh
# Every Lua component's no-lua alarm -- ref/conventions.md, C-12. No eyes, no hardware.
#
#   ./test/gate/nolua-assert.sh          run it, exit non-zero on any failure
#   ./test/gate/nolua-assert.sh -v       and show the detail behind every check
#   ./test/gate/nolua-assert.sh --keep   leave the scratch dir and capture behind
#
# Its claim: a component whose Lua never loaded says so on err, fail <component> no-lua, by its own
# name, once a copy. A scratch copy has every rule file broken, so every component's u_nolua and its three
# cords have to fire; nothing else makes one fire, so a mis-corded one stayed silent until a venue.
exec python3 "$(dirname "$0")/scratch-gates.py" nolua "$@"
