#!/usr/bin/env python3
"""Slice 279b, round 2 (test agent): the given and fx files of the registry-mode and audit cases of prefixed names, and the publish case of Q279-8.
Run from the repo root: python3 -I research/slice-279b/mk_cases_b.py [bare]. With `bare`, each case runs the bare form of its command (the step that makes the base of the
expected files with UPDATE=1 on the code of today); with no word, the real commands. The expect files are then written by hand (slice file, section 9e)."""
import json
import os
import shutil
import sys

ROOT = os.getcwd()
CASES = os.path.join(ROOT, "tests/commands/cases")
BARE_RUN = len(sys.argv) > 1 and sys.argv[1] == "bare"

PFX = "6ELEWECd4np7xs4pF1M2Acyy9ZXcKsJN36LKrNFDuoBL"
B10, B11 = "5UVYbRk4zTJP7MLG5AAaTwK2TmX3U1bdndvNzddMyTaV", "24rkETgKNBjGJpcTGb8WEQVf7ULptHeJM7c85KqCdLxL"
E10, E11 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA", "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"
PATH_ROC = "# slice 022b: a tln of 5000 bytes and a roc of 1000 bytes. The sizes differ, so no file is hashed.\nexe /fake/bin/tln 5000 1700000000\nfile /fake/bin/roc 1000 1700000000\n"
GH = "https://github.com/acme/known/releases/download"
FORM = "github.com/acme/known/releases/download/{v}/"


