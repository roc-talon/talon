# First-run plan: fewer questions, progress, and a shell hint

Status: plan from the user (talon-76 session, 2026-12-04), for talon-ac to scope and schedule. No slice numbers or Q ids here: get them from TalonRegistry (memory: ask ids before naming).

Source: a first-run audit of v0.0.2 in a fresh `ubuntu:24.04` container (curl and ca-certificates only, no C toolchain). The flow works, and `roc main.roc` is fast. The friction is before it:

| Measured friction | Where |
|---|---|
| 4 questions before the first build: `Proceed?` (R-NI15), PATH (R-NI14), share (R-NI16), `Download 1 compiler, 95.0 MB: 0.1.0?` (in `tln init`) | `install/install.sh:126`, `cli/lib/SetupFlow.roc:446-473`, `cli/lib/FirstRunFlow.roc`, `cli/lib/NightlyFlow.roc:208-225` |
| Silent waits: `tln init` 14 s (118 MB plus check and build), `tln roc use nightly` 7 s, installer 6 s | No progress: R-DA6 is not built (`cli/lib/Proxy.roc:75`); `RealJobs.run_jobs!` reports nothing; `install.sh` uses `curl -fsSL` |
| No "open a new shell" hint; `tln` is not found in the shell that ran the install | No rule asks for it (survey of `DESIGN*.md`, `install/`, `cli/`) |
| Spec text in user output: `(DESIGN-CLI.md 6.7)` | `install/install.sh:123`, `install/install.ps1:85-88` |

## User decisions (settled, 2026-12-04)

These are the user's rulings. They change rules of DESIGN-CLI 4, 6.5, 6.7 and the share section. Record them as Q entries in DESIGN.md 9 (ids from TalonRegistry) and change the rule text first.

| # | Decision |
|---|---|
| D1 | One confirmation, used sparingly. A prompt that asks to begin the work that the user's own command names, or to confirm a default, is redundant. Drop it. |
| D2 | A new user meets at most two questions, both during the install: (1) one prompt for all optional changes to the user's files (PATH lines, moving a foreign `roc`, and similar), (2) the share question. The first `tln init` then asks nothing. |
| D3 | Drop `Proceed? [Y/n]` of `install.sh` and `install.ps1` (R-NI15). The command names the install. The setup prompt (D2.1) is the one confirmation. |
| D4 | Merge R-NI13 (move a foreign `roc`) into the setup prompt as one more line of its list. One answer covers the list. |
| D5 | Drop the download question for a download that the command names or that is its obvious result: the compiler of `tln init` (R-NI12 and the `roc_install` prompt that init shows), `tln roc install/use/default/update` (R-NI6), and Zig for a source build (R-NI6). Progress output (D8) replaces the question. The non-interactive answers do not change (they already download). |
| D6 | Ask the share question during the install: `tln setup` asks it after the setup prompt, when it has a terminal (today R-SH11 exempts `setup`). The first-run rule R-SH11 stays as the fallback for a user who installed without a terminal or with `--yes`. `--yes` still does not answer it (R-NM10, R-NM12). |
| D7 | New wording of the share question: simple and not scary. Do not use the word "compatibility" or "probe": it makes the reader think that Talon sends their system configuration. Say what is sent in plain words, and that it is not their code, files or system. Proposal below. |
| D8 | Long waits show an animation (spec below). Changed by the user, 2026-12-04 (Design Q695): the 4-row strips for downloads and for check and build show only when the user typed a bird word (a synonym, CLI R-SY); a plain command, and the `roc` proxy, show the 1-row flying-bird line. The fallbacks (width, locale, setting) still give the 1-row line. |
| D9 | At the end of the install, when the bin dir is not on the `PATH` of the shell that ran it, print how to use `tln` now: open a new terminal, or a command to run. |

Open, for talon-ac to raise with the user (TW17), when the scope reaches it: whether the remaining download prompts of D10 stay.

| # | Remaining question | Plan |
|---|---|---|
| D10 | R-NI5 (a required compiler download that the command does not name, default No), R-NI8, R-NI17, the proxy download (R-DL8, default Yes) | Not changed by this plan. List them in the slice with a recommendation; the user decides. |

## Work items

Suggested split into slices (TW19, about 400 lines each). Order: W1 and W2 first (small, fix the worst text), then W3 (prompts), then W4 and W5 (progress).

