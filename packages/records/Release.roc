import Code
import Nullable

## One release on the wire (Registry R-RE2, R-AP1, R-AP2, R-AP13, R-AP14, R-AP17). Pure.
## The wire members are the table of R-AP49. Every member but `kind` is always written, with null for none (R-AP51). A missing required member is `BadJson` (R-AP51).
## `kind` (slice 314b, Design Q723, R-AP1) is the kind of the artifact of the release: `package`, `platform` or `app`. It is an optional member: left out of the text when it is not known, and read as `Err(None)` (not known) when it is missing, `null`, or a text that is not one of the 3 names. An old reader ignores it (R-AP44). It is a hint to select with, not a proof: `tln` reads the header of the bundle (R-T10).
## `provenance` (slice 122) is the list of the `via` texts of the provenance rows of the release, strongest first: `oidc`, `webhook`, `poll`, `ingest` (R-AP49, R-PU15, Design Q158). It is a required member (R-AP51). The decoder keeps the list as it is sent, also a value that it does not know (R-AP44). The Worker writes the order of `Code.via_sort`.
Release :: [].{

	## `group` and `series` are the two fields of R-AP15. `version` is `Semver.to_str` of the version (R-IK5). `hash` is the base58 hash of the artifact (R-IK1). `repo` is the lower-case GitHub name, `Err(None)` on another host (null). `tag` is null on another host. `published_at` is a time in milliseconds (R-AP50). `yank_reason` is the reason of the last yank. `withdrawn` is the text of R-PU17, R-PU20 or R-PU24, or null; a reader keeps a value that it does not know.
	Row : {
		log_index : U64,
		hash : Str,
		group : Str,
		series : Str,
		version : Str,
		url : Str,
		tag : Try(Str, [None]),
		roc_version : Try(Str, [None]),
		repo : Try(Str, [None]),
		published_at : U64,
		yanked : Bool,
		yank_reason : Try(Str, [None]),
		withdrawn : Try(Str, [None]),
		provenance : List(Str),
		kind : Try(Code.Kind, [None]),

		## `author` or `operator`: the `by` of the last yank (slice 333, Design Q738, R-AP49, R-RE10). An optional field, so that no other record of a row changes. Missing is "not known" or "not yanked". A reader keeps a value that it does not know (R-AP44).
		yanked_by ?: Str,
	}

	## The wire form of a row: a nullable member is `Nullable(Str)`. It is always written, `null` for none. A missing member reads as none.
	Wire : {
		log_index : U64,
		hash : Str,
		group : Str,
		series : Str,
		version : Str,
		url : Str,
		tag : Nullable(Str),
		roc_version : Nullable(Str),
		repo : Nullable(Str),
		published_at : U64,
		yanked : Bool,
		yank_reason : Nullable(Str),
		withdrawn : Nullable(Str),
		provenance : List(Str),
		kind : Try(Nullable(Str), [Missing]),
		yanked_by : Try(Nullable(Str), [Missing]),
	}

	to_wire : Release.Row -> Release.Wire
	to_wire = |r| {
		log_index: r.log_index,
		hash: r.hash,
		group: r.group,
		series: r.series,
		version: r.version,
		url: r.url,
		tag: Nullable.write(r.tag),
		roc_version: Nullable.write(r.roc_version),
		repo: Nullable.write(r.repo),
		published_at: r.published_at,
		yanked: r.yanked,
		yank_reason: Nullable.write(r.yank_reason),
		withdrawn: Nullable.write(r.withdrawn),
		provenance: r.provenance,
		kind: Nullable.write_opt(r.kind.map_ok(Code.kind_to_str)),
		yanked_by: Nullable.write_opt(r.?yanked_by.map_err(|_| None)),
	}

	from_wire : Release.Wire -> Release.Row
	from_wire = |w| {
		row : Release.Row
		row = {
			log_index: w.log_index,
			hash: w.hash,
			group: w.group,
			series: w.series,
			version: w.version,
			url: w.url,
			tag: Nullable.read(w.tag),
			roc_version: Nullable.read(w.roc_version),
			repo: Nullable.read(w.repo),
			published_at: w.published_at,
			yanked: w.yanked,
			yank_reason: Nullable.read(w.yank_reason),
			withdrawn: Nullable.read(w.withdrawn),
			provenance: w.provenance,
			kind: match Nullable.read_opt(w.kind) {
				Ok(text) => Code.kind_from_str(text).map_err(|_| None)
				Err(None) => Err(None)
			},
		}
		match Nullable.read_opt(w.yanked_by) {
			Ok(by) => { ..row, yanked_by: by }
			Err(None) => row
		}
	}

	## The optional member `apps` of the index bodies (slice 314c1, R-AP1): a missing member is no row, and no row gives no member.
	list_from_wire : Try(List(Release.Wire), [Missing]) -> List(Release.Row)
	list_from_wire = |list| (list ?? []).map(from_wire)

	list_to_wire : List(Release.Row) -> Try(List(Release.Wire), [Missing])
	list_to_wire = |rows| if (rows.is_empty()) Err(Missing) else Ok(rows.map(to_wire))

	decode : Str -> Try(Release.Row, [BadJson(Str)])
	decode = |text| {
		parsed : Try(Release.Wire, _)
		parsed = Json.parse(text)
		parsed.map_ok(from_wire).map_err(|e| BadJson(Str.inspect(e)))
	}

	encode : Release.Row -> Str
	encode = |row| Json.to_str(to_wire(row))
}
