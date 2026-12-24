#!/bin/bash
cd "$(dirname "$0")"; m=$1
./run.sh a${m}s1 AUTO.PRG 8000 > out/a${m}s1.cuts &
for r in r2 r3 r4; do ./run.sh a$m$r AUTO.PRG 3500 > out/a$m$r.cuts & done
./run.sh a${m}two AUTO.PRG 3500 > out/a${m}two.cuts &
./run.sh a${m}ch AUTO.PRG 12000 > out/a${m}ch.cuts &
./run.sh a${m}fin AUTO.PRG 15000 > out/a${m}fin.cuts &
wait; cat out/a${m}*.cuts
