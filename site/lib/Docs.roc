import records.About
import records.ModuleDocs

## The module doc links that the site derives from the GitHub homepage of a repository (slice 322, Design Q730 (1), docs/slices/322-example-and-module-docs.md, rule S-87). Pure.
## The cron (`site/Registry.roc`) does only the requests: it sends the HEAD requests of `Docs.Probe` in order, stops after the first `Yes`, and gives the verdicts to `Docs.after`.
## The tests are `site/tests/unit/DocsTest.roc`.
##
## | Rule | Text |
## | --- | --- |
## | S-87 | `probes(homepage, of)`: one probe for each template of `ModuleDocs.derived(homepage)` (layout A, then layout B): `page` is the link of the module, `control` the link of the module `control_name`. A template that gives no link (M5) has no probe. `verdict(page, control)`: `Yes` when the page is 200 and the control is 404 or 410; `Retry` when one of them failed (no answer, 429 or 5xx); else `No` (a redirect is `No`: the cron does not follow it). `after(previous, homepage, checked, now)`: the template of the first `Yes` (`Found` at `now`); else, when a verdict is `Retry`, `previous` when it is `Found` (the old link stays until a check gives `Yes` or `No`, Q-322-4) and `Unchecked` otherwise; else `Absent` at `now` (a `Found` link goes away). `due(derived, homepage, now)`: `Unchecked`; `Found` or `Absent` of another homepage; `Found` that is `recheck_found_ms` (7 days) old or older; `Absent` that is `retry_after_ms` (24 h) old or older. `template_of(file, derived)`: the `module_docs` of the file when `ModuleDocs.check` takes it (the key wins), else the template of `Found`, else none. |
Docs :: [].{

	## The answer of one HEAD request: the status, or `Failed` (no answer: a time-out, a network fault).
	Status : [Code(U16), Failed]

	## The two requests of one derived template.
	Probe : { template : Str, page : Str, control : Str }

	Verdict : [Yes, No, Retry]

	## The result of the checks for one hash, kept in its facts (S-88).
	## `Unchecked`: never checked, or the last check had a `Retry`. `Found`: the checked template, the homepage that gave it, and the time `at` (ms) of the check that gave `Yes`. `Absent`: no template passed, at the time `at` (ms).
	Derived : [Unchecked, Found({ homepage : Str, template : Str, at : U64 }), Absent({ homepage : Str, at : U64 })]

	## The module name of the control page. A Roc module cannot have this name in a real package by chance.
	control_name : Str
	control_name = "TalonNoSuchModule0"

	## A negative result is checked again after 24 h.
	retry_after_ms : U64
	retry_after_ms = 86_400_000

	## A found link is checked again after 7 days (Q-322-4, decided by the user 2026-12-21).
	recheck_found_ms : U64
	recheck_found_ms = 604_800_000

	## At most this many hashes are checked in one cron run (at most 4 HEAD requests each).
	run_limit : U64
	run_limit = 10

	## S-87.
	probes : Str, { version : Str, name : Str } -> List(Docs.Probe)
	probes = |homepage, of| ModuleDocs.derived(homepage).keep_oks(
		|template| {
			page = ModuleDocs.link(template, of)?
			control = ModuleDocs.link(template, { version: of.version, name: Docs.control_name })?
			Ok({ template, page, control })
		},
	)

	## A status that says nothing about the page: no answer, 429 or 5xx.
	is_retry : Docs.Status -> Bool
	is_retry = |s| match s {
		Failed => Bool.True
		Code(c) => c == 429 or c >= 500
	}

	## S-87.
	verdict : Docs.Status, Docs.Status -> Docs.Verdict
	verdict = |page, control| if (Docs.is_retry(page) or Docs.is_retry(control)) Retry else if (page == Code(200) and (control == Code(404) or control == Code(410))) Yes else No

	## S-87: `previous` is the result before this check. `checked` are the probes that the cron sent, in order, with their verdicts (it stops after the first `Yes`). `homepage` is the homepage that gave the probes.
	after : Docs.Derived, Str, List((Docs.Probe, Docs.Verdict)), U64 -> Docs.Derived
	after = |previous, homepage, checked, now| match checked.find_first(|c| c.1 == Yes) {
		Ok((probe, _)) => Found({ homepage, template: probe.template, at: now })
		Err(_) =>
			if checked.any(|c| c.1 == Retry) {
				match previous {
					Found(_) => previous
					_ => Unchecked
				}
			} else {
				Absent({ homepage, at: now })
			}
	}

	## S-87: the hash needs a check in this run. `homepage` is the current homepage of the repository (H1).
	due : Docs.Derived, Str, U64 -> Bool
	due = |derived, homepage, now| match derived {
		Unchecked => Bool.True
		Found(f) => f.homepage != homepage or now >= f.at + Docs.recheck_found_ms
		Absent(a) => a.homepage != homepage or now >= a.at + Docs.retry_after_ms
	}

	## S-87, S-89: the template of the module links of the page.
	template_of : About.File, Docs.Derived -> Try(Str, [None])
	template_of = |file, derived| match ModuleDocs.check(file.module_docs ?? "") {
		Ok(t) => Ok(t)
		Err(_) => match derived {
			Found(f) => Ok(f.template)
			_ => Err(None)
		}
	}
}
