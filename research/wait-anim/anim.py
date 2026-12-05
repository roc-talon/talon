#!/usr/bin/env python3
"""Wait animations for tln: prototype.

    python3 anim.py download|compile|minimal [--width N] [--no-color] [--unknown]
    python3 anim.py dump        # write frames/*.txt and frames/frames.json, update preview.html

Shape (ports to Roc):
    sprites  : Dict Str (List Str)          rows of text, ' ' is transparent
    scene    : List { sprite, x, y, paint }  a pure function of the state
    compose  : width, height, scene -> Frame  (Frame = { rows : List Str, paint : List Str })
    step     : State, Input -> State          one tick (10 fps; the compile strip 20 fps)
"""
import json
import math
import os
import re
import sys
import time
import unicodedata

FPS = 10  # download strip and minimal line
CP_FPS = 20  # compile strip: 20 fps, so that a peck can be a quick dip
ART_ROWS = 3  # rows 0..2: scene. Row 2 is the ground row.
ROWS = 4  # plus one text row

# ---------------------------------------------------------------------------
# Sprites. ' ' is transparent. Every character is one column wide.
# The ground is a light line "─" at the middle of row 2. The bird walks to the right.
# Feet are a side view: the leg "┃", a short back digit (the hallux) and a
# longer front digit. Planted digits are heavy and flat on the ground line.
# Lifted digits sag: they are light and their tips curl down.
# ---------------------------------------------------------------------------
SPRITES = {
    # one foot, planted. The leg is column 1.
    "foot": [" ┃   ",
             " ┃   ",
             "╺┻━━╸"],
    # one foot, lifted one row: the digits hang and curl
    "foot_up": [" ┃   ",
                "╭┸─╮ "],
    # the package on the ground: 1 row high, it sits on the ground line
    "box": ["▗▄▄▄▖",
            "▝▀▀▀▘"],
    # talons closed on the package (x = box x - 1). The digits hook round its sides.
    "grab": [" ┃   ┃ ",
             "┏┻   ┻┓",
             "┗     ┛"],
    "box_held": ["  ▄▄▄  ",
                 " ▀▀▀▀▀ "],
    "box_row": [" █████ "],  # the held box half a row higher: one full row
    "grab_row": [" ┃   ┃ ",  # talons for box_row: the hooks hold its sides
                 "┗     ┛"],
    # motion lines behind the package
    "trail": ["- -"],
    # beak, side view, line style like the feet: it points down, the front edge is
    # straight, the tip "╹" ends on the ground line. y = 0 is a hit; y = -1 is half in.
    "beak": ["╲━┓",
             " ╲┃",
             "  ╹"],
    "grain": ["•"],
    "dust": ["' '"],
}

# Paint keys -> colour. Text is the same without colour.
PAINT = {  # key: (truecolor, 256-colour, bold)
    "f": ("#a371f9", 141, False),  # feet
    "k": ("#f0a030", 214, False),  # beak
    "b": ("#e9ddff", 189, False),  # package
    "g": ("#4a4458", 239, False),  # ground
    "s": ("#d8cca8", 187, False),  # grain
    "d": ("#8a8496", 245, False),  # dust, trail, dim text
    "t": (None, None, True),  # label text (bold, default colour)
    "c": ("#a371f9", 141, True),  # check mark
    "p": ("#7c38f5", 99, False),  # progress bar fill
    " ": (None, None, False),
}


# ---------------------------------------------------------------------------
# compose: place sprites on an empty grid. Later items draw over earlier ones.
# Clip at all edges, so sprites can enter and leave the strip.
# ---------------------------------------------------------------------------
def compose(width, height, scene):
    chars = [[" "] * width for _ in range(height)]
    paint = [[" "] * width for _ in range(height)]
    for item in scene:
        rows = item["rows"] if "rows" in item else SPRITES[item["sprite"]]
        x0, y0, key = int(math.floor(item["x"])), item["y"], item["paint"]
        for dy, row in enumerate(rows):
            y = y0 + dy
            if y < 0 or y >= height:
                continue
            for dx, ch in enumerate(row):
                x = x0 + dx
                if ch != " " and 0 <= x < width:
                    chars[y][x] = ch
                    paint[y][x] = key
    return ["".join(r) for r in chars], ["".join(r) for r in paint]


