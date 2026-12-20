import Artifact
import Closure
import Nullable
import Release

## The answers of the release reads (Registry R-AP1, R-AP2, R-AP13, R-AP14, R-AP53, R-AP73; slice 104e). Pure.
## The encoders write the bytes of `worker/lib/Reads.roc` (`releases_body`, `page_body`, `artifact_body`): no white space, the members in the order below, the lists in the order given (the caller sorts, R-AP53), a release by `Release.encode`, a `repos` item by `Closure.encode_repo`, a `checked` item by `Closure.encode_checked`.
## The decoders follow R-AP51: a required member that is missing or `null` is `BadJson`, an unknown member is ignored. `checked` is required and may be `null`.
Index :: [].{

	## R-AP1, R-AP13, R-AP14 with `group`. Members in this order: `releases`, `checked` (one item or `null`), `repos`.
	## Slice 314c1 (N9, Design Q724): `apps` has the releases with a derived label (a bare app). No item of `apps` is in `releases`. The encoder writes the member after `releases`, and leaves it out when the list is empty (proposal P1).
	## The decoder reads a missing member as the empty list (an answer of an older Worker, R-AP44). The same for `Page` and `Detail`.
	Releases : { releases : List(Release.Row), apps : List(Release.Row), checked : Try(Closure.Checked, [None]), repos : List(Closure.Repo) }

	## R-AP14 with no `group`. Members: `releases`, `repos`.
	Page : { releases : List(Release.Row), apps : List(Release.Row), repos : List(Closure.Repo) }

	## R-AP2. Members: `artifact`, `releases`, `repos`.
	Detail : { artifact : Artifact.Row, releases : List(Release.Row), apps : List(Release.Row), repos : List(Closure.Repo) }

	## The wire forms (the nested records are the wire forms of their modules).
	ReleasesWire : { releases : List(Release.Wire), apps : Try(List(Release.Wire), [Missing]), checked : Nullable(Closure.CheckedWire), repos : List(Closure.RepoWire) }
	PageWire : { releases : List(Release.Wire), apps : Try(List(Release.Wire), [Missing]), repos : List(Closure.RepoWire) }
	DetailWire : { artifact : Artifact.Wire, releases : List(Release.Wire), apps : Try(List(Release.Wire), [Missing]), repos : List(Closure.RepoWire) }

	list : List(Str) -> Str
	list = |items| "[${Str.join_with(items, ",")}]"

	releases_text : List(Release.Row) -> Str
	releases_text = |rows| list(rows.map(Release.encode))

	## The members `releases` and `apps` (slice 314c1, P1, P2): `apps` is left out when it is empty.
	rows_text : List(Release.Row), List(Release.Row) -> Str
	rows_text = |releases, apps| {
		more = if (apps.is_empty()) "" else ",\"apps\":${releases_text(apps)}"
		"\"releases\":${releases_text(releases)}${more}"
	}

	repos_text : List(Closure.Repo) -> Str
	repos_text = |repos| list(repos.map(Closure.encode_repo))

	bad_json : _ -> [BadJson(Str)]
	bad_json = |e| BadJson(Str.inspect(e))

	repos_of : List(Closure.RepoWire) -> Try(List(Closure.Repo), [BadJson(Str)])
	repos_of = |wires| wires.map_try(Closure.repo_from_wire)

	encode_releases : Index.Releases -> Str
	encode_releases = |a| {
		checked = match a.checked {
			Ok(c) => Closure.encode_checked(c)
			Err(None) => "null"
		}
		"{${rows_text(a.releases, a.apps)},\"checked\":${checked},\"repos\":${repos_text(a.repos)}}"
	}

	decode_releases : Str -> Try(Index.Releases, [BadJson(Str)])
	decode_releases = |text| {
		parsed : Try(Index.ReleasesWire, _)
		parsed = Json.parse(text)
		w = parsed.map_err(bad_json)?
		Ok({ releases: w.releases.map(Release.from_wire), apps: Release.list_from_wire(w.apps), checked: Nullable.read(w.checked).map_ok(Closure.checked_from_wire), repos: repos_of(w.repos)? })
	}

	encode_page : Index.Page -> Str
	encode_page = |a| "{${rows_text(a.releases, a.apps)},\"repos\":${repos_text(a.repos)}}"

	decode_page : Str -> Try(Index.Page, [BadJson(Str)])
	decode_page = |text| {
		parsed : Try(Index.PageWire, _)
		parsed = Json.parse(text)
		w = parsed.map_err(bad_json)?
		Ok({ releases: w.releases.map(Release.from_wire), apps: Release.list_from_wire(w.apps), repos: repos_of(w.repos)? })
	}

	encode_detail : Index.Detail -> Str
	encode_detail = |a| "{\"artifact\":${Artifact.encode(a.artifact)},${rows_text(a.releases, a.apps)},\"repos\":${repos_text(a.repos)}}"

	decode_detail : Str -> Try(Index.Detail, [BadJson(Str)])
	decode_detail = |text| {
		parsed : Try(Index.DetailWire, _)
		parsed = Json.parse(text)
		w = parsed.map_err(bad_json)?
		Ok({ artifact: Artifact.from_wire(w.artifact)?, releases: w.releases.map(Release.from_wire), apps: Release.list_from_wire(w.apps), repos: repos_of(w.repos)? })
	}
}
