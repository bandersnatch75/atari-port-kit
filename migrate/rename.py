#!/usr/bin/env python3
"""Rename the shared names of the atari-port-kit in a project (table: migrate/0.3-english.txt).

Dry run by default: prints what would change, collisions, and the old names left in comments
(to translate by hand). --write applies the changes (files renamed with git mv when the project
is a git repository).

Where names are replaced:
  .s .i .a56          : outside comments (";" or "*" in column 0) and strings;
  .py .sh Makefile    : outside comments ("#"), strings included (generated .i, -D options);
  .md                 : inside `backticks` only;
  file names          : everywhere (basename, not preceded by a letter, digit, "_", "." or "-");
  directories ("old/") : everywhere, as written (full path).

Usage: rename.py PROJECT [--table FILE] [--write] [--only PATH...]
(migrate/ and CHANGELOG* are left alone: the history keeps the names of its time.)
Check after --write: md5 of every .PRG unchanged (vasm -nosym: names are not in the program).
"""
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SKIP_DIRS = {".git", "tools", "build", "emu", "orig", "assets", "shots", "kit-test", "__pycache__"}
ASM = {".s", ".i", ".a56"}
SCRIPT = {".py", ".sh"}


def read_table(path):
    idents, files, dirs = [], [], []
    for line in open(path):
        line = line.split("#", 1)[0].strip() if line.lstrip().startswith("#") else line.strip()
        if not line:
            continue
        old, new = line.split()
        if old.endswith("/"):
            dirs.append((old, new))
            continue
        (files if ("/" in old or "." in old) else idents).append((old, new))
    return idents, files, dirs


# start of a name: not inside another identifier, or right after -D (-DFIGE=n: the "D" is an option)
START = r"(?:(?<=-D)|(?<![A-Za-z0-9_]))"


def ident_regex(old):
    if "*" in old:
        pre, post = old.split("*")
        return re.compile(START + re.escape(pre) + r"([\w{}]+?)" + re.escape(post)
                          + r"(?![A-Za-z0-9_])")
    return re.compile(START + re.escape(old) + r"(?![A-Za-z0-9_])")


def ident_new(new):
    return new.replace("*", r"\1") if "*" in new else new.replace("\\", "\\\\")


def kind(path):
    base = os.path.basename(path)
    ext = os.path.splitext(base)[1]
    if ext in ASM:
        return "asm"
    if ext in SCRIPT or base.startswith("Makefile") or (ext == "" and "/scripts/" in path):
        return "script"
    if ext == ".md":
        return "md"
    if ext in (".txt", ".c", ".h", ".cfg", ".ini", ""):
        return "text"
    return None


def split_asm(line):
    """-> list of (is_code, text) segments: code outside comments and strings."""
    if line[:1] == "*":
        return [(False, line)]
    out, i, start, quote = [], 0, 0, None
    while i < len(line):
        c = line[i]
        if quote:
            if c == quote:
                out.append((False, line[start:i + 1]))
                start, quote = i + 1, None
        elif c in "\"'":
            out.append((True, line[start:i]))
            start, quote = i, c
        elif c == ";":
            out.append((True, line[start:i]))
            out.append((False, line[i:]))
            return out
        i += 1
    out.append((quote is None, line[start:]))
    return out


def split_script(line):
    """-> segments: code (strings included) before a "#" that is not inside quotes."""
    quote = None
    for i, c in enumerate(line):
        if quote:
            if c == quote and line[i - 1] != "\\":
                quote = None
        elif c in "\"'":
            quote = c
        elif c == "#" and (i == 0 or line[i - 1] in " \t") and not line.startswith("#!"):
            return [(True, line[:i]), (False, line[i:])]
    if line.startswith("#!"):
        return [(False, line)]
    return [(True, line)]


def split_md(line):
    parts = line.split("`")
    return [(i % 2 == 1, p if i == 0 else "`" + p) for i, p in enumerate(parts)]


SPLIT = {"asm": split_asm, "script": split_script, "md": split_md}