def ground_row(width, world_offset=0):
    """The ground: a light line with a few grass blades (╵).
    The blades are a fixed pattern in world space, so they scroll when the camera moves."""
    out = []
    for i in range(width):
        u = i + world_offset
        h = (u * 2654435761) >> 7 & 15
        out.append("╵" if h == 0 else "─")
    return "".join(out)


def text_row(width, left, right):
    """Label left, numbers right. Cut the label first when the width is small."""
    left = " " + left
    right = right + " "
    room = width - len(right) - 1
    if len(left) > room:
        left = left[: max(0, room - 1)] + "…" if room > 1 else ""
    pad = width - len(left) - len(right)
    row = left + " " * pad + right
    paint = "t" * len(left) + " " * pad + "d" * len(right)
    return row[:width], paint[:width]


# ---------------------------------------------------------------------------
# Walking: two feet that do not cross (a side view where feet cross reads as
# one foot at this size). c = body position in world columns.
# One cycle moves the body STRIDE columns:
#   u in [1, 2): front foot lifted, moves STRIDE forward
#   u in [3, 4): back foot lifted, moves STRIDE forward
#   else       : both planted
# The legs are GAP columns apart (back foot just moved) or GAP + STRIDE (front foot just moved).
# Values of c with u = 0 have both feet planted, so stop there.
# ---------------------------------------------------------------------------
STRIDE = 4
GAP = 7  # leg to leg; a planted foot is 5 wide, so the digits never touch


def feet_at(c):
    """[(pos, lifted)] for the back and the front foot. pos is relative to the world."""
    k = math.floor(c / STRIDE)
    u = c - k * STRIDE
    base = k * STRIDE
    # front foot
    if u < 1:
        f = (base + GAP, False)
    elif u < 2:
        f = (base + GAP + (u - 1) * STRIDE, True)
    else:
        f = (base + GAP + STRIDE, False)
    # back foot
    if u < 3:
        b = (base, False)
    else:
        b = (base + (u - 3) * STRIDE, True)
    return [b, f]


def feet_scene(c, screen_x):
    """Two walking feet for body position c. The body centre is drawn at screen_x."""
    out = []
    for pos, up in feet_at(c):
        x = screen_x + (pos - c) - GAP // 2 - 1  # the sprite starts 1 column left of the leg
        out.append({"sprite": "foot_up" if up else "foot", "x": round(x), "y": 0, "paint": "f"})
    return out


def hop_scene(c, screen_x):
    """Both feet together: one hop moves STRIDE columns; the feet are up in the middle."""
    k = math.floor(c / STRIDE)
    u = c - k * STRIDE
    up = 1.2 <= u < STRIDE - 0.4
    pos = c if up else k * STRIDE
    spr = "foot_up" if up else "foot"
    x = screen_x + (pos - c) - GAP // 2 - 1
    return [{"sprite": spr, "x": round(x), "y": 0, "paint": "f"},
            {"sprite": spr, "x": round(x) + GAP, "y": 0, "paint": "f"}]


def fmt_mb(n):
    return f"{n / 1e6:.1f}"


# ---------------------------------------------------------------------------
# Download strip
# ---------------------------------------------------------------------------
SNATCH = ["hop", "hop", "land", "land", "grab", "grab", "grab", "lift", "lift"]


