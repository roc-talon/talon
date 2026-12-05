#!/usr/bin/env python3
"""Slice 295 (CLI R-DA17 to R-DA20): expected values of tests/unit/StripTest.roc and of the L2 strip cases, from the approved
reference research/wait-anim/anim.py (read only, approved by the user on 2026-12-04).

    python3 -I tests/fixtures/wait-anim/pins.py phases     # the phase of each step (to pick the pinned frames)
    python3 -I tests/fixtures/wait-anim/pins.py test       # the generated part of tests/unit/StripTest.roc
    python3 -I tests/fixtures/wait-anim/pins.py l2         # the strip draw lines of the L2 cases

The picture rows (rows 0 to 2) and their paint keys are the reference's own output. The text row (row 3) is the TW24 proposal of the
test agent (`roc_text`), with the numbers of the 1-row line of slice 294 (`Progress`): the reference text differs there.
"""
import importlib.util
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
spec = importlib.util.spec_from_file_location("anim", os.path.join(ROOT, "research", "wait-anim", "anim.py"))
A = importlib.util.module_from_spec(spec)
spec.loader.exec_module(A)

TOTAL = 95_000_000


def inputs():
    """The 100 ticks of the reference's fake download (anim.py fake_download), bytes rounded to whole bytes."""
    return [int(round(d)) for d, _ in A.fake_download()]


# --- the Roc text of slice 294 (Progress, Toolchain.size_text) ----------------------------------------------
def tenths(n):
    return f"{n // 10}.{n % 10}"


def size_text(b):
    if b < 1000:
        return f"{b} B"
    if b < 999_950:
        return f"{tenths((b + 50) // 100)} KB"
    if b < 999_950_000:
        return f"{tenths((b + 50_000) // 100_000)} MB"
    return f"{tenths((b + 50_000_000) // 100_000_000)} GB"


def sizes_text(done, total):
    if total < 1000:
        return f"{done}/{total} B"
    if total < 999_950:
        return f"{tenths((done + 50) // 100)}/{tenths((total + 50) // 100)} KB"
    if total < 999_950_000:
        return f"{tenths((done + 50_000) // 100_000)}/{tenths((total + 50_000) // 100_000)} MB"
    return f"{tenths((done + 50_000_000) // 100_000_000)}/{tenths((total + 50_000_000) // 100_000_000)} GB"


def seconds(ms):
    return f"{tenths(ms // 100)} s"


