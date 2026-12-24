# atari-port-kit

Framework to port games to the Falcon030 / TT030 / CT60 (see `README.md`, `FRAMEWORK.md`). The
owner is learning Claude Code: explain the choices, in French. Everything in the kit (code,
comments, docs, commit messages) is in English, plain ASCII.

- Four places, kept apart: `template/` (generic, tested system code and tools, no game's
  name except as a source in a comment), `modules/` (a port's code still tied to it, each with
  its document saying to what), `house/` (how our games are presented), `FRAMEWORK.md` (rules,
  each with its source in parentheses: project and version; long rule sets in `framework/`, the
  stories behind them in `history.md`). Keep `FRAMEWORK.md`'s section numbers: projects cite them.
- `template/` is copied as it is by `new-port.sh` into each new project: every change
  there must be **tested in a created project** (scratchpad: `TOOLS=~/Projets/beast-falcon
  ./new-port.sh <folder> "Test"`, then `make`, `scripts/shot.sh DEMO.PRG 400`, `MONITOR=vga`,
  `MACHINE=tt`). Kill only your own Hatari, by PID.
- `modules/`: copies from a port, not generalised; do not change their code without a port that
  uses them (generalise it then, and move it into `template/`). Their code keeps the port's names.
- `techniques/`: one file per rendering technique (variants, figures per machine, kept,
  abandoned and why, reference code, traps), every claim with its source; the Amiga kit's
  `techniques/` links to the machine-independent ones (`3d-pipeline.md`, `visibility-order.md`,
  `meshes-converters.md`, `reference-renderers.md`): keep those names.
- `house/` is shared with the Amiga kit (`~/Projets/amiga-port-kit/house/README.md`): keep the two
  in step.
- Keep `FRAMEWORK.md` short and measured; note each version in `CHANGELOG.md` (git tag).
- Code conventions: those of the template `CLAUDE.md` (comments in English, plain ASCII,
  vasm traps, `.astype(">u2")`).
- The skill is in `skill/atari-port/`; install it with `ln -s` into `~/.claude/skills/`.