# Carried box: it bobs by time (not by progress) in an inverted cycloid.
# Keyframes from x = θ - sin θ, height = 3 - 3 (1 - cos θ) / 2 (one arch, θ = 0..2π),
# sampled at even steps of x and cut to 4 levels in HALF rows: 0 = on the ground,
# 3 = the top of the box at the top edge (still fully in view). So the box spans
# all 3 rows. Sharp cusps at the top, long round arcs at the bottom.
BOB_TICKS = 10  # one bounce: 1.0 s at 10 fps


def cycloid_levels(n=BOB_TICKS, top=3):
    out = []
    for k in range(n):
        x = 2 * math.pi * k / n
        th = x
        for _ in range(50):  # Newton: solve θ - sin θ = x
            th -= (th - math.sin(th) - x) / max(1e-9, 1 - math.cos(th))
            th = min(max(th, 0.0), 2 * math.pi)
        out.append(top - round((1 - math.cos(th)) / 2 * top))
    return out


BOB = cycloid_levels(top=4)  # [4, 2, 1, 0, 0, 0, 0, 0, 1, 2]: lift in half rows over the lowest place
BOB_START = 2  # the carry starts just after the top cusp, low, like the lift frames

# Take-off: after the grab the camera rises with the bird, so the ground goes down
# and out of view, by time. One glyph a stage: "─" (middle of row 2), "▁" (bottom of
# row 2), then none. In the unknown-total loop the ground comes back up the same
# way (reversed) when the next walk starts.
GROUND_STAGES = ["─", "▁", None]
GROUND_TICKS = 3  # ticks a stage: the drop takes 0.6 s


def dl_ground(s):
    """The ground glyph now, or None when it is out of view."""
    if s["phase"] == "carry":
        k = (s["tick"] - s["carry_tick"]) // GROUND_TICKS
        return GROUND_STAGES[min(k, len(GROUND_STAGES) - 1)]
    if s["phase"] == "walk" and s.get("walk_tick") is not None:  # the ground comes back
        k = (s["tick"] - s["walk_tick"]) // GROUND_TICKS
        return GROUND_STAGES[max(0, len(GROUND_STAGES) - 1 - k)]
    return "─"


def dl_init(width):
    return {"x": -10.0, "phase": "walk", "t": 0, "tick": 0, "moved": False}


def dl_box_x(width):
    return width // 2 - 2


def dl_step(s, width, progress):
    """progress: 0..1, or None when the total is not known (then loop)."""
    s = dict(s)
    s["tick"] += 1
    bx = dl_box_x(width)
    if progress is None:
        target = s["x"] + 1.0  # constant walk; loops at the right edge
    else:
        target = -10 + progress * (width + 10)  # 1.0 = off the right edge
    move = max(0.0, min(target - s["x"], 1.5))  # smooth: at most 1.5 columns a tick
    s["moved"] = move > 0.05
    if s["phase"] == "walk":
        s["x"] += move
        # stop when the front digit comes near the box, then hop onto it
        front = max(f["x"] for f in feet_scene(s["x"], s["x"]))
        if front + 4 >= bx - 2:
            s["phase"], s["t"] = "snatch", 0
    elif s["phase"] == "snatch":
        s["t"] += 1
        if s["t"] >= len(SNATCH):
            s["phase"], s["x"], s["carry_tick"] = "carry", float(bx + 2), s["tick"]
    else:
        s["x"] += move
        if progress is None and s["x"] > width + 6:
            s.update(x=-10.0, phase="walk", walk_tick=s["tick"])
    return s