def roc_text(width, wait):
    """TW24 proposal: the text row of a strip. Label left, numbers right (R-DA16 order), the reference's `text_row` cut."""
    kind = wait[0]
    if kind == "dl":
        _, name, done, total, ms = wait
        if total is None:
            right = size_text(done)
        else:
            kept = min(done, total)
            pct = 100 if total == 0 else kept * 100 // total
            rate = size_text(0 if ms == 0 else kept * 1000 // ms)
            right = f"{sizes_text(kept, total)}  {pct}%  {rate}/s" if width >= 56 else f"{sizes_text(kept, total)}  {pct}%"
        left = name
    else:
        _, label, ms = wait
        left = ("checking " if kind == "check" else "building ") + label
        right = seconds(ms)
    return A.text_row(width, left, right)


# --- color (Design Q702, TW24 proposal of the escapes) ----------------------------------------------------------
def sgr(key):
    """The SGR parameters of a paint key: the 256-color code of the reference PAINT, `1` for bold. Empty: no style."""
    if key == " ":
        return ""
    _, code, bold = A.PAINT[key]
    parts = (["1"] if bold else []) + ([f"38;5;{code}"] if code is not None else [])
    return ";".join(parts)


def color_row(row, paint, esc="\x1b"):
    """Each run of one paint key with a style: ESC[<sgr>m, the cells, ESC[0m. Cells of the key ' ' have no escape."""
    out, i = [], 0
    while i < len(row):
        j = i
        while j < len(row) and paint[j] == paint[i]:
            j += 1
        p = sgr(paint[i])
        out.append(f"{esc}[{p}m{row[i:j]}{esc}[0m" if p else row[i:j])
        i = j
    return "".join(out)


# --- runs -----------------------------------------------------------------------------------------------------
def dl_run(width, unknown=False):
    """[(state, frame)] for each of the 100 ticks: step, then draw (anim.py download_frames)."""
    s = A.dl_init(width)
    out = []
    for i, done in enumerate(inputs()):
        s = A.dl_step(s, width, None if unknown else done / TOTAL)
        rows, paint = A.compose(width, A.ART_ROWS, A.dl_scene(s, width))
        t, p = roc_text(width, ("dl", "roc 0.1.0", done, None if unknown else TOTAL, (i + 1) * 100))
        out.append((dict(s), rows + [t], paint + [p]))
    return out


def cp_run(width, n=200):
    s = A.cp_init()
    out = []
    for i in range(n):
        s = A.cp_step(s)
        rows, paint = A.compose(width, A.ART_ROWS, A.cp_scene(s, width))
        t, p = roc_text(width, ("check", "main.roc on roc 0.1.0", (i + 1) * 50))
        out.append((dict(s), rows + [t], paint + [p]))
    return out


def roc_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def roc_list(rows):
    return "[" + ", ".join(roc_str(r) for r in rows) + "]"


def phases():
    for w in (80, 48):
        for unknown in (False, True):
            print(f"== download width {w} unknown {unknown}")
            for i, (s, rows, _) in enumerate(dl_run(w, unknown)):
                print(i + 1, s["phase"], round(s["x"], 2), s.get("t"), A.dl_ground(s), "|", rows[0], "|", rows[1], "|", rows[2], "|")
        print(f"== compile width {w}")
        for i, (s, rows, _) in enumerate(cp_run(w)):
            print(i + 1, s["phase"], round(s["c"], 2), s["seg"], s["t"], "|", rows[0], "|", rows[1], "|", rows[2], "|")


def pins_roc(kind, width, steps):
    run = {"download": lambda: dl_run(width), "unknown": lambda: dl_run(width, True), "compile": lambda: cp_run(width)}[kind]()
    for k in steps:
        _, rows, paint = run[k - 1]
        print(f"\t# {kind} at width {width}, after {k} steps")
        print(f"\t({k}, {roc_list(rows)}, {roc_list(paint)}),")


def lcg_roc():
    r, seq = A.SEED, []
    for _ in range(5):
        r = A.lcg(r)
        seq.append(r)
    print("lcg", seq)
    for pecks in (2, 3, 4):
        print("burst", pecks, A.burst_starts(A.SEED, pecks))
    s = A.cp_init()
    for i in range(200):
        s2 = A.cp_step(s)
        if s2["phase"] == "peck" and s["phase"] == "walk":
            print("stop at step", i + 1, "seg", s2["seg"], "rng", s2["rng"], "starts", s2["starts"])
        s = s2


def text_roc():
    for w, l, r in [(80, "roc 0.1.0", "8.3/95.0 MB  8%  8.3 MB/s"), (40, "checking main.roc on roc nightly-2026-10-14-38a3029", "12.3 s"),
                    (48, "checking main.roc on roc 0.1.0", "2.3 s"), (40, "abcdefghijklmnopqrstuvwxyz0123456789", "1.0 s"), (12, "abcdef", "1.0 s")]:
        t, p = A.text_row(w, l, r)
        print(w, roc_str(l), roc_str(r), "->", roc_str(t), roc_str(p))


# --- L2 ---------------------------------------------------------------------------------------------------------
def series_at(series, ms):
    last = 0
    for t, b in series:
        if t <= ms:
            last = b
    return last


def l2_download(width, total, name, series, color=False):
    """The draw lines of a watched download: at each tick ms the strip steps to frame ms // 100 with the size at that tick; a frame from 1000 ms."""
    s, frame, out, drawn = A.dl_init(width), 0, [], False
    for ms in sorted({t for t, _ in series}):
        done = series_at(series, ms)
        target = ms * A.FPS // 1000
        while frame < target:
            s = A.dl_step(s, width, None if total is None else min(done, total) / total)
            frame += 1
        if ms >= 1000:
            rows, paint = A.compose(width, A.ART_ROWS, A.dl_scene(s, width))
            t, tp = roc_text(width, ("dl", name, done, total, ms))
            rows, paint = rows + [t], paint + [tp]
            if color:
                rows = [color_row(r, p, "\\e") for r, p in zip(rows, paint)]
            out.append(f"draw up={3 if drawn else 0}")
            out += ["  | " + r if r else "  |" for r in rows]
            drawn = True
    return out


def l2_compile(width, kind, label, times):
    s, frame, out, drawn = A.cp_init(), 0, [], False
    for ms in times:
        target = ms * A.CP_FPS // 1000
        while frame < target:
            s = A.cp_step(s)
            frame += 1
        if ms >= 1000:
            rows, _ = A.compose(width, A.ART_ROWS, A.cp_scene(s, width))
            t, _ = roc_text(width, (kind, label, ms))
            out.append(f"draw up={3 if drawn else 0}")
            out += ["  | " + r if r else "  |" for r in rows + [t]]
            drawn = True
    return out


def l2():
    d10 = [(500, 4100000), (1000, 8300000), (2000, 16600000), (5072, 42100000), (6200, 95016159)]
    print("== d20 download strip, width 80")
    print("\n".join(l2_download(80, 95016159, "roc 0.1.0", d10)))
    print("== d22 download strip fails after 2 s, width 80")
    print("\n".join(l2_download(80, 95016159, "roc 0.1.0", [(1000, 8300000), (2000, 16600000)])))
    print("== d24 download strip with color, width 80")
    print("\n".join(l2_download(80, 95016159, "roc 0.1.0", d10, color=True)))
    print("== d23 compile strip (a build), width 80")
    print("\n".join(l2_compile(80, "build", "main.roc on roc nightly-2026-10-14-38a3029", [1500, 3100])))


# The pinned frames of tests/unit/StripTest.roc: (run, width, steps, what it shows).
PINS = [
    ("download", 80, [4, 7, 20, 30, 44, 45, 47, 49, 52, 54, 57, 60, 61, 62, 63, 64, 85, 100]),
    ("download", 48, [10, 42, 46, 50, 53, 55, 58, 61, 62, 100]),
    ("unknown", 80, [40, 49, 55, 96, 99, 100]),
    ("unknown", 48, [64, 67, 70, 88, 97, 100]),
    ("compile", 80, [1, 20, 40, 46, 47, 48, 49, 84, 85, 100, 104, 121, 122, 200]),
    ("compile", 48, [20, 47, 85, 104, 200]),
]
TEXTS = [("download", 80, [10, 100]), ("download", 48, [10, 100]), ("unknown", 80, [10]), ("compile", 80, [47]), ("compile", 48, [200])]


def runs():
    out = {}
    for kind, width, _ in PINS + TEXTS:
        if (kind, width) not in out:
            out[(kind, width)] = {"download": lambda: dl_run(width), "unknown": lambda: dl_run(width, True), "compile": lambda: cp_run(width)}[kind]()
    return out


def describe(kind, s):
    if kind == "compile":
        what = s["phase"]
        if s["phase"] == "peck":
            y = A.beak_y(s["t"], s["starts"])
            what += {None: ", the beak out of view", -1: ", the beak half in", 0: ", the beak hits the ground"}[y]
        return what
    g = {"─": "the ground", "▁": "the ground low", None: "no ground"}[A.dl_ground(s)]
    if s["phase"] == "snatch":
        return f"snatch: {A.SNATCH[s['t']]}, {g}"
    return f"{s['phase']}, {g}"


def test_block():
    R = runs()
    print("# --- Generated by `python3 -I tests/fixtures/wait-anim/pins.py test` (the reference anim.py); do not edit by hand ---")
    print()
    for kind, width, steps in PINS:
        run = R[(kind, width)]
        for k in steps:
            s, rows, paint = run[k - 1]
            print(f"# R-DA17 R-DA19: the {kind} strip at width {width} after {k} steps ({describe(kind, s)}): the picture rows and their paint keys are those of the reference.")
            print(f"expect pin({kind}_{width}, {k}) == ({roc_list(rows[:3])}, {roc_list(paint[:3])})")
            print()
    for kind, width, steps in TEXTS:
        run = R[(kind, width)]
        for k in steps:
            _, rows, paint = run[k - 1]
            print(f"# R-DA17 (TW24 proposal): the text row of the {kind} strip at width {width} after {k} steps.")
            print(f"expect text({kind}_{width}, {k}) == ({roc_str(rows[3])}, {roc_str(paint[3])})")
            print()
    print("# --- End of the generated part ---")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "roc"
    if what == "phases":
        phases()
    elif what == "l2":
        l2()
    elif what == "lcg":
        lcg_roc()
    elif what == "text":
        text_roc()
    elif what == "inputs":
        print(inputs())
    elif what == "color":
        R = runs()
        _, rows, paint = R[("compile", 80)][46]
        for r, p in zip(rows, paint):
            print(roc_str(color_row(r, p, "${e}")))
    elif what == "test":
        test_block()
    elif what == "pins":
        pins_roc(sys.argv[2], int(sys.argv[3]), [int(x) for x in sys.argv[4].split(",")])
