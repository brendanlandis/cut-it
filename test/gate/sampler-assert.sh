#!/bin/sh
# The sampler's headless gate -- ref/component/sequencer.md, The sampler. No eyes, no hardware.
#
#   ./test/gate/sampler-assert.sh          run it, exit non-zero on any failure
#   ./test/gate/sampler-assert.sh -v       and show the detail behind every check
#   ./test/gate/sampler-assert.sh --keep   leave the scratch dir, the capture and the wav
#
# A harness holding c_sampler alone, five samples written into the scratch copy, and a
# recording of what it throws to outL: levels, silences and a retrigger, read
# back from the signal. And u_root's cord from c_steps, read from the file.
exec python3 "$(dirname "$0")/scratch-gates.py" sampler "$@"