def dl_scene(s, width):
    bx = dl_box_x(width)
    sc = []
    g = dl_ground(s)
    if g:  # flat; it scrolls only down, at the take-off
        sc.append({"rows": [g * width], "x": 0, "y": 2, "paint": "g"})
    if s["phase"] == "walk":
        if g == "─":  # a new box only when the ground is back
            sc.append({"sprite": "box", "x": bx, "y": 1, "paint": "b"})
        sc += feet_scene(s["x"], s["x"])
    elif s["phase"] == "snatch":
        step = SNATCH[s["t"]]
        if step in ("hop", "land"):  # back foot before the box, front foot after it
            sc.append({"sprite": "box", "x": bx, "y": 1, "paint": "b"})
            spr = "foot_up" if step == "hop" else "foot"
            sc.append({"sprite": spr, "x": bx - 6, "y": 0, "paint": "f"})
            sc.append({"sprite": spr, "x": bx + 5, "y": 0, "paint": "f"})
        else:  # grab on the ground, then lift one row: the legs leave the top edge
            y = 0 if step == "grab" else -1
            sc.append({"sprite": "grab", "x": bx - 1, "y": y, "paint": "f"})
            sc.append({"sprite": "box_held", "x": bx - 1, "y": y + 1, "paint": "b"})
    else:  # carry: the box and the feet that hold it bob by time; the legs clip at the top
        x = s["x"] - 3
        lift = BOB[(s["tick"] - s["carry_tick"] + BOB_START) % len(BOB)]
        # the top of the box, in half rows from the top edge: 0 (top row) .. 4 (bottom row).
        # While the ground is still in view, the box stays on or above it (h <= 3).
        h = 4 - lift if dl_ground(s) is None else min(3, 4 - lift)
        if h % 2:  # the box straddles two rows: ▄ over ▀
            y = (h - 1) // 2
            sc.append({"sprite": "grab", "x": x, "y": y - 1, "paint": "f"})
            sc.append({"sprite": "box_held", "x": x, "y": y, "paint": "b"})
            low = y + 1
        else:  # the box fills one row: the hooks hold its sides
            y = h // 2
            sc.append({"sprite": "grab_row", "x": x, "y": y - 1, "paint": "f"})
            sc.append({"sprite": "box_row", "x": x, "y": y, "paint": "b"})
            low = y
        if s["moved"] and lift > 0:  # motion lines next to the low edge of the box
            sc.append({"sprite": "trail", "x": x - 4, "y": low, "paint": "d"})
    return sc


def dl_frame(s, width, name, done, total, rate):
    rows, paint = compose(width, ART_ROWS, dl_scene(s, width))
    if total:
        right = f"{fmt_mb(done)} / {fmt_mb(total)} MB  {100 * done / total:3.0f}%  {fmt_mb(rate)} MB/s"
        if width < 56:
            right = f"{fmt_mb(done)}/{fmt_mb(total)} MB {100 * done / total:3.0f}%"
    else:
        right = f"{fmt_mb(done)} MB  {fmt_mb(rate)} MB/s"
    t, p = text_row(width, name, right)
    return {"rows": rows + [t], "paint": paint + [p]}


# ---------------------------------------------------------------------------
# Compile strip: the camera follows the bird. It walks, stops, pecks, walks on.
# ---------------------------------------------------------------------------
# (columns to move, how, pecks), repeated. Every stop is a multiple of STRIDE,
# so the feet are planted when the bird stops. A burst is 2 to 4 pecks.
PLAN = [(12, "walk", 3), (8, "hop", 2), (16, "walk", 4), (8, "hop", 2)]
SPEED = {"walk": 0.3, "hop": 0.4}  # columns a tick (20 fps)
# One peck, 4 ticks at 20 fps (0.2 s): half in, hit, half in, out of view.
# Between pecks the beak is above the top edge, so each peck is a quick dip.
PECK = [-1, 0, -1, None]
# Between two pecks of a burst the beak is out of view for a random 0.5 to 1.5 s
# (GAP_MIN..GAP_MAX ticks). The random numbers come from an LCG in the state,
# so step stays pure and the frames are the same on every run.
GAP_MIN, GAP_MAX = 10, 30
SEED = 2026
PRE, POST = 6, 6  # ticks without the beak before and after a burst
BEAK_AHEAD = 9  # beak sprite x relative to body x; its tip is at + 2


