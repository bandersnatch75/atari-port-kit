# atari-port-kit

Framework to port games to the Falcon030 / TT030 / CT60 (see `README.md`, `FRAMEWORK.md`). The
owner is learning Claude Code: explain the choices, in French. Everything in the kit (code,
comments, docs, commit messages) is in English, plain ASCII.

- `template/` is copied as it is by `new-port.sh` into each new project: every change
  there must be **tested in a created project** (scratchpad: `TOOLS=~/Projets/beast-falcon
  ./new-port.sh <folder> "Test"`, then `make`, `scripts/shot.sh`, `MONITOR=vga`, `MACHINE=tt`).
- `modules/`: copies from a port (Beast, Wing Commander), not generalised; do not change their code without a
  port that uses them (generalise it then, and move it into `template/`). Their code keeps the port's names.
- Keep `FRAMEWORK.md` short and measured; note each version in `CHANGELOG.md` (git tag).
- Code conventions: those of the template `CLAUDE.md` (comments in English, plain ASCII,
  vasm traps, `.astype(">u2")`).
- The skill is in `skill/atari-port/`; install it with `ln -s` into `~/.claude/skills/`.
