#!/bin/bash
D="$(cd "$(dirname "$0")/.." && pwd)"; cd /Users/laurent/Projets/dangerous-falcon || exit 1
V=(-m68030 -Ftos -quiet -I src -I build/data -I "$HOME/Projets/falcon-mpeg/src" -I "$HOME/Projets/falcon-mpeg/build/data")
for h in hd16 hd32; do
  tools/bin/vasmm68k_mot "${V[@]}" -DAUTOTEST=1 -o "$D/$h/AUTO.PRG" src/dangrace.s || exit 1
done
ls -la "$D"/hd*/*.PRG