### W1. Install end hint and spec text (D9)

- `tln setup` (CLI 6.7, `SetupText.report`): when the bin dir is not a part of the `PATH` that `tln setup` sees (it inherits the `PATH` of the user's shell through `install.sh`), print a last block on stderr:

  ```
  To use tln in this terminal, run:
    export PATH="$HOME/.local/bin:$PATH"
  or open a new terminal. Then:
    tln init my-app
  ```

  fish: `fish_add_path ~/.local/bin`. PowerShell: `$env:Path = "$HOME\.local\bin;$env:Path"` (or "open a new terminal"). When the bin dir is already on `PATH`, print only the `Then:` part, or nothing (proposal).
- Remove `(DESIGN-CLI.md 6.7)` from `install.sh:123` and `install.ps1:85-88`. With D3 the banner can shrink to one line (proposal).
- Optional, same slice: show `note: attestation not checked (needs gh, logged in)` only with `--verbose`.
- Tests: L2 cases for the setup text with the bin dir on and off `PATH`, per shell. The smoke test `tests/smoke/release.sh` checks the hint text.

### W2. Share question wording (D7)

Change R-NI16 and the text in `cli/lib/FirstRun.roc:96-120`. Proposal (R-OUT2, the user accepts at review):

```
Help other Roc users pick versions that work?
When tln tests a public package with a Roc compiler, it can send the result
(works or fails) to roc-talon.org. It sends the package, the compiler version,
the target (like x86_64-linux), the tln version and the result. Nothing else:
no code, no file names, no system details.
Change it later with: tln share on | tln share off
Share test results? [y/N]
```

R-NI16 today also requires the prompt to name the random machine id and the 12-month keep rule (Registry R-CT6, R-CT15), and that reads do not need it. Move those facts to `tln share` output and `tln help share`, and let the prompt say "Details: tln help share". This is a rule change: record it with D7.

### W3. Prompts: one install prompt, no redundant downloads (D1 to D6)

- `install.sh` and `install.ps1`: remove `Proceed?` (R-NI15, R-IS4). `--yes`, `-Yes` and `TALON_YES=1` keep working and are forwarded to setup.
- `tln setup`: one prompt (merge R-NI13 and R-NI14). It lists every change and asks once:

  ```
  tln setup will:
    - add ~/.local/bin to PATH in ~/.profile, ~/.bashrc
    - move ~/.local/bin/roc (not from Talon) to ~/.local/bin/roc.old
  Go ahead? [Y/n]
  ```

  Default Yes, kind Default. `--no-modify-path` and `--replace-roc` keep their meaning, and a declined item prints the manual line (R-ST4, `SetupText.declined_text`). When the list is empty, no prompt.
- `tln setup` asks the share question (D6) after that prompt, with a terminal only. Change R-SH11 (drop the `setup` row of its table) and R-IS6.
- `tln init`, `tln roc install/use/default/update`, and the Zig install: no download prompt (D5). Change R-DL3, R-NI6 and R-NI12. The answer line of R-NM6 is not needed for these, because the progress line (W4) names the download.
- Tests: change the L2 cases of these prompts (the human review of TW7 applies; the test agent writes them). The smoke test counts the prompts: exactly 2 on a fresh install with a terminal, 0 in `tln init`.

### W4. Progress engine (D8, R-DA6)

- Build R-DA6: the poll loop (`cli/RealJobs.roc`, 20 ms) reads the size of each download temp file. The total comes from the release list or the registry artifact record.
- `Fx` needs: a frame write on stderr (cursor up `\x1b[NA`, rewrite rows, `\x1b[K`), and the terminal width. Width: `COLUMNS`, else one `stty size </dev/tty` in the same `sh` call as the TTY test (R-HF1), else 80. This is a new Fx entry, so record it in Design 6.2.
- When to draw:
  - stderr is a TTY (R-NM3)
  - no `--quiet` (R-FL4)
  - no `--json` (stderr stays human text, R-J2, but no animation)
  - `TERM` is not `dumb`
  - a UTF-8 locale; else the ASCII fallback of the 1-row line
  - East Asian (CJK) locale: the 1-row line only, or nothing (ambiguous-width characters)
- `NO_COLOR` drops the colour, not the animation.
- Pure part: the frame state, `step` and `scene` are pure functions with `roc test` cases (frame widths are exact at widths 40 to 200; the finish line; the non-TTY line). The real draw is in the Fx.
- When the wait ends, the strip collapses to one final line, for example `✓ roc 0.1.0  95.0 MB  6.2 s`. Without a TTY, only that line is printed (also in CI logs).
- The `roc` proxy (`Proxy.roc:73-75`) may show the progress on stderr too. Change the proxy output rule (slice 023 D10) to allow it.
- `install.sh`: drop `-s` from the curl of the `tln` binary when stderr is a TTY (`curl -#`).

### W5. Animations (D8)

The prototype is `research/wait-anim/`: `anim.py` (sprites, `compose`, `step` and `scene`, the player), `frames/` (dumped frames), `preview.html` (`xdg-open research/wait-anim/preview.html`), and `README.md` (the frame format, the compose rules, timing, the risks). Port that shape to Roc. Keep each sprite row as a list of single characters (Roc strings are UTF-8 bytes).

| Animation | Used for | Look (the user's brief) |
|---|---|---|
| Download strip, 4 rows | compiler, Zig and package downloads | The camera is cropped low on the ground. Bird feet walk from left to right; their position is the progress. In the middle they snatch a ball or box shaped object and carry it on. While it is carried, the box (with the feet that hold it) bobs over 3 rows: an inverted cycloid (sharp cusps at the top, smooth arcs at the bottom). The box stays in view: from resting on the ground up to the top row of the strip. The bob depends on time, not on progress. When the carry starts, the bird takes off: the ground moves down and leaves the view (by time), and the box then bobs in the air. Feet in side view: a short digit points back and a long one forward. A lifted foot's digits sag; a planted foot's digits spread. The text row shows the name, bytes done / total, the percent and the rate. When the total is not known, the feet loop. |
| Compile strip, 4 rows | the check and build of a probe or ladder (`checking main.roc on roc 0.1.0`) | The camera follows the bird, so the ground scrolls under it. The feet walk or hop at intervals. A beak pecks the ground in bursts. Each peck is a quick dip (about 0.2 s). Between the pecks of a burst, the beak is out of view for a random 0.5 to 1.5 s: a seeded generator in the state keeps `step` pure. The text row shows the label and the elapsed time. |
| 1-row line | the fallback: width under 40, a non-UTF-8 or CJK locale, or a user setting | The flapping check-mark bird is the progress head: it flies to the right, and the trail behind it is the filled part. The bytes and percent are on the right. When the total is not known, the bird flies across and wraps. |

- **Approved by the user (2026-12-04):** the animations as they are in `research/wait-anim/` now are the reference look.
- **Visual reference, kept up to date:**
  - `preview.html` is the visual reference of the wait animations. It plays every animation from dumped frame data in a browser (`xdg-open`).
  - Document it in the design text that specifies the animations (CLI, the progress section next to R-DA6), and in `TESTING.md` as the way to review animation changes.
  - When the Roc port exists, the frames come from the Roc code: a small dump tool or test writes the frame JSON that `preview.html` reads, so the preview always shows what `tln` draws. Any slice that changes an animation regenerates it in the same commit.
  - Move the page out of `research/` (for example to `docs/wait-anim/preview.html`) at that point.
- A setting picks the style: `ui.progress = strip | line | off` in `config.toml` (proposal; record the key in CLI 6.1).
- About 10 fps. Colour: Talon purple `#7c38f5` (256-colour 99).
- Several downloads at once (R-DA5): one strip for the total, with the current item name in the text row.

## Rules to change (from the survey)

| Rule | Change |
|---|---|
| R-NI15, R-IS4 | Remove the `Proceed?` prompt (D3) |
| R-NI13, R-NI14, R-ST2, R-ST4 | One setup prompt with a list (D4) |
| R-SH11, R-IS6 | `tln setup` asks the share question with a terminal (D6) |
| R-NI16 | New text and a shorter required content (D7, W2) |
| R-NI6, R-NI12, R-DL3 | No prompt for a download that the command names (D5) |
| R-DA6, R-NM3, R-FL4, Design 6.2 (Fx) | Progress drawing and terminal width (W4) |
| CLI 6.7 (`SetupText`) | The end hint (D9) |
| Slice 023 D10 (proxy output) | Allow progress on stderr |
