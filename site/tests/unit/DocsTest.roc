import records.About
import lib.Docs

DocsTest :: [].{}

# Site tests of slice 322b (docs/slices/322-example-and-module-docs.md, rule S-87; Design Q730 (1)): the module doc links derived from the GitHub homepage. Pure decisions only.
# Red now: the functions of `Docs` are `crash "todo"`.

home = "https://roc-lang.github.io/basic-cli/"

a = { template: "https://roc-lang.github.io/basic-cli/{version}/{module}/", page: "https://roc-lang.github.io/basic-cli/0.29.0/Random/", control: "https://roc-lang.github.io/basic-cli/0.29.0/TalonNoSuchModule0/" }

b = { template: "https://roc-lang.github.io/basic-cli/{module}/", page: "https://roc-lang.github.io/basic-cli/Random/", control: "https://roc-lang.github.io/basic-cli/TalonNoSuchModule0/" }

# ---- probes ----

# S-87: layout A first, then layout B. The control is the same link with the module `control_name`.
expect Docs.probes(home, { version: "0.29.0", name: "Random" }) == [a, b]

# S-87: a homepage that H1 refuses: no probe.
expect Docs.probes("http://roc-lang.github.io/basic-cli/", { version: "0.29.0", name: "Random" }) == []

# S-87, M5: a version that M5 refuses: only layout B (it has no `{version}`). A module name that M5 refuses: no probe.
expect Docs.probes(home, { version: "1.0/../x", name: "Random" }) == [b]
expect Docs.probes(home, { version: "0.29.0", name: "../x" }) == []

# ---- verdict ----

# S-87: the page is 200 and the control is 404 or 410: yes.
expect Docs.verdict(Code(200), Code(404)) == Yes
expect Docs.verdict(Code(200), Code(410)) == Yes

# S-87: a host that answers 200 for any page (the control is 200): no. A page that is not 200 (404, a redirect): no.
expect Docs.verdict(Code(200), Code(200)) == No
expect Docs.verdict(Code(404), Code(404)) == No
expect Docs.verdict(Code(301), Code(404)) == No
expect Docs.verdict(Code(200), Code(301)) == No

# S-87: no answer, 429 or 5xx in one of them: retry.
expect Docs.verdict(Failed, Code(404)) == Retry
expect Docs.verdict(Code(200), Failed) == Retry
expect Docs.verdict(Code(503), Code(404)) == Retry
expect Docs.verdict(Code(200), Code(429)) == Retry
expect Docs.verdict(Code(429), Code(404)) == Retry

# ---- after ----

# S-87: the first yes gives its template (basic-cli: layout A), found at the time of the run.
expect Docs.after(Unchecked, home, [(a, Yes)], 5) == Found({ homepage: home, template: a.template, at: 5 })

# S-87: layout A is no, layout B is yes (roc-isodate).
expect Docs.after(Unchecked, home, [(a, No), (b, Yes)], 5) == Found({ homepage: home, template: b.template, at: 5 })

# S-87: all no: absent at the time of the run.
expect Docs.after(Unchecked, home, [(a, No), (b, No)], 5) == Absent({ homepage: home, at: 5 })

# S-87: no yes and a retry: unchecked (the next run checks again). A yes after a retry still counts.
expect Docs.after(Unchecked, home, [(a, Retry), (b, No)], 5) == Unchecked
expect Docs.after(Unchecked, home, [(a, Retry), (b, Yes)], 5) == Found({ homepage: home, template: b.template, at: 5 })

# S-87: no probe: absent.
expect Docs.after(Unchecked, home, [], 5) == Absent({ homepage: home, at: 5 })

# ---- after, the weekly check of a found link (Q-322-4) ----

old_found = Found({ homepage: home, template: a.template, at: 1000 })

# Q-322-4: the check gives yes again: found, with the time of this check.
expect Docs.after(old_found, home, [(a, Yes)], 9000) == Found({ homepage: home, template: a.template, at: 9000 })

# Q-322-4: the check gives no: the link goes away.
expect Docs.after(old_found, home, [(a, No), (b, No)], 9000) == Absent({ homepage: home, at: 9000 })

# Q-322-4: the check gives retry (the docs host does not answer): the old link stays as it is, until a check gives yes or no.
expect Docs.after(old_found, home, [(a, Retry), (b, No)], 9000) == old_found
expect Docs.after(old_found, home, [(a, Retry), (b, Retry)], 9000) == old_found

# Q-322-4: a retry after an absent result: unchecked, as for a first check.
expect Docs.after(Absent({ homepage: home, at: 1000 }), home, [(a, Retry)], 9000) == Unchecked

# ---- due ----

day = Docs.retry_after_ms

week = Docs.recheck_found_ms

expect week == 7 * day

expect Docs.due(Unchecked, home, 0)

# Q-322-4: a found template is checked again after 7 days, or at once when the homepage changed.
expect !Docs.due(Found({ homepage: home, template: a.template, at: 1000 }), home, 1000 + week - 1)
expect Docs.due(Found({ homepage: home, template: a.template, at: 1000 }), home, 1000 + week)
expect Docs.due(Found({ homepage: home, template: a.template, at: 1000 }), "https://a.org/", 1001)

# Q-322-4: a found link that the last check left as it is (retry) is due again in the next run.
expect Docs.due(Docs.after(old_found, home, [(a, Retry)], 1000 + week), home, 1000 + week + 300_000)

# S-87: an absent result is checked again after 24 h, or at once when the homepage changed.
expect !Docs.due(Absent({ homepage: home, at: 1000 }), home, 1000 + day - 1)
expect Docs.due(Absent({ homepage: home, at: 1000 }), home, 1000 + day)
expect Docs.due(Absent({ homepage: home, at: 1000 }), "https://a.org/", 1001)

# ---- template_of ----

none : About.File
none = { description: Err(None), tags: [], license: Err(None), docs: Err(None), example: Err(None), module_docs: Err(None) }

found = Found({ homepage: home, template: a.template, at: 1 })

# S-87, Design Q730 (1): the key `module_docs` wins over a derived template.
expect Docs.template_of({ ..none, module_docs: Ok("https://a.org/{module}/") }, found) == Ok("https://a.org/{module}/")

# S-87: no key: the derived template.
expect Docs.template_of(none, found) == Ok(a.template)

# S-87: a stored key that `ModuleDocs.check` refuses does not win.
expect Docs.template_of({ ..none, module_docs: Ok("http://a.org/{module}/") }, found) == Ok(a.template)

# S-87: no key and no found template: none.
expect Docs.template_of(none, Unchecked) == Err(None)
expect Docs.template_of(none, Absent({ homepage: home, at: 1 })) == Err(None)