def stop_points():
    """World x of every stop (repeating plan) and its peck count."""
    c, i = 0.0, 0
    while True:
        dist, _, pecks = PLAN[i % len(PLAN)]
        c += dist
        yield c, pecks
        i += 1


def cp_init():
    return {"c": 0.0, "seg": 0, "phase": "walk", "t": 0, "eaten": set(), "rng": SEED, "starts": []}


def lcg(r):
    """Next state of a 31-bit LCG (the glibc constants). Easy to port: U64 math, then a mask."""
    return (r * 1103515245 + 12345) & 0x7FFFFFFF


def burst_starts(rng, pecks):
    """(new rng, the tick of each peck in a stop). Random gaps of GAP_MIN..GAP_MAX ticks."""
    starts, t = [], PRE
    for i in range(pecks):
        starts.append(t)
        rng = lcg(rng)
        t += len(PECK) + GAP_MIN + (rng >> 16) % (GAP_MAX - GAP_MIN + 1)
    return rng, starts


def cp_stops(n):
    out, g = [], stop_points()
    for _ in range(n):
        out.append(next(g))
    return out


def beak_y(t, starts):
    """Beak y at tick t of a stop, or None when it is out of view."""
    for st in starts:
        if st <= t < st + len(PECK):
            return PECK[t - st]
    return None


def cp_step(s):
    s = dict(s)
    stop_c, pecks = cp_stops(s["seg"] + 1)[s["seg"]]
    if s["phase"] == "walk":
        s["c"] = min(s["c"] + SPEED[PLAN[s["seg"] % len(PLAN)][1]], stop_c)
        if s["c"] >= stop_c:
            s["phase"], s["t"] = "peck", 0
            s["rng"], s["starts"] = burst_starts(s["rng"], pecks)
    else:
        s["t"] += 1
        last = s["starts"][-1]
        if s["t"] == last + 1:  # the last hit eats the grain
            s["eaten"] = s["eaten"] | {s["seg"]}
        if s["t"] >= last + len(PECK) + POST:
            s["phase"], s["seg"] = "walk", s["seg"] + 1
    return s


def cp_scene(s, width):
    cam = width // 3  # screen x of the body
    off = int(round(s["c"])) - cam
    sc = [{"rows": [ground_row(width, off)], "x": 0, "y": 2, "paint": "g"}]
    for i, (stop_c, _) in enumerate(cp_stops(s["seg"] + 3)):
        if i not in s["eaten"]:
            gx = stop_c + BEAK_AHEAD + 2 - off  # under the beak tip
            sc.append({"sprite": "grain", "x": round(gx), "y": 2, "paint": "s"})
    if s["phase"] == "walk" and PLAN[s["seg"] % len(PLAN)][1] == "hop":
        sc += hop_scene(s["c"], cam)
    else:
        sc += feet_scene(s["c"], cam)
    if s["phase"] == "peck":
        y = beak_y(s["t"], s["starts"])
        if y is not None:
            bx = cam + BEAK_AHEAD
            sc.append({"sprite": "beak", "x": bx, "y": y, "paint": "k"})
            if y == 0:
                sc.append({"sprite": "dust", "x": bx + 1, "y": 2, "paint": "d"})
    return sc


def cp_frame(s, width, label, secs):
    rows, paint = compose(width, ART_ROWS, cp_scene(s, width))
    t, p = text_row(width, label, f"{secs:4.1f} s")
    return {"rows": rows + [t], "paint": paint + [p]}


# ---------------------------------------------------------------------------
# Minimal: one row. The bird is the progress head. It flies to the right; the
# filled part is its trail.
#   roc 0.1.0  ━━━━━━━━━━━━━━━╲✓╱───────────────────   42.1/95.0 MB  44%
# ---------------------------------------------------------------------------
# The check mark is the bird's body; two strokes are its wings.
# Level wings are a short "-", not "─", so that they do not melt into the trail.
WING_POSES = {"up": ("╲", "╱"), "mid": ("-", "-"), "down": ("╱", "╲")}
# Two flaps, then a short glide with the wings level. 2 ticks a pose; 2 s a loop.
FLAP = ["up", "mid", "down", "mid", "up", "mid", "down", "mid", "mid", "mid"]
TRAIL = "━"  # the filled part, behind the bird
TRACK = "─"  # the part still to go (dim)
TAIL = "╌──━━"  # total not known: a short trail that fades, far end first
BIRD = 5  # columns: a space, wing, check mark, wing, a space