def project_files(root, only):
    if only:
        return [os.path.join(root, p) for p in only]
    try:
        out = subprocess.run(["git", "-C", root, "ls-files"], capture_output=True, text=True,
                             check=True).stdout.split()
        if out:
            return [os.path.join(root, p) for p in out if os.path.isfile(os.path.join(root, p))]
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    res = []
    for d, dirs, names in os.walk(root):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        res += [os.path.join(d, n) for n in names]
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project")
    ap.add_argument("--table", default=os.path.join(HERE, "0.3-english.txt"))
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--only", nargs="*")
    a = ap.parse_args()
    root = os.path.abspath(a.project)
    idents, files, dirs = read_table(a.table)
    rx = [(old, ident_regex(old), ident_new(new), new) for old, new in idents]
    frx = [(re.compile(r"(?<![A-Za-z0-9_.\-])" + re.escape(os.path.basename(o))
                       + r"(?![A-Za-z0-9_])"), os.path.basename(n), o, n) for o, n in files]
    paths = [p for p in project_files(root, a.only) if kind(p)
             and not os.path.relpath(p, root).startswith(("migrate/", "CHANGELOG"))]

    # collisions: a new name already used as an identifier in the project's assembler code
    news = {new for _, new in idents if "*" not in new}
    used = {}
    for p in paths:
        k = kind(p)
        if k != "asm":
            continue
        for line in open(p, errors="replace"):
            for code, seg in SPLIT[k](line):
                if code:
                    for w in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", seg):
                        if w in news:
                            used.setdefault(w, set()).add(os.path.relpath(p, root))
    # (only when the old name is still there: a project already migrated is not a collision)
    olds = {o for o, _ in idents if "*" not in o}
    present = set()
    for p in paths:
        if kind(p) == "asm":
            for line in open(p, errors="replace"):
                for code, seg in split_asm(line):
                    if code:
                        present.update(w for w in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", seg)
                                       if w in olds)
    back = {n: o for o, n in idents}
    collisions = {w: f for w, f in used.items() if back[w] in present}
    if collisions:
        print("COLLISIONS (new name already used; rename it first, nothing written):")
        for w, f in sorted(collisions.items()):
            print(f"  {w}: {', '.join(sorted(f))}")
        if a.write:
            sys.exit(1)

    total, left = 0, {}
    for p in paths:
        k = kind(p)
        text = open(p, errors="surrogateescape").read()
        lines = text.split("\n")
        out, n = [], 0
        for line in lines:
            segs = SPLIT[k](line) if k in SPLIT else [(False, line)]
            new_line = ""
            for code, seg in segs:
                if code:
                    for old, r, rep, _ in rx:
                        seg, c = r.subn(rep, seg)
                        n += c
                else:
                    for old, r, _, _ in rx:
                        if "*" not in old and r.search(seg):
                            left.setdefault(old, set()).add(os.path.relpath(p, root))
                new_line += seg
            for r, rep, _, _ in frx:
                new_line, c = r.subn(rep, new_line)
                n += c
            for o, nw in dirs:
                c = new_line.count(o)
                new_line = new_line.replace(o, nw)
                n += c
            out.append(new_line)
        if n:
            total += n
            print(f"{os.path.relpath(p, root)}: {n}")
            if a.write:
                open(p, "w", errors="surrogateescape").write("\n".join(out))
    for o, nw in files + [(d.rstrip("/"), e.rstrip("/")) for d, e in dirs]:
        src, dst = os.path.join(root, o), os.path.join(root, nw)
        if os.path.exists(src):
            print(f"rename {o} -> {nw}")
            if a.write:
                r = subprocess.run(["git", "-C", root, "mv", o, nw], capture_output=True)
                if r.returncode:
                    os.rename(src, dst)
    print(f"{total} replacements" + ("" if a.write else " (dry run: --write to apply)"))
    if left:
        print("old names left in comments or prose (translate by hand):")
        for old, f in sorted(left.items()):
            print(f"  {old}: {', '.join(sorted(f))}")


if __name__ == "__main__":
    main()