def put(case, rel, text):
    path = os.path.join(CASES, case, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def row(i, h, version, prefix):
    return {"log_index": i, "hash": h, "group": FORM + prefix, "series": "1", "version": version, "url": f"{GH}/{version}/{prefix}{h}.tar.zst", "tag": version, "roc_version": None, "repo": "acme/known", "published_at": 1790848800000, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["ingest"]}


ROWS = [row(1, B10, "1.0.0", ""), row(2, E10, "1.0.0", "engine-"), row(3, B11, "1.1.0", ""), row(4, E11, "1.1.0", "engine-")]


def art(h, kind):
    return {"hash": h, "kind": kind, "exposed": [], "platform_hash": None, "roc_pin": None, "size": 1000, "deps": [], "target_names": ["x64musl"] if kind == "platform" else []}


def dump(x):
    return json.dumps(x, separators=(",", ":"))


# ---- registry/pf7-add-prefixed: `tln add acme/known/engine@^1` with a registry (FullName.read_real!, R-AD35) ----
C = "registry/pf7-add-prefixed"
put(C, "entry", "commands\n")
put(C, "rules",
    "Slice 279b (round 2, L2-B5 for `add`). R-AD35 R-AD2 R-SC7 R-SC8 R-ID2 R-ID3 R-AP15 R-AP16 R-AP17 Q658 part 2 Q664 (4) Q279-5: `tln add acme/known/engine@^1 --no-check --dry-run` with a registry.\n"
    "The template is registry/ad35-add-closure. R-AP1 of the REPO (`/v1/packages/acme/known/releases`: owner and repo only, never `known/engine`) answers 4 rows: the bare group and the `engine-` group\n"
    "(`group` ends with `engine-`, R-AP15), 1.0.0 and 1.1.0 each. The privacy guard reads `acme/known`. ONE closure query whose `groups` item is the `engine-` form with the range `^1`. The candidates of\n"
    "the name are the rows of its own group (the code of PickIndex for direct mode, Q279-5). Output: `+ engine: acme/known/engine 1.1.0` (name P5, alias Q279-7), `talon.toml: engine = \"^1\"`.\n"
    "Red before round 2: `FullName.read_real!` (FullName.roc:231) refuses a 3-part name (`is not a full name owner/repo`).\n")
put(C, "fx/commands", ("add acme/known@^1" if BARE_RUN else "add acme/known/engine@^1") + " --no-check --dry-run --file p1/main.roc\n")
put(C, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nGITHUB_TOKEN=tok1\n")
put(C, "fx/gitdirs", ".\n")
put(C, "fx/programs", "roc\ncurl\n")
put(C, "fx/path-roc", PATH_ROC)
put(C, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-\n")
put(C, "given/home/.config/talon/config.toml", 'registry = "http://127.0.0.1:9"\n')
put(C, "given/home/.cache/roc/talon/index/github/acme/pfx/repo.json", '{"id":3,"full_name":"acme/pfx","private":false,"fork":false}')
put(C, "given/project/p1/main.roc", f'app [main!] {{\n\tpf: platform "https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst",\n\troc: "nightly-2026-10-14-38a3029",\n}}\n\nmain! = |_args| Ok({{}})\n')
put(C, "fx/http/api.github.com/repos/acme/known", '{"id":1,"full_name":"acme/known","private":false,"fork":false}')
put(C, "fx/http/api.github.com/repos/acme/known.meta", "status 200\nheader Content-Type: application/json\n")
put(C, "fx/http/127.0.0.1%3A9/v1/packages/acme/known/releases", dump({"releases": ROWS, "checked": None, "repos": []}))
put(C, "fx/http/127.0.0.1%3A9/v1/packages/acme/known/releases.meta", 'status 200\nheader Content-Type: application/json\nheader ETag: "r1"\nheader Cache-Control: max-age=60\nrequire-none authorization\nrequire-none cache-control\n')
closure = {"artifacts": [art(PFX, "platform")] + [art(h, "package") for h in (B10, E10, B11, E11)], "releases": ROWS, "epochs": [], "runs": [], "nearest": [], "hints": [], "log_size": 50, "unknown": [],
           "checked": [{"name": "acme/known", "checked_at": 1792065600000, "stale": False}, {"name": "acme/pfx", "checked_at": 1792065600000, "stale": False}],
           "repos": [{"name": "acme/known", "state": "active", "successor": None, "state_at": 1700000000000}, {"name": "acme/pfx", "state": "active", "successor": None, "state_at": 1700000000000}]}
put(C, "fx/http/127.0.0.1%3A9/v1/closure.POST", dump(closure))
put(C, "fx/http/127.0.0.1%3A9/v1/closure.POST.meta", "status 200\nheader Content-Type: application/json\nheader Cache-Control: no-store\nrequire content-type: application/json\nrequire-none authorization\n")

# ---- registry/pf8-offline-prefixed: the offline copy of the repository (ClosureIndex.offline!, ClosureIndex.roc:277) ----
C = "registry/pf8-offline-prefixed"
put(C, "entry", "registry\n")
put(C, "rules",
    "Slice 279b (round 2). R-IX6 R-AD37 R-DI12 R-SC7 R-ID3 Q658 part 2 Q664 (4) Q279-5 (template registry/ix6-offline-registry, entry `registry`): run 1 keeps the copy of\n"
    "`GET /v1/packages/acme/known/releases` (4 rows: bare and `engine-` groups, 1.0.0 and 1.1.0). Run 2: `PickIndex.index!` with `--offline` for the names `acme/known/engine` (a new name, no\n"
    "known URL) and `acme/known` (no known URL). The repository copy of a prefixed name is the copy of `owner/repo` (never `/v1/packages/acme/known/engine/releases`), and a prefixed name\n"
    "keeps only the rows of its own group (as in direct mode). The bare name keeps the rows of the repository as before (all forms; `add` takes the bare form, Q279-4).\n"
    "Red before round 2: ClosureIndex.offline! splits `acme/known/engine` at the first `/` (repo `known/engine`): no copy, `missing acme/known/engine`.\n")
put(C, "fx/mtimes", "ae7fcf36e6e344437c63dea9b236a7cd.meta 1791990000\n")
put(C, "fx/runs", "get /v1/packages/acme/known/releases\n" + ("offline name=acme/known\n" if BARE_RUN else "offline name=acme/known/engine name=acme/known\n"))
put(C, "fx/http/127.0.0.1%3A9/v1/packages/acme/known/releases", dump({"releases": ROWS, "checked": None, "repos": []}))
put(C, "fx/http/127.0.0.1%3A9/v1/packages/acme/known/releases.meta", 'status 200\nheader Content-Type: application/json\nheader Cache-Control: max-age=60\nheader ETag: "e1"\n')

# ---- publish/pf6-multi-package: one release with 2 packages (Q279-8 (A)) ----
C = "publish/pf6-multi-package"
src = os.path.join(CASES, "publish/pu1-publish-ok")
for rel in ("entry", "fx/env", "fx/http/127.0.0.1%3A8/token", "fx/http/127.0.0.1%3A8/token.meta", "fx/http/api.github.com/repos/acme/json/releases/tags/2.1.0.meta",
            "fx/http/127.0.0.1%3A9/v1/releases.POST.meta", "fx/http/127.0.0.1%3A9/v1/releases%3Fgroup=github.com%252Facme%252Fjson%252Freleases%252Fdownload%252F%257Bv%257D%252F",
            "fx/http/127.0.0.1%3A9/v1/releases%3Fgroup=github.com%252Facme%252Fjson%252Freleases%252Fdownload%252F%257Bv%257D%252F.meta"):
    os.makedirs(os.path.dirname(os.path.join(CASES, C, rel)), exist_ok=True)
    shutil.copyfile(os.path.join(src, rel), os.path.join(CASES, C, rel))
H = "4gAvkRHDdEndqaanHcjMKebZJxta5pqHAohzhnFJiNUq"
EH = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
JS = "https://github.com/acme/json/releases/download/2.1.0"
put(C, "rules",
    "Slice 279b (round 2, L2-B10). R-PUB2 R-DI4 R-AP75 R-TP2 R-OUT2 Q658 part 2 Q664 (6) Q279-8 (A): `tln publish` of the tag 2.1.0 of acme/json, whose release has 2 packages in this asset order:\n"
    "`engine-<E>` and the bare `<H>` (and `runtime.mjs`, not a package). Each package is published in asset order, with ONE OIDC token (the token route answers once: `token.2` is a 500, so a second\n"
    "token request fails the case), one POST for each package and one result line for each. Per package, the calls of pu1-publish-ok in their order (the facts, the `roc bump` group query of its own\n"
    "group); the token is read before the first POST only. The engine line names the package `acme/json/engine` (P5). The order of the calls of the second package is the reading of the test agent\n"
    "(R-PUB2 gives no order): the code agent disputes a different order.\n"
    "Red before round 2: `Publish.asset` stops with `has 2 package assets (...). A release has one.` (exit 2).\n")
put(C, "fx/commands", "publish\n")
assets = ([] if BARE_RUN else [{"name": f"engine-{EH}.tar.zst", "size": 1234, "browser_download_url": f"{JS}/engine-{EH}.tar.zst"}]) + [
    {"name": "runtime.mjs", "size": 5, "browser_download_url": f"{JS}/runtime.mjs"},
    {"name": f"{H}.tar.zst", "size": 1234, "browser_download_url": f"{JS}/{H}.tar.zst"}]
put(C, "fx/http/api.github.com/repos/acme/json/releases/tags/2.1.0", dump({"tag_name": "2.1.0", "draft": False, "prerelease": False, "published_at": "2026-10-14T10:00:00Z", "assets": assets}))
put(C, "fx/http/127.0.0.1%3A8/token.2", '{"message":"one token only"}')
put(C, "fx/http/127.0.0.1%3A8/token.2.meta", "status 500\nheader Content-Type: application/json\n")


def answer(h, prefix):
    return dump({"log_index": 41, "hash": h, "group": "github.com/acme/json/releases/download/{v}/" + prefix, "series": "2", "version": "2.1.0", "url": f"{JS}/{prefix}{h}.tar.zst", "tag": "2.1.0", "roc_version": None, "repo": "acme/json", "published_at": 1792065600000, "yanked": False, "yank_reason": None, "withdrawn": None, "provenance": ["oidc"]})


post_meta = open(os.path.join(src, "fx/http/127.0.0.1%3A9/v1/releases.POST.meta")).read()
if BARE_RUN:
    put(C, "fx/http/127.0.0.1%3A9/v1/releases.POST", answer(H, ""))
    for x in ("fx/http/127.0.0.1%3A9/v1/releases.POST.2", "fx/http/127.0.0.1%3A9/v1/releases.POST.2.meta"):
        p = os.path.join(CASES, C, x)
        if os.path.exists(p):
            os.remove(p)
else:
    put(C, "fx/http/127.0.0.1%3A9/v1/releases.POST", answer(EH, "engine-"))
    put(C, "fx/http/127.0.0.1%3A9/v1/releases.POST.meta", post_meta.replace(H, EH))
    put(C, "fx/http/127.0.0.1%3A9/v1/releases.POST.2", answer(H, ""))
    put(C, "fx/http/127.0.0.1%3A9/v1/releases.POST.2.meta", post_meta)
eg = "fx/http/127.0.0.1%3A9/v1/releases%3Fgroup=github.com%252Facme%252Fjson%252Freleases%252Fdownload%252F%257Bv%257D%252Fengine-"
put(C, eg, '{"releases":[],"checked":null,"repos":[]}')
shutil.copyfile(os.path.join(src, "fx/http/127.0.0.1%3A9/v1/releases%3Fgroup=github.com%252Facme%252Fjson%252Freleases%252Fdownload%252F%257Bv%257D%252F.meta"), os.path.join(CASES, C, eg + ".meta"))
facts = open(os.path.join(src, "given/home/.cache/roc/talon/compat.tsv")).read()
extra = "".join(l.replace(H, EH) + "\n" for l in facts.splitlines() if l.startswith("fact\t" + H))
put(C, "given/home/.cache/roc/talon/compat.tsv", facts + ("" if facts.endswith("\n") else "\n") + extra)

# ---- update/pf9-audit-prefixed: the R-AU7 line of a prefixed entry in direct mode (AuditResolve.roc:52) ----
C = "update/pf9-audit-prefixed"
REL = "https://github.com/lukewilliamboswell/roc-signals/releases/download"
BARE, ENGINE = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"
B7, E7, O6 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17", "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr", "HDQnwrX2Bcm8Jsf8RMC9ZdbVGwPiqD2nCLP7Zf1osfgU"
put(C, "entry", "commands\n")
put(C, "rules",
    "Slice 279b (round 2). R-AU7 R-SP16 R-DI2 R-ID3 R-AD28 Q658 part 2 Q664 (4): direct, `tln update --no-check --dry-run`. The header holds only the prefixed `engine` (`engine-<e7>` of\n"
    "roc-signals 0.7.0), pinned by `talon.toml` to `=0.7.0`. The release list has only 0.7.1: the tag 0.7.0 is deleted. The entry stays (the pin), and the R-AU7 line names its deleted release,\n"
    "from the list that the pick read for the name `lukewilliamboswell/roc-signals/engine` (the list of the repo `lukewilliamboswell/roc-signals`). The bare form of this case (`base`, made with\n"
    "`mk_cases_b.py bare`) gives the line `base: ... has a deleted release` on the code of 279b.\n"
    "Red before round 2: AuditResolve.warn (AuditResolve.roc:52) keeps the pages only of a name `owner/repo`, so the prefixed entry gets no line.\n")
put(C, "fx/commands", "update --no-check --dry-run --file u1/main.roc\n")
put(C, "fx/env", "HOME={w}/home\nTALON_NOW=2026-10-15T12:00:00Z\nTALON_REGISTRY=direct\n")
put(C, "fx/gitdirs", ".\n")
put(C, "fx/programs", "roc\n")
put(C, "fx/path-roc", PATH_ROC)
put(C, "fx/jobs", "version\t0\tRoc compiler version nightly-2026-10-14-38a3029\t-\t-\n")


def ghrel(tag, files, published):
    return {"tag_name": tag, "draft": False, "prerelease": False, "published_at": published, "html_url": f"https://github.com/lukewilliamboswell/roc-signals/releases/tag/{tag}", "assets": [{"name": n, "size": 1000, "browser_download_url": f"{REL}/{tag}/{n}"} for n in files]}


put(C, "fx/http/api.github.com/repos/lukewilliamboswell/roc-signals/releases%3Fper_page=100", dump([ghrel("0.7.1", [f"engine-{ENGINE}.tar.zst", f"{BARE}.tar.zst"], "2026-10-01T22:32:16Z")]))
put(C, "fx/http/api.github.com/repos/acme/pfx/releases%3Fper_page=100", dump([{"tag_name": "0.1.0", "draft": False, "prerelease": False, "published_at": "2026-07-01T12:00:00Z", "assets": [{"name": f"{PFX}.tar.zst", "size": 1000, "browser_download_url": f"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst"}]}]))
put(C, "given/project/u1/main.roc", "app [main!] {\n"
    f"\tpf: platform \"https://github.com/acme/pfx/releases/download/0.1.0/{PFX}.tar.zst\",\n"
    + (f"\tbase: \"{REL}/0.7.0/{B7}.tar.zst\",\n" if BARE_RUN else f"\tengine: \"{REL}/0.7.0/engine-{E7}.tar.zst\",\n")
    + "\troc: \"nightly-2026-10-14-38a3029\",\n}\n\nmain! = |_args| Ok({})\n")
put(C, "given/project/u1/talon.toml", "[dependencies]\n" + ('base = "=0.7.0"\n' if BARE_RUN else 'engine = "=0.7.0"\n'))
put(C, f"given/home/.cache/roc/packages/{PFX}/main.roc", 'platform "acme"\n\trequires {} { main! : () => {} }\n\texposes [Std]\n\tpackages {}\n\tprovides [main_for_host!]\n')
for h in (BARE, ENGINE, B7, E7, O6):
    put(C, f"given/home/.cache/roc/packages/{h}/main.roc", "package [Lib] {}\n")
print("ok", "bare" if BARE_RUN else "real")