def wings(tick):
    return WING_POSES[FLAP[(tick // 2) % len(FLAP)]]


def lane_known(cells, frac, tick):
    """[(text, paint)] for a lane of `cells` columns: trail, bird, track."""
    p = round(max(0.0, min(1.0, frac)) * (cells - BIRD))
    wl, wr = wings(tick)
    return [(TRAIL * p, "p"), (f" {wl}✓{wr} ", " ccc "), (TRACK * (cells - BIRD - p), "g")]


def lane_loop(cells, tick, speed=0.8):
    """Total not known: the bird flies across, wraps, and pulls a short fading trail."""
    period = cells + BIRD + len(TAIL)
    x = int(tick * speed) % period - BIRD  # bird column; starts off the left edge
    wl, wr = wings(tick)
    row = [" "] * cells
    paint = [" "] * cells
    for i, ch in enumerate(TAIL):  # tail right behind the bird
        cx = x - len(TAIL) + i
        if 0 <= cx < cells:
            row[cx], paint[cx] = ch, "g" if i < 3 else "p"
    for i, ch in enumerate(f" {wl}✓{wr} "):
        if 0 <= x + i < cells:
            row[x + i], paint[x + i] = ch, "c" if ch != " " else " "
    return [("".join(row), "".join(paint))]


def mini_frame(width, tick, label, done=None, total=None, rate=None, secs=None):
    if done is None:  # compile: label, the bird flies in a lane, time
        right = f"  {secs:4.1f} s "
        name = f" {label}  "
        cells = width - len(name) - len(right)
        if cells < 12:  # narrow: cut the label
            name = " " + label[: max(0, width - len(right) - 12 - 4)] + "…  "
            cells = width - len(name) - len(right)
        parts = lane_loop(cells, tick)
    else:
        if total:  # fixed width, so that the lane does not change length
            tot = fmt_mb(total)
            right = f"  {fmt_mb(done):>{len(tot)}}/{tot} MB {100 * done / total:3.0f}% "
        else:
            right = f"  {fmt_mb(done):>6} MB "
        name = f" {label}  "
        cells = width - len(name) - len(right)
        if cells < 12:  # narrow: drop the label
            name = " "
            cells = width - len(name) - len(right)
        parts = lane_known(cells, done / total, tick) if total else lane_loop(cells, tick)
    row = name + "".join(s for s, _ in parts) + right
    paint = "t" * len(name) + "".join(k if len(k) == len(s) else k * len(s) for s, k in parts) + "d" * len(right)
    return {"rows": [row], "paint": [paint]}


# ---------------------------------------------------------------------------
# Finish line: the strip collapses to this one row.
# ---------------------------------------------------------------------------
def finish_line(label, size=None, secs=0.0):
    parts = ["✓", label] + ([f"{fmt_mb(size)} MB"] if size else []) + [f"{secs:.1f} s"]
    return "  ".join(parts[:1]) + " " + "  ".join(parts[1:])


# ---------------------------------------------------------------------------
# Fake inputs (about 10 s at 10 fps) and frame lists
# ---------------------------------------------------------------------------
TOTAL = 95.0e6
NFRAMES = 100


def fake_download(n=NFRAMES):
    """Bytes done per tick: fast, a stall near 30 %, then steady."""
    rates = []
    for i in range(n):
        r = 1.0 + 0.4 * math.sin(i / 5)
        if 25 <= i < 34:
            r = 0.05
        rates.append(r)
    scale = TOTAL / sum(rates)
    done, out = 0.0, []
    for i, r in enumerate(rates):
        done = min(TOTAL, done + r * scale)
        out.append((done, r * scale * FPS))
    out[-1] = (TOTAL, out[-1][1])
    return out


def download_frames(width, unknown=False, n=NFRAMES):
    s = dl_init(width)
    frames = []
    for i, (done, rate) in enumerate(fake_download(n)):
        s = dl_step(s, width, None if unknown else done / TOTAL)
        frames.append(dl_frame(s, width, "roc 0.1.0", done, None if unknown else TOTAL, rate))
    return frames


def compile_frames(width, n=2 * NFRAMES):
    s = cp_init()
    frames = []
    for i in range(n):
        s = cp_step(s)
        frames.append(cp_frame(s, width, "checking main.roc on roc 0.1.0", i / CP_FPS))
    return frames


def minimal_frames(width, kind="download", n=NFRAMES):
    frames = []
    if kind == "compile":
        for i in range(n):
            frames.append(mini_frame(width, i, "checking main.roc on roc 0.1.0", secs=i / FPS))
        return frames
    for i, (done, rate) in enumerate(fake_download(n)):
        frames.append(mini_frame(width, i, "roc 0.1.0", done, None if kind == "unknown" else TOTAL, rate))
    return frames


def check_widths(frames, width):
    """Every row: exactly `width` columns, no wide characters, paint the same length."""
    for i, f in enumerate(frames):
        assert len(f["rows"]) == len(f["paint"]), i
        for r, p in zip(f["rows"], f["paint"]):
            assert len(r) == width == len(p), (i, len(r), len(p), r)
            for ch in r:
                assert unicodedata.east_asian_width(ch) not in ("W", "F"), (i, ch)
                assert unicodedata.category(ch) not in ("Mn", "Me", "Cf"), (i, ch)


# ---------------------------------------------------------------------------
# Terminal player
# ---------------------------------------------------------------------------
def sgr(key, color):
    if not color or key == " ":
        return "\x1b[0m"
    hexc, _, bold = PAINT[key]
    out = "\x1b[0m" + ("\x1b[1m" if bold else "")
    if hexc:
        if os.environ.get("COLORTERM") in ("truecolor", "24bit"):
            r, g, b = (int(hexc[i : i + 2], 16) for i in (1, 3, 5))
            out += f"\x1b[38;2;{r};{g};{b}m"
        else:
            out += f"\x1b[38;5;{PAINT[key][1]}m"
    return out


def paint_row(row, paint, color):
    if not color:
        return row
    out, cur = [], None
    for ch, k in zip(row, paint):
        if k != cur:
            out.append(sgr(k, color))
            cur = k
        out.append(ch)
    return "".join(out) + "\x1b[0m"


def play(frames, final, color, fps=FPS):
    """Draw: every row ends with a newline, so the cursor waits under the strip.
    Next frame: cursor up N rows, then rewrite each row and clear to the end of the line.
    Finish: cursor up N rows, write the final line, clear everything under it."""
    w = sys.stdout.write
    if not sys.stdout.isatty():  # no animation: only the final line
        w(final + "\n")
        return
    n = len(frames[0]["rows"])
    w("\x1b[?25l")  # hide the cursor
    try:
        for i, f in enumerate(frames[: 30 * fps]):  # frame limit: 30 s at most
            if i > 0:
                w(f"\x1b[{n}A")
            for r, p in zip(f["rows"], f["paint"]):
                w("\r" + paint_row(r, p, color) + "\x1b[K\n")
            sys.stdout.flush()
            time.sleep(1 / fps)
        w(f"\x1b[{n}A\r" + paint_row(final, "c" + " " * (len(final) - 1), color) + "\x1b[K\n\x1b[J")
    finally:
        w("\x1b[?25h\x1b[0m")  # show the cursor again, also after Ctrl-C
        sys.stdout.flush()


# ---------------------------------------------------------------------------
# Dump: text files for review, JSON for preview.html
# ---------------------------------------------------------------------------
HERE = os.path.dirname(os.path.abspath(__file__))


def all_sets():
    sets = {}
    for w in (80, 48):
        sets[f"download-{w}"] = (download_frames(w), finish_line("roc 0.1.0", TOTAL, 9.9), FPS)
        sets[f"download-unknown-{w}"] = (download_frames(w, unknown=True), finish_line("roc 0.1.0", TOTAL, 9.9), FPS)
        sets[f"compile-{w}"] = (compile_frames(w), finish_line("checked main.roc on roc 0.1.0", None, 9.9), CP_FPS)
        sets[f"minimal-{w}"] = (minimal_frames(w), finish_line("roc 0.1.0", TOTAL, 9.9), FPS)
        sets[f"minimal-unknown-{w}"] = (minimal_frames(w, "unknown"), finish_line("roc 0.1.0", TOTAL, 9.9), FPS)
        sets[f"minimal-compile-{w}"] = (minimal_frames(w, "compile"), finish_line("checked main.roc on roc 0.1.0", None, 9.9), FPS)
    for name, (frames, _, _) in sets.items():
        check_widths(frames, int(name.rsplit("-", 1)[1]))
    return sets


def dump():
    sets = all_sets()
    os.makedirs(os.path.join(HERE, "frames"), exist_ok=True)
    for name, (frames, final, fps) in sets.items():
        if not name.endswith("-80"):
            continue
        with open(os.path.join(HERE, "frames", name[:-3] + ".txt"), "w") as fh:
            fh.write(f"# {name[:-3]}: {len(frames)} frames, {fps} fps, width 80. '|' marks the strip edges.\n")
            for i, f in enumerate(frames):
                fh.write(f"--- frame {i}\n")
                for r in f["rows"]:
                    fh.write("|" + r + "|\n")
            fh.write(f"--- final line\n{final}\n")
    data = {k: {"frames": v[0], "final": v[1], "fps": v[2]} for k, v in sets.items()}
    data["_paint"] = {k: v[0] for k, v in PAINT.items()}
    data["_fps"] = FPS
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    with open(os.path.join(HERE, "frames", "frames.json"), "w") as fh:
        fh.write(blob)
    page_path = os.path.join(HERE, "preview.html")
    with open(page_path) as fh:
        page = fh.read()
    page = re.sub(r"(<script id=\"frames\" type=\"application/json\">).*?(</script>)",
                  lambda m: m.group(1) + blob.replace("</", "<\\/") + m.group(2), page, flags=re.S)
    with open(page_path, "w") as fh:
        fh.write(page)
    print("wrote", ", ".join(sorted(sets)))


def main(argv):
    args = argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
        return
    kind = args[0]
    width = None
    if "--width" in args:
        width = int(args[args.index("--width") + 1])
    color = "--no-color" not in args and not os.environ.get("NO_COLOR")
    unknown = "--unknown" in args
    if kind == "dump":
        dump()
        return
    if width is None:
        try:
            width = os.get_terminal_size().columns
        except OSError:
            width = 80
        width = max(40, min(width, 100))
    if kind == "download":
        play(download_frames(width, unknown), finish_line("roc 0.1.0", TOTAL, 9.9), color)
    elif kind == "compile":
        play(compile_frames(width), finish_line("checked main.roc on roc 0.1.0", None, 9.9), color, CP_FPS)
    elif kind == "minimal":
        play(minimal_frames(width, "unknown" if unknown else "download"), finish_line("roc 0.1.0", TOTAL, 9.9), color)
        play(minimal_frames(width, "compile", 50), finish_line("checked main.roc on roc 0.1.0", None, 5.0), color)
    else:
        print(__doc__)


if __name__ == "__main__":
    main(sys.argv)
