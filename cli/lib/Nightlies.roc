import Age
import Channel
import Db
import Fail
import Fallback
import Facts
import Fx
import Clock
import Github
import Host as CodeHost
import HostApi
import Ident
import JsonDoc
import Net
import PinOrder
import RegistryToolchains
import Roots
import Selector
import Text
import semver.Semver

## The list of compiler releases in `direct` mode (CLI 6.2, R-CV1 to R-CV3, R-CV7, R-CV8; Resolution 1, R-NS1; CLI 2, R-SC10, R-SC11, R-SC13).
## The source is the release list of `roc-lang/nightlies`, which `Github.releases!` reads (R-DI2). P0 has no compiler release (R-NS2), so each
## entry is a nightly. These are pure decisions over the text of the pages, one fetch, and the choice of one compiler by the text of an argument of `tln roc`.
## No command uses this module yet (slice 021 and later). `flowprobe nightlies` and `flowprobe compiler` stand in for them.
Nightlies :: [].{

	## A host that has compiler assets (R-CV8). A nightly can lack the asset of a host (the newer nightlies have no `windows_arm64` asset): then it is not a candidate on that host (R-CV2).
	Host : [LinuxX64, LinuxArm64, MacosApple, MacosX64, WindowsX64, WindowsArm64]

	## The asset of a nightly for one host (R-CV2, R-CV3). `url` is `browser_download_url` of the answer: a fake API gives a loopback URL (R-EV19).
	## `sha256` is the 64 hex digits of the `digest` field (`sha256:<hex>`). `Err(None)` is a missing, null or other digest: the install stops with exit 16 (R-CV4, slice 021).
	## Slice 353i (R-CH19): `Err(File(f))` is an asset of a Forgejo host whose release has the file `<name>.sha256`: its URL and its size. A digest of the list does not count there.
	Asset : { name : Str, url : Str, size : U64, sha256 : Try(Str, [None, File({ url : Str, size : U64 })]) }

	## One nightly of the list. `id` is the tag text (R-CV1). `published_at` is in seconds since the epoch (R-DI10). `asset` is the asset for the host of the call:
	## `NoAsset` (a nightly with no asset for the host is not a candidate on that host, R-CV2) or `Several(n)` (2 or more assets: not a candidate, R-CV2).
	Release : { id : Str, published_at : U64, asset : Try(Asset, [NoAsset, Several(U64)]) }

	## R-CV8: the `<target>` of a host in the name of an asset (`roc_nightly-<target>-...`).
	##
	## | Host | Target |
	## | --- | --- |
	## | `LinuxX64` | `linux_x86_64` |
	## | `LinuxArm64` | `linux_arm64` |
	## | `MacosApple` | `macos_apple_silicon` |
	## | `MacosX64` | `macos_x86_64` |
	## | `WindowsX64` | `windows_x86_64` |
	## | `WindowsArm64` | `windows_arm64` |
	target : Host -> Str
	target = |host| match host {
		LinuxX64 => "linux_x86_64"
		LinuxArm64 => "linux_arm64"
		MacosApple => "macos_apple_silicon"
		MacosX64 => "macos_x86_64"
		WindowsX64 => "windows_x86_64"
		WindowsArm64 => "windows_arm64"
	}

	## R-CV1: the parts of a nightly tag in one of the two forms that roc reads (Design 2): `nightly-2026-10-09-258ab27`, and the month as an English name,
	## `nightly-2026-July-31-123c5d7`. The month name has a capital letter and is in full (`January` to `December`). `month` is the number 1 to 12.
	## The sha is 7 or more hex digits, as `Selector` reads it. Any other text is `Err(NotNightly)`. The form is not kept: two tags of the other form with equal date and
	## sha name the same nightly (R-CV1).
	parts : Str -> Try({ year : U64, month : U64, day : U64, sha : Str }, [NotNightly])
	parts = |tag| Nightlies.parts_of("nightly-", tag)

	## R-CH4, R-CH5: the parts of a tag of the channel with the tag-prefix `tag_prefix`: `<tag-prefix><YYYY-MM-DD>-<sha>`. The month name is read for the `nightly` table only (Design Q614 item 7).
	## A tag of another channel, a tag with more parts (`-safe`) and any other text is `Err(NotNightly)`.
	parts_of : Str, Str -> Try({ year : U64, month : U64, day : U64, sha : Str }, [NotNightly])
	parts_of = |tag_prefix, tag| match tag.drop_prefix(tag_prefix).split_on("-") {
		[year, month, day, sha] if tag.starts_with(tag_prefix) => Channel.date_of({ names: tag_prefix == "nightly-" }, year, month, day, sha).map_err(|_| NotNightly)
		_ => Err(NotNightly)
	}

	## R-CH5: the id of a tag. Slice 305 (Design Q712 (A)): the id is the tag text, for each channel. A tag that the table does not read has no id.
	id_of : { name : Str, tag_prefix : Str, tag : Str } -> Try(Str, [NotBuild])
	id_of = |facts| match Nightlies.parts_of(facts.tag_prefix, facts.tag) {
		# Slice 305 (Design Q712 (A)): the id of a build is its tag text, for each channel.
		Ok(_) => Ok(facts.tag)
		Err(NotNightly) => Err(NotBuild)
	}

	## R-CH4, R-CV2: the start of the name of a compiler asset: `roc_` and the tag-prefix and the target and `-`.
	asset_prefix : { tag_prefix : Str, host : Host } -> Str
	asset_prefix = |facts| "roc_${facts.tag_prefix}${Nightlies.target(facts.host)}-"

	## R-CV1, R-CV2, R-CV3, R-DI3, R-NS1: the nightlies of the pages of the release list (the texts that `Github.releases!` gives, in order), for one host.
	##
	## A release of a page (a JSON object):
	##
	## | Field | Use |
	## | --- | --- |
	## | `tag_name` | A text. A tag that `parts` does not read is not a compiler and is skipped, with no warning. |
	## | `draft`, `prerelease` | `true` skips the release (R-DI3 applies, R-CV1) |
	## | `published_at` | `YYYY-MM-DDTHH:MM:SSZ` (R-DI10). Not read for a skipped release. |
	## | `assets` | A list of objects. Each has `name`, `size`, `digest` and `browser_download_url`. Other fields are not read. A release with no `assets` has no asset. |
	##
	## The asset (R-CV2): the assets whose name starts with `roc_nightly-<target>-` (the `-` after the target is part of the prefix) and ends with `.tar.gz`, or `.zip`
	## for `WindowsX64` and `WindowsArm64`. The date and the sha in the asset name are not compared with the tag. Other assets are not compilers (`roc_nightly-source-*`, `*.wasm.zst`).
	## One match: `Ok(asset)`. None: `Err(NoAsset)`. 2 or more: `Err(Several(n))`. The release stays in the list in each case.
	## The sha256 (R-CV3): the `digest` of that asset. A text `sha256:` and 64 hex digits (lower case) gives the digits. A null, a missing field, another algorithm and any other text give `Err(None)`.
	##
	## A page that is not a JSON array of objects, a release with no text `tag_name`, and a nightly that is not a draft or a prerelease and has no `published_at`
	## that `Clock.parse_utc` reads, are `Err(BadPage(n))`, with `n` the 1-based number of the page. The result is in the order of `order` (R-NS1).
	releases : { host : Host, pages : List(Str) } -> Try(List(Release), [BadPage(U64)])
	releases = |facts| Nightlies.releases_of({ host: facts.host, pages: facts.pages, channel: { name: "nightly", source: "roc-lang/nightlies", tag_prefix: "nightly-" } })

	## R-CH4: as `releases`, for the channel `channel` . The id is `Nightlies.id_of`; the asset starts with `Nightlies.asset_prefix`.
	## Slice 353i (R-CH18, R-CH19): the host of `source` gives the rules of a release:
	##
	## | | github.com | A Forgejo host |
	## | --- | --- | --- |
	## | `published_at` | `Clock.parse_utc` | `Clock.parse_offset` |
	## | An asset counts when | its name fits | its name fits, `type` is `attachment`, and `browser_download_url` is on the host, in the repository, and ends with the name |
	## | The sha256 | `digest` | the asset `<name>.sha256` (`File`), by the same conditions. A `digest` does not count |
	releases_of : { host : Host, pages : List(Str), channel : { name : Str, source : Str, tag_prefix : Str, .. } } -> Try(List(Release), [BadPage(U64)])
	releases_of = |facts| facts.pages
		.map_with_index(|text, i| (i + 1, text))
		.fold_try(
			[],
			|found, (n, text)| match JsonDoc.parse(text) {
				Ok(Arr(items)) => items.fold_try(found, |acc, doc| read_release(facts.host, facts.channel, acc, doc).map_err(|_| BadPage(n)))
				_ => Err(BadPage(n))
			},
		)
		.map_ok(Nightlies.order)

	## R-NS1: the order of the nightlies, the oldest first. The date of the tag first (year, month number, day: the month name is read as its number, not as text).
	## On the same date: `published_at`, then the tag text in byte order. A later date is later also when its `published_at` is earlier.
	## Slice 269b1 (B2, Q648): each line has its own order. The ids of the release line (`PinOrder.is_stable`: `X.Y.Z`, `X.Y.Z-<pre>`) are in version order (`PinOrder.by_version`, never by date), then the tag text.
	## They come before every other id (as before this slice: a release had no date key). The order between the lines means nothing (no order across lines, Q648).
	order : List(Release) -> List(Release)
	order = |list| list.sort_with(
		|a, b| {
			stable_a = PinOrder.is_stable(a.id)
			stable_b = PinOrder.is_stable(b.id)
			if stable_a and stable_b {
				match PinOrder.by_version(a.id, b.id) {
					Same => Text.compare(a.id, b.id)
					other => other
				}
			} else if stable_a {
				Before
			} else if stable_b {
				After
			} else {
				match compare_numbers(sort_key(a), sort_key(b)) {
					Same => Text.compare(a.id, b.id)
					other => other
				}
			}
		},
	)

	## Slice 269b1 (B1; R-CV2, R-CV3, R-CV4, R-DI3, D-ASSET, Q648): the releases of the pages of the release list of `roc-lang/roc` (`GET /repos/roc-lang/roc/releases?per_page=100`, R-DI2), for one host.
	##
	## | Entry of a page | Result |
	## | --- | --- |
	## | `tag_name` is `X.Y.Z` (`PinOrder.is_release`), `draft` and `prerelease` are false, `published_at` is read by `Clock.parse_utc` | A release. `id` is the tag. |
	## | Any other entry (a draft, a prerelease, `0.1.0_RC1`, `0.1.0-RC2`, an old Rust tag, `nightly`, a bad `published_at`, not an object) | Skipped, with no warning. It is never a bad page (mutant M9). |
	##
	## The asset (D-ASSET): the one asset whose name is EQUAL to `roc-<target>-<tag>.tar.gz` (`.zip` for `WindowsX64` and `WindowsArm64`). None: `Err(NoAsset)`. 2 with that name: `Err(Several(2))`.
	## The release stays in the list in each case. The sha256 is that of `releases` (R-CV3: `sha256:<64 hex>`, else `Err(None)`). The order is by version, the oldest first (Q648). A page that is not a JSON array: `Err(BadPage(n))`.
	stable_releases : { host : Host, pages : List(Str) } -> Try(List(Release), [BadPage(U64)])
	stable_releases = |facts| facts.pages
		.map_with_index(|text, i| (i + 1, text))
		.fold_try(
			[],
			|found, (n, text)| match JsonDoc.parse(text) {
				Ok(Arr(items)) => Ok(found.concat(items.keep_oks(|doc| read_stable(facts.host, doc))))
				_ => Err(BadPage(n))
			},
		)
		.map_ok(Nightlies.order)

	## Slice 269b (RQ9 (a), Q647, Q650 D3): the answer of `GET /repos/<repo>/releases/tags/<id>` for a NAMED full id (a release, a prerelease or a nightly). `prerelease` does not skip it.
	## The asset rule is that of the line of the id: equality for the release line (`stable_releases`), R-CV2 (`roc_nightly-<target>-`) for a nightly (`releases`).
	## A body that is not a JSON object, a `tag_name` that is not `id`, or no `published_at` that `Clock.parse_utc` reads: `Err(BadAnswer)`.
	tag_release : { host : Host, id : Str, body : Str } -> Try(Release, [BadAnswer])
	tag_release = |facts| match JsonDoc.parse(facts.body) {
		Ok(Obj(pairs)) => {
			if (text_field(pairs, "tag_name") != facts.id) return Err(BadAnswer)
			published_at = match field(pairs, "published_at") {
				Ok(Text(t)) => Clock.parse_utc(t).map_err(|_| BadAnswer)?
				_ => return Err(BadAnswer)
			}
			asset = if (PinOrder.is_stable(facts.id)) equal_asset(facts.host, facts.id, pairs) else asset_of(facts.host, "nightly-", PinOrder.plain_of(facts.id).is_ok(), pairs)
			Ok({ id: facts.id, published_at, asset })
		}
		_ => Err(BadAnswer)
	}

	## Slice 269b (Q647, B7, B10, R-CV1): the repo of a full id. `roc-lang/roc` for `X.Y.Z` and `X.Y.Z-<pre>` (`PinOrder.is_stable`, also over the limits of R-IK9), `roc-lang/nightlies` for a nightly
	## in each tag form (`parts`). Any other text (a git, link or copy build, a build part, `0.1.0_RC1`, `v0.1.0`, a prefix, the empty text): `Err(NoSource)`.
	repo_of : Str -> Try(Str, [NoSource])
	repo_of = |id| if PinOrder.is_stable(id) {
		Ok("roc-lang/roc")
	} else if Nightlies.parts(id).is_ok() or PinOrder.plain_of(id).is_ok() {
		Ok("roc-lang/nightlies")
	} else {
		Err(NoSource)
	}

	## Slice 269b (Q647, Q650 D9; TW24 text of the slice file): the note for a named compiler that the registry does not list. One line, no line end.
	## `note: <id> is not in the registry log: it comes from https://github.com/<repo>/releases/tag/<id> and only its GitHub digest is checked.`
	not_in_log : Str -> Str
	not_in_log = |id| {
		repo = Nightlies.repo_of(id) ?? "roc-lang/nightlies"
		"note: ${id} is not in the registry log: it comes from https://github.com/${repo}/releases/tag/${id} and only its GitHub digest is checked."
	}

	## Slice 269b (Q647, Q651 (D), RQ10 (N3), Q650 D8; B5 to B8): where a named full id comes from when a registry is set. `list` is `Read(tags)` (the tags of all rows of `GET /v1/toolchains`
	## that the run read to the end, each target, before each filter) or `Unread(fail)`. `seen`: the tag is in the kept rows of an earlier read, or has a first-seen row with the source `registry`.
	## `log` is `--snapshot log:N`. The first row that holds wins:
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `Unread(fail)` | `Err(fail)` (exit 15): a list that was not read is never "not listed" (mutant M2) |
	## | 2 | A tag of the list is `id`, or the same nightly in the other tag form (R-CV1) | `Ok(Listed)`: the registry row only, never GitHub (B6) |
	## | 3 | `seen` | kind `Integrity` (exit 16): `<id> was in the registry list before, and the registry no longer lists it. Talon does not take it from GitHub.` |
	## | 4 | `log` is `Ok(n)` | kind `NoTuple` (exit 10): `<id> is not in the registry log, so --snapshot log:<n> cannot select it. A compiler that the registry does not list has no log index.` |
	## | 5 | Else | `Ok(Github(repo_of(id)))` |
	##
	## Slice 269d1 (B11, Q647, Q670, D-STOP condition 1; mutant M10): `yanked` is the yank set of the registry (left out: none). A yanked id (or the same build in the other tag form, Q269d1-5 (a)) is tested before row 2: it is `Ok(Listed)`
	## (a yanked compiler counts as listed), also with no row, with `seen` and with `log`. So it never goes to GitHub.
	named_source : { id : Str, list : [Read(List(Str)), Unread(Fail)], seen : Bool, log : Try(U64, [None]), yanked ?: List(Str) } -> Try([Listed, Github(Str)], Fail)
	named_source = |facts| match facts.list {
		Unread(fail) => Err(fail)
		Read(tags) =>
			if Nightlies.is_yanked(facts.?yanked ?? [], facts.id) or tags.any(|t| t == facts.id or Nightlies.same_nightly(t, facts.id)) {
				Ok(Listed)
			} else if facts.seen {
				Err(Fail.new(Integrity, "${facts.id} was in the registry list before, and the registry no longer lists it. Talon does not take it from GitHub."))
			} else {
				match facts.log {
					Ok(n) => Err(Fail.new(NoTuple, "${facts.id} is not in the registry log, so --snapshot log:${n.to_str()} cannot select it. A compiler that the registry does not list has no log index."))
					Err(None) => Ok(Github(Nightlies.repo_of(facts.id) ?? "roc-lang/nightlies"))
				}
			}
	}

	## Slice 269d1 (B11, Q670, Q269d1-5 (a)): is `id` in the yank set? A tag of the set that is `id`, or the same build in the other tag form (`same_nightly`, R-CV1).
	is_yanked : List(Str), Str -> Bool
	is_yanked = |yanked, id| yanked.any(|t| t == id or Nightlies.same_nightly(t, id))

	## Slice 269d1 (B11, R-NS3, Q670): an automatic choice skips a yanked compiler. The releases that a tag of `yanked` names (`is_yanked`) are taken out; the order stays; an unknown tag of the set is ignored.
	not_yanked : { releases : List(Release), yanked : List(Str) } -> List(Release)
	not_yanked = |facts| facts.releases.keep_if(|r| !Nightlies.is_yanked(facts.yanked, r.id))

	## Slice 269d1 (B11, Q647, Q670; TW24 text): the warning for a yanked compiler that the user names. One line, no line end.
	yanked_warning : Str -> Str
	yanked_warning = |id| "warning: ${id} is yanked by the registry. Talon uses it because you named it."

	## Slice 269d1 (B11, R-NS2, R-NS3, D-STOP condition 2; TW24 text): the stop when an automatic choice finds only yanked releases. Kind `NoTuple` (exit 10). `target` is `Nightlies.target` of the host.
	all_yanked : Str -> Fail
	all_yanked = |on| Fail.new(NoTuple, "every release that the registry lists for ${on} is yanked")

	## Slice 269d1 (D-ASSET, Q268-8): the asset name of a release: `roc-<target>-<tag>.tar.gz`, `.zip` for a Windows target.
	release_asset : { tag : Str, target : Str } -> Str
	release_asset = |x| {
		extension = if (x.target.starts_with("windows_")) ".zip" else ".tar.gz"
		"roc-${x.target}-${x.tag}${extension}"
	}

	## Slice 269d1 (R-CV3, Q269d1-2 (a), D-ASSET; TW24 text): the asset name of a release row must be `release_asset` (equality, never a prefix). Else kind `Integrity` (exit 16):
	## `<tag> (<target>): the registry row names the asset <name>, but the asset of the release is <expected>. Talon wrote nothing.` A tag that is not a release (a nightly) is not checked.
	asset_check : { tag : Str, target : Str, name : Str } -> Try({}, Fail)
	asset_check = |x| {
		want = Nightlies.release_asset({ tag: x.tag, target: x.target })
		if !PinOrder.is_release(x.tag) or x.name == want {
			Ok({})
		} else {
			Err(Fail.new(Integrity, "${x.tag} (${x.target}): the registry row names the asset ${x.name}, but the asset of the release is ${want}. Talon wrote nothing."))
		}
	}

	## R-C7 for compilers (R-NS3: where Talon selects a compiler by itself): hides the nightlies that are too new. A nightly is visible when it is at least
	## `min_age` seconds old (`now - published_at >= min_age`: "at least 2 days old", R-RU1) and, when there is a `snapshot` time, it is not later than it (R-DT4: a
	## release published after that time is hidden). `min_age` 0 hides nothing (`"0d"`). A release whose name (`Age.compiler_name`) a pattern of `exclude` matches is not hidden by the age (R-C15); the snapshot still hides it. `keep` are ids that are never hidden (R-C9: the value that a pin has now).
	## The order of `list` stays. A user that names a compiler is not limited by this (R-NS4, R-C7): `pick` takes the full list for names.
	## R-CH9, R-C15: `channels` are the tables that give the name of a user-channel build (its `source`). `recorded` are the `source` values of the `.talon.json` of installed builds, used when no table has the name.
	## Slice 277b2 (Q277-12 (a), Q277b2-2 (a)): a twin row takes the time of its plain row (as `SafeRoc.age_time`) for the age and the snapshot; a twin with no plain row in `list` keeps its own time.
	visible : { list : List(Release), now : U64, min_age : U64, snapshot : Try(U64, [None]), keep : List(Str), exclude : List(Str), channels ?: List({ name : Str, source : Str, tag_prefix : Str }), recorded ?: List({ id : Str, source : Str }) } -> List(Release)
	visible = |facts| facts.list.keep_if(
		|r| {
			at_time = gate_time(facts.list, r)
			not_after = match facts.snapshot {
				Ok(at) => at_time <= at
				Err(None) => Bool.True
			}
			hidden = Age.hides({ now: facts.now, min_age: facts.min_age, published_at: at_time, exclude: facts.exclude, name: Age.compiler_name_in({ tables: facts.?channels ?? [], recorded: note_of(facts.?recorded ?? [], r.id) }, r.id) })
			facts.keep.contains(r.id) or (!hidden and not_after)
		},
	)

	## R-CV2, R-CV8: the candidates on the host of `releases`: the nightlies with one asset (`asset` is `Ok`). A nightly with no asset or with 2 or more is not a candidate.
	## The order of `list` stays. A command builds `named` and `auto` of `pick` from the candidates only (`auto` is `visible` of the candidates): a nightly that cannot be installed on
	## the host is not named, not the newest and not a step (the review of slice 020, Q1).
	candidates : List(Release) -> List(Release)
	candidates = |list| list.keep_if(|r| r.asset.is_ok())

	## Why `pick` found no compiler.
	##
	## | Tag | Case |
	## | --- | --- |
	## | `Empty` | `@latest` and the domain `auto` has no compiler |
	## | `NoMatch(text)` | No id matches the text |
	## | `Ambiguous({ text, ids })` | The prefix matches 2 or more ids. `ids` are those ids in the order of `named`. |
	## | `NoBase` | A relative step, and no compiler is selected (R-SO14) |
	## | `BaseNotListed(id)` | A relative step, and the selected compiler `id` is not in `auto` (question Q3) |
	## | `OutOfRange({ base, step })` | The step goes past the oldest or the newest compiler of `auto` in the line of `base` |
	## | `UserTag({ text, name })` | Slice 241 (R-SL6): `@<user id>`, the tag of a user channel, is not a ref |
	PickError : [Empty, NoMatch(Str), Ambiguous({ text : Str, ids : List(Str) }), NoBase, BaseNotListed(Str), OutOfRange({ base : Str, step : I64 }), UserTag({ text : Str, name : Str })]

	## R-SC10, R-SC11, R-SC13, R-SL5, R-SL7, R-SL6, R-CV1, R-NS1: the full id of the compiler that an argument of `tln roc ...` (or `roc +<id>`) names.
	## Talon stores only full ids, so the caller writes the result and never the text.
	##
	## `named` are the ids that a user can name, in the order of R-NS1 (the full list: the switch and `min-release-age` do not limit a name, R-NS4, R-C7).
	## `auto` are the ids that Talon can select by itself, in the order of R-NS1 (after the nightly switch, `visible` and the range: R-NS3, R-C7).
	## `base` is the compiler that Resolution 13 selects in the current directory, for a relative step.
	##
	## One leading `@` of `text` is read and dropped. Then:
	##
	## | Text | Result |
	## | --- | --- |
	## | `latest` (after `@`) | The last id of `auto` (R-SL5, R-NS3). `Err(Empty)` for an empty `auto`. |
	## | A step `-N` or `+N` (after `@`) | The id N places before (`-`) or after (`+`) `base` in `auto` (R-SL7). `base` is found as `canonical` finds an id. Slice 269c1 (Q648, B4): only the ids of `auto` in the line of `base` (`PinOrder.line`) count, so a step never goes into the other line. `Err(NoBase)`, `Err(BaseNotListed)`, `Err(OutOfRange)`. |
	## | A full nightly id that is in `named`, exact | That id |
	## | A full nightly id in the other form (date and sha equal) of an id of `named` | The id of `named`, so the tag text (R-CV1) |
	## | Any other text | A prefix (byte order, no change of case). One id of `named` has it: that id. None: `NoMatch`. 2 or more: `Ambiguous` (R-SC10) |
	pick : { text : Str, named : List(Str), auto : List(Str), base : Try(Str, [None]) } -> Try(Str, PickError)
	pick = |facts| {
		at = facts.text.starts_with("@")
		text = facts.text.drop_prefix("@")
		match (at, Selector.parse(text, Bool.False)) {
			# Slice 241 (R-SL6): the tag of a user channel is not a ref.
			(Bool.True, _) if Channel.user_parts(text).is_ok() => Err(UserTag({ text: facts.text, name: Channel.name_of_id(text, []) }))
			(Bool.True, Ok(Latest)) => match facts.auto.last() {
				Ok(id) => Ok(id)
				Err(_) => Err(Empty)
			}
			(Bool.True, Ok(Step(n))) => step_from(facts.auto, facts.base, n)
			_ => by_name(facts.named, text)
		}
	}

	## The failure of a `PickError` (a proposal, TW24). The texts and kinds:
	##
	## | Error | Kind | Message |
	## | --- | --- | --- |
	## | `Empty` | `NoTuple` | `no compiler is known` |
	## | `NoMatch("nightly-2026-11")` | `Usage` | `no compiler matches nightly-2026-11` |
	## | `Ambiguous` | `Usage` | `nightly-2026-09-01 matches 2 compilers: <id>, <id>. Use a longer prefix or the full id.` |
	## | `NoBase` | `Environment` | `no compiler is selected, so a relative step has no start. Run: tln roc install @latest and tln roc default <id>` |
	## | `BaseNotListed(id)` | `Usage` | `<id> is not in the list of compilers, so a relative step has no start` |
	## | `OutOfRange({ base, step })` | `Usage` | `no compiler is 1 step older than <base>`, `no compiler is 3 steps newer than <base>` |
	failure : PickError -> Fail
	failure = |error| match error {
		Empty => Fail.new(NoTuple, "no compiler is known")
		NoMatch(text) => Fail.new(Usage, "no compiler matches ${text}")
		Ambiguous({ text, ids }) => Fail.new(Usage, "${text} matches ${ids.len().to_str()} compilers: ${Str.join_with(ids, ", ")}. Use a longer prefix or the full id.")
		NoBase => Fail.new(Environment, "no compiler is selected, so a relative step has no start. Run: tln roc install @latest and tln roc default <id>")
		BaseNotListed(id) => Fail.new(Usage, "${id} is not in the list of compilers, so a relative step has no start")
		UserTag({ text, name }) => Fail.new(Usage, "${text} is a user-channel tag, not a ref. Use ${name}@latest or ${name}@-1")
		OutOfRange({ base, step }) => {
			count = step.abs().to_str()
			steps = if (step.abs() == 1) "1 step" else "${count} steps"
			way = if (step < 0) "older" else "newer"
			Fail.new(Usage, "no compiler is ${steps} ${way} than ${base}")
		}
	}

	## R-CV1: two ids of the two tag forms name one nightly when the date and the sha are equal.
	same_nightly : Str, Str -> Bool
	same_nightly = |a, b| match (Nightlies.parts(a), Nightlies.parts(b)) {
		(Ok(x), Ok(y)) => x == y
		# Slice 277a (R-CV1): 2 twins in the 2 tag forms are one twin. A twin is never its plain nightly.
		_ => PinOrder.plain_of(a).is_ok() and PinOrder.plain_of(b).is_ok() and PinOrder.same_id(a, b)
	}

	## R-CV6 (slice 030b): the rows to record for a list. One row for each release that has an asset for the host (`Ok(asset)`) and a sha256 (`asset.sha256` is `Ok`), in the order of `releases`:
	## `{ tag: <id>, target: Nightlies.target(host), sha256, source: GithubDigest }` (the source of `direct` mode, R-CV3). A release with `NoAsset`, `Several(n)` or no sha256 gives no row (R-CV4 stops an install of it).
	pins : { host : Host, releases : List(Release) } -> List(Db.Pinned)
	pins = |facts| pins_of(facts.host, facts.releases, GithubDigest)

	## R-CV6 (slice 030b): the list with no release that has a change. A release is dropped when `changed` has a row with its id as `now.tag`. The order of the other releases stays. The tag is compared as text.
	without_changed : { releases : List(Release), changed : List(Facts.Change) } -> List(Release)
	without_changed = |facts| facts.releases.keep_if(|release| !facts.changed.any(|change| change.now.tag == release.id))

	## R-CV6, R-C9 (review of slice 030b, Q1): the `auto` list for a relative step (`@-N`, `@+N`, R-SL7). An installed compiler whose tag changed stays in use, so it must stay a base for a step. `releases` are the releases
	## of the list (the candidates and the others, no changed tag), `dropped` are the releases that `without_changed` took out, `auto` are the ids of `Toolchain.domain`, `base` is `Base.selected!`.
	##
	## | Case | Result |
	## | --- | --- |
	## | `base` is `Err(None)`, or it is not a release of `dropped` (an id, or the same nightly in the other tag form, R-CV1) | `auto` as it is |
	## | `base` is a release of `dropped` | The ids of `releases` and `dropped` in the order of R-NS1 (`order`) that are in `auto`, and the id of that one dropped release in its place. No other dropped release is added, so a step never lands on a changed tag |
	auto_with_base : { releases : List(Release), dropped : List(Release), auto : List(Str), base : Try(Str, [None]) } -> List(Str)
	auto_with_base = |facts| match facts.base {
		Err(None) => facts.auto
		Ok(base) => match facts.dropped.find_first(|release| release.id == base or Nightlies.same_nightly(release.id, base)) {
			Err(_) => facts.auto
			Ok(back) => Nightlies.order(facts.releases.append(back)).map(|release| release.id).keep_if(|id| id == back.id or facts.auto.contains(id))
		}
	}

	## The one fetch (R-CV1, R-DI2): `Github.releases!` for `roc-lang/nightlies`, then `releases`. The calls are those of `Github.releases!` (cache pages in
	## `talon/index/github/roc-lang/nightlies/`, no lock, R-CC11). `source` is the one of `Github.releases!`. A `BadPage(n)` is a failure of kind `Network`:
	## `page <n> of roc-lang/nightlies is not a release list`. A bad page is not cached (G3 of the review): `Github.releases!` does not write a page that is not a JSON array, so the next call asks the server again. With `Missing` the list is empty (the command decides, R-DI12).
	##
	## Slice 030b (R-CV6, R-CV3): after `releases`, `Facts.pin_all!` gets the rows of `Nightlies.pins` (the calls of `compat.db` follow the calls of `Github.releases!`, for each list that is read, also a cached one).
	## `changed` is its result. `releases` is `Nightlies.without_changed`: a tag with a changed sha256 is no candidate for any command. `dropped` are the releases that it took out (the releases of the list with a tag of `changed`, in the order of `releases`). With `Missing` there is no row, so no call. The failure of `Facts.pin_all!` (`TooNew`, exit 19) is the failure of `list!`.
	list! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release) }, Fail)
	list! = |fx, facts| {
		found = Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "nightlies", now: facts.now, offline: facts.offline })?
		match Nightlies.releases({ host: facts.host, pages: found.pages }) {
			Ok(list) => {
				changed = Facts.pin_all!(fx, { roots: facts.roots, listed: Nightlies.pins({ host: facts.host, releases: list }) })?
				kept = Nightlies.without_changed({ releases: list, changed })
				Ok({ releases: kept, source: found.source, changed, dropped: list.keep_if(|release| !kept.any(|k| k.id == release.id)) })
			}
			Err(BadPage(n)) => Err(Fail.new(Network, "page ${n.to_str()} of roc-lang/nightlies is not a release list"))
		}
	}

	## Slice 269b1 (B4; Q651 (E), Q650 D7, RQ1 (a), RQ3 (a), RQ14 (a)): does `@latest` in `direct` mode read the release list of `roc-lang/roc`? `@latest` follows the line of the default compiler (`default-roc`).
	## With no default it follows the line of the installed compilers (`installed`: a release among them is the release line), and with none it is the release line.
	##
	## | `default` | `installed` | Result |
	## | --- | --- | --- |
	## | A release or prerelease | any | `True` |
	## | Another id (a nightly, a user build) | any | `False` |
	## | Unset | empty, or has an id of the release line | `True` |
	## | Unset | only other ids | `False` |
	reads_releases : { default : Try(Str, [Unset]), installed : List(Str) } -> Bool
	reads_releases = |facts| match facts.default {
		Ok(id) => PinOrder.is_stable(id)
		Err(Unset) => facts.installed.is_empty() or facts.installed.any(PinOrder.is_stable)
	}

	## Slice 269b1 (B4; Q650 D7 (a), RQ14 (a), TW24 proposal of `roc/ri14-direct-release-list`): the note when the release list cannot be read. `why` is the failure text.
	## `note: the release list of roc-lang/roc cannot be read (<why>): this run chooses from the nightlies only.`
	releases_note : Str -> Str
	releases_note = |why| "note: the release list of roc-lang/roc cannot be read (${why}): this run chooses from the nightlies only."

	## Slice 269b1 (B4, R-DI2, Q650 D7): as `list!`, with the release list of `roc-lang/roc` read after the list of the nightlies (its own cache dir `talon/index/github/roc-lang/roc/`).
	## A failure of the release list read, or a bad page of it, is the note `releases_note` on stderr, and the run goes on with the nightlies only (mutant M9). Then one `Facts.pin_all!` for the rows of both lists.
	## `stable` is true when the release list was read.
	list_lines! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), stable : Bool }, Fail)
	list_lines! = |fx, facts| {
		found = Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "nightlies", now: facts.now, offline: facts.offline })?
		nightlies = match Nightlies.releases({ host: facts.host, pages: found.pages }) {
			Ok(list) => list
			Err(BadPage(n)) => return Err(Fail.new(Network, "page ${n.to_str()} of roc-lang/nightlies is not a release list"))
		}
		(stable, read) = match Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "roc", now: facts.now, offline: facts.offline }) {
			Ok(got) => match Nightlies.stable_releases({ host: facts.host, pages: got.pages }) {
				Ok(list) => (list, Bool.True)
				Err(BadPage(n)) => {
					fx.err!("${Nightlies.releases_note("page ${n.to_str()} of roc-lang/roc is not a release list")}\n")
					([], Bool.False)
				}
			}
			Err(fail) => {
				fx.err!("${Nightlies.releases_note(fail.message)}\n")
				([], Bool.False)
			}
		}
		list = Nightlies.order(stable.concat(nightlies))
		changed = Facts.pin_all!(fx, { roots: facts.roots, listed: Nightlies.pins({ host: facts.host, releases: list }) })?
		kept = Nightlies.without_changed({ releases: list, changed })
		Ok({ releases: kept, source: found.source, changed, dropped: list.keep_if(|release| !kept.any(|k| k.id == release.id)), stable: read })
	}

	## Slice 269c3 (Q269c3-4, TW24 proposal of `outdated/rc36`): as `list_lines!`, with the release list of `roc-lang/roc` read first, then the list of the nightlies (`tln outdated` with members of 2 lines, the order of the members).
	## A failure of the release list read, or a bad page of it, is the note `releases_note` on stderr, and the run goes on with the nightlies only. Then one `Facts.pin_all!` for the rows of both lists.
	list_lines_stable_first! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), stable : Bool }, Fail)
	list_lines_stable_first! = |fx, facts| {
		(stable, read) = match Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "roc", now: facts.now, offline: facts.offline }) {
			Ok(got) => match Nightlies.stable_releases({ host: facts.host, pages: got.pages }) {
				Ok(list) => (list, Bool.True)
				Err(BadPage(n)) => {
					fx.err!("${Nightlies.releases_note("page ${n.to_str()} of roc-lang/roc is not a release list")}\n")
					([], Bool.False)
				}
			}
			Err(fail) => {
				fx.err!("${Nightlies.releases_note(fail.message)}\n")
				([], Bool.False)
			}
		}
		found = Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "nightlies", now: facts.now, offline: facts.offline })?
		nightlies = match Nightlies.releases({ host: facts.host, pages: found.pages }) {
			Ok(list) => list
			Err(BadPage(n)) => return Err(Fail.new(Network, "page ${n.to_str()} of roc-lang/nightlies is not a release list"))
		}
		list = Nightlies.order(stable.concat(nightlies))
		changed = Facts.pin_all!(fx, { roots: facts.roots, listed: Nightlies.pins({ host: facts.host, releases: list }) })?
		kept = Nightlies.without_changed({ releases: list, changed })
		Ok({ releases: kept, source: found.source, changed, dropped: list.keep_if(|release| !kept.any(|k| k.id == release.id)), stable: read })
	}

	## Slice 269c2 (B9, Q648, Q650 D7): as `list!`, for the release list of `roc-lang/roc` only (its cache dir `talon/index/github/roc-lang/roc/`). A search in the release line (`probe --range` with a release pin) reads no nightly list.
	## A bad page is a failure of kind `Network`: `page <n> of roc-lang/roc is not a release list`.
	list_stable! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release) }, Fail)
	list_stable! = |fx, facts| {
		found = Github.releases!(fx, { net: facts.net, roots: facts.roots, owner: "roc-lang", repo: "roc", now: facts.now, offline: facts.offline })?
		match Nightlies.stable_releases({ host: facts.host, pages: found.pages }) {
			Ok(list) => {
				changed = Facts.pin_all!(fx, { roots: facts.roots, listed: Nightlies.pins({ host: facts.host, releases: list }) })?
				kept = Nightlies.without_changed({ releases: list, changed })
				Ok({ releases: kept, source: found.source, changed, dropped: list.keep_if(|release| !kept.any(|k| k.id == release.id)) })
			}
			Err(BadPage(n)) => Err(Fail.new(Network, "page ${n.to_str()} of roc-lang/roc is not a release list"))
		}
	}

	## Slice 240 (R-CH4, R-CH16, R-CV3, R-CV6): the list of a user channel, as `list!`. The repo is the `source` of the table (`owner/repo`, as written). The pages are cached in `talon/index/github/<owner>/<repo>/`.
	## Slice 353i (R-CH18): `HostApi.list!` reads the list from the host of the source (a Forgejo host: `talon/index/<host name>/<owner>/<repo>/`).
	## The rows of `compat.db` have the channel name and its `source`. The list is always `direct`: no registry is read.
	list_channel! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host, channel : { name : Str, source : Str, tag_prefix : Str } } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), via : Nightlies.Source, rows : List(RegistryToolchains.Row), tags : List(Str), fell : Try(Fallback.Fell, [None]), yanked : List(Str) }, Fail)
	list_channel! = |fx, facts| {
		from = Channel.repo_of(facts.channel.source)
		found = HostApi.list!(fx, { net: facts.net, host: from.host, roots: facts.roots, owner: from.owner, repo: from.repo, now: facts.now, offline: facts.offline })?
		match Nightlies.releases_of({ host: facts.host, pages: found.pages, channel: facts.channel }) {
			Ok(list) => {
				# Slice 353i: an asset of a Forgejo host has no sha256 here, so it gives no row (its row is written at the install, R-CV6).
				listed = pins_of(facts.host, list, GithubChannel({ name: facts.channel.name, source: facts.channel.source }))
				changed = Facts.pin_all!(fx, { roots: facts.roots, listed })?
				kept = Nightlies.without_changed({ releases: list, changed })
				Ok(Nightlies.via({ releases: kept, source: found.source, changed, dropped: list.keep_if(|release| !kept.any(|k| k.id == release.id)) }, Direct, Err(None)))
			}
			Err(BadPage(n)) => Err(Fail.new(Network, "page ${n.to_str()} of ${facts.channel.source} is not a release list"))
		}
	}

	## Slice 204 (R-CV1, R-CV2, R-CV3, R-AP50): the nightlies of the host from the rows of a registry (`RegistryToolchains.visible` has already hidden the rows above `log:N`). Pure.
	## One release for each row with `target == Nightlies.target(host)` and a tag that `Nightlies.parts` reads (a row of another target gives no release on this host, as a nightly with no asset for it: R-CV2). Of two rows of one tag and target the row with the smaller `log_index` counts (any order in the list); the later one is dropped (`row_changes` sees it).
	## `id` is the tag, `published_at` is the row value in seconds (`published_at // 1000`: R-AP50 gives milliseconds, R-DI10 seconds). `asset` is `Ok` with `name` = `asset_name`, `size` = the row `size` (R-AP80; a row with size 0 is `Err(NoAsset)`, Q340), `url` = `https://github.com/roc-lang/nightlies/releases/download/<tag>/<asset_name>` (Q1 of slice 204),
	## and `sha256` = `Ok(<the row sha256>)` when it is 64 lower-case hex digits, else `Err(None)` (R-CV4 then stops an install). An `asset_name` that is not a safe path part (`Ident.safe_part`, R-CV2, R-SE18) gives `Err(NoAsset)`. The result is in the order of `order` (R-NS1).
	##
	## Slice 269d1 (B1, B2; R-CV1, D-LEAF, Q269d1-1 (a), RQ18 (a)): a row whose tag is a release `X.Y.Z` (`PinOrder.is_release`) inside the limits of D-ID (not `PinOrder.over_limit`) is a release too, by the same rules.
	## Its URL repo is `roc-lang/roc` (`repo_of` of the tag). Any other tag form (a prerelease, `v0.1.0`, a build part, a release twin `0.1.0-safe`, an over-limit version) is skipped, never an error.
	## Slice 277, row A5: a row whose tag is a nightly tag and `-safe` is the release of the twin. Its asset is a `-safe` asset; the row of a plain id with a `-safe` asset is `Err(NoAsset)`, and the reverse.
	## A release with rows for other targets only is in the list with `asset: Err(NoAsset)` (it is listed; `candidates` drops it). A nightly with rows for other targets only gives no release (R-CV2).
	from_rows : { host : Host, rows : List(RegistryToolchains.Row) } -> List(Release)
	from_rows = |facts| {
		want = Nightlies.target(facts.host)
		listed = facts.rows.keep_if(|row| row_form(row.tag))
		mine = listed.keep_if(|row| row.target == want)
		first = mine.fold([], |acc, row| keep_first(acc, row))
		others = listed
			.keep_if(|row| PinOrder.is_release(row.tag) and !mine.any(|m| m.tag == row.tag))
			.fold([], |acc, row| keep_first(acc, row))
			.map(|row| { id: row.tag, published_at: row.published_at // 1000, asset: Err(NoAsset) })
		Nightlies.order(first.map(row_release).concat(others))
	}

	## Slice 204 (R-CV3, R-CV5, R-CV6): as `pins`, with the source `Registry` (the sha256 comes from the registry, not from a GitHub `digest`). One row for each release with an asset and a sha256, in the order of `releases`.
	registry_pins : { host : Host, releases : List(Release) } -> List(Db.Pinned)
	registry_pins = |facts| pins_of(facts.host, facts.releases, Registry)

	## Slice 204b (R-CV6, R-IX4, Design Q222): the changes that two rows of one tag and one target make. The rows are those of the file (any order, all targets). Only a row is counted that
	## has `target == Nightlies.target(host)`, a tag of a compiler (`row_form`), an `asset_name` that is a safe path part, a size above 0 and a sha256 of 64 lower-case hex digits.
	## For each such row that is not the first of its tag and target (the first is the row with the smallest `log_index`): when its sha256 is not the one of the first row, one change `{ first, now }`.
	## `first` and `now` are the pins of the two rows (`tag`, `target`, `sha256`, source `Registry`). The changes are in the order of the later rows by `log_index`. A later row with the same sha256 gives none.
	## `list_registry!` adds these changes to `changed` and drops the release of each tag (`without_changed`): the later row is the mismatch of R-CV6 and the tag is no candidate (exit 16 where a command names it).
	row_changes : { host : Host, rows : List(RegistryToolchains.Row) } -> List(Facts.Change)
	row_changes = |facts| {
		want = Nightlies.target(facts.host)
		counted = facts.rows
			.keep_if(|row| row.target == want and row_form(row.tag) and Ident.safe_part(row.asset_name) and row.size > 0 and is_sha256(row.sha256))
			.sort_with(|a, b| compare_numbers([a.log_index], [b.log_index]))
		counted
			.fold(
				{ firsts: [], changes: [] },
				|acc, row| match acc.firsts.find_first(|o| o.tag == row.tag) {
					Err(_) => { firsts: acc.firsts.append(row), changes: acc.changes }
					Ok(first) => if (first.sha256 == row.sha256) acc else { firsts: acc.firsts, changes: acc.changes.append({ first: row_pin(first), now: row_pin(row) }) }
				},
			)
			.changes
	}

	## Slice 204: the registry source of the list, next to `list!` (the GitHub source). `origin` is the registry, `version` the `tln` version, `log` is `--snapshot log:N` (R-AP19). A command picks the source: slice 206.
	## The calls: those of `RegistryToolchains.list!`, then (rows to releases with `RegistryToolchains.visible` and `from_rows`) `Facts.pin_all!` with `registry_pins`: the `compat.db` calls follow the registry calls, for the visible rows only (Q4 of slice 204: a hidden row is not seen), also for a list from the file.
	## `releases`, `changed` and `dropped` are as in `list!` (R-CV6: a tag with a changed sha256 is no candidate, whatever the source of the first sha256 was). `source` is the one of `RegistryToolchains.list!`. The failure of `RegistryToolchains.list!` or of `pin_all!` is the failure.
	## Slice 269b (Q647, Q651 (D)): `tags` are the tags of all rows of the read, each target, before `visible` (the list of `Nightlies.named_source`).
	## Slice 269d1 (B11, Q670): `yanked` is the yank set of `RegistryToolchains.list!` (`[]` for a `Direct` list, `via`). `releases` keeps the yanked releases: a name can still take one; an automatic choice uses `not_yanked`.
	list_registry! : Fx, { roots : Roots, origin : Str, version : Str, offline : Bool, host : Host, log : Try(U64, [None]), source ?: Str } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), rows : List(RegistryToolchains.Row), tags : List(Str), yanked : List(Str) }, Fail)
	list_registry! = |fx, facts| {
		got = RegistryToolchains.list!(fx, { roots: facts.roots, origin: facts.origin, version: facts.version, offline: facts.offline, source: facts.?source ?? "" })?
		shown = RegistryToolchains.visible({ rows: got.rows, log: facts.log })
		found = Nightlies.from_rows({ host: facts.host, rows: shown })
		pinned = Facts.pin_all!(fx, { roots: facts.roots, listed: Nightlies.registry_pins({ host: facts.host, releases: found }) })?
		changed = pinned.concat(Nightlies.row_changes({ host: facts.host, rows: shown }))
		kept = Nightlies.without_changed({ releases: found, changed })
		Ok({ releases: kept, source: got.source, changed, dropped: found.keep_if(|release| !kept.any(|k| k.id == release.id)), rows: shown, tags: got.rows.map(|row| row.tag), yanked: got.yanked })
	}

	## Slice 206e2 (R-CV1, R-IX4, R-CV5): where a command reads its compiler list. `Direct`: the GitHub list (`list!`). `Registry`: the rows of a registry (`list_registry!`, `log` is `--snapshot log:N`).
	## `kept` is true when the command has read the registry list once already: the read uses only the kept file (`offline` true, no request), so the command sends one `GET /v1/toolchains` (R-IX4).
	Source : [Direct, Registry({ origin : Str, version : Str, log : Try(U64, [None]), kept : Bool, source : Str, first : Bool })]

	## Slice 240 (R-CH16, R-CV3): the source of the list of the channel `name`. A user channel is always `Direct`. The `nightly` channel keeps the source of the run.
	source_for : Nightlies.Source, Str -> Nightlies.Source
	source_for = |source, name| if (name == "nightly") source else Direct

	## Slice 206e2: the list of `source`: `list!` for `Direct`, `list_registry!` for `Registry` (offline when `kept`). The result and the failures are those of the function.
	## Slice 225 (R-RG9): `via` is the source that gave the list, for the `digest` of its rows (`digest_source`): `Direct` after a fall back.
	via : { releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release) }, Nightlies.Source, Try(Fallback.Fell, [None]) -> { releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), via : Nightlies.Source, rows : List(RegistryToolchains.Row), tags : List(Str), fell : Try(Fallback.Fell, [None]), yanked : List(Str) }
	via = |got, source, fell| { releases: got.releases, source: got.source, changed: got.changed, dropped: got.dropped, via: source, rows: [], tags: [], fell, yanked: [] }

	## Slice 240 (R-CH16): with `channel` the list is that of the user channel (`list_channel!` when `source_for` gives `Direct`, which it always does for a user channel).
	## Slice 269b (Q651 (D), RQ26): `fall` false: no fall back of R-RG9 (a list for a compiler download). Left out: true (a command that only reads the list keeps R-RG9).
	list_of! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host, source : Nightlies.Source, channel ?: { name : Str, source : Str, tag_prefix : Str }, fall ?: Bool } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), via : Nightlies.Source, rows : List(RegistryToolchains.Row), tags : List(Str), fell : Try(Fallback.Fell, [None]), yanked : List(Str) }, Fail)
	list_of! = |fx, facts| match facts.?channel {
		Ok(channel) => match Nightlies.source_for(facts.source, channel.name) {
			Direct => Nightlies.list_channel!(fx, { net: facts.net, roots: facts.roots, now: facts.now, offline: facts.offline, host: facts.host, channel })
			other => Nightlies.list_plain!(fx, { net: facts.net, roots: facts.roots, now: facts.now, offline: facts.offline, host: facts.host, source: other, fall: facts.?fall ?? Bool.True })
		}
		Err(_) => Nightlies.list_plain!(fx, { net: facts.net, roots: facts.roots, now: facts.now, offline: facts.offline, host: facts.host, source: facts.source, fall: facts.?fall ?? Bool.True })
	}

	list_plain! : Fx, { net : Net.Settings, roots : Roots, now : U64, offline : Bool, host : Host, source : Nightlies.Source, fall : Bool } => Try({ releases : List(Release), source : [Live, Cached(U64), Missing], changed : List(Facts.Change), dropped : List(Release), via : Nightlies.Source, rows : List(RegistryToolchains.Row), tags : List(Str), fell : Try(Fallback.Fell, [None]), yanked : List(Str) }, Fail)
	list_plain! = |fx, facts| match facts.source {
		Direct => Ok(Nightlies.via(Nightlies.list!(fx, { net: facts.net, roots: facts.roots, now: facts.now, offline: facts.offline, host: facts.host })?, Direct, Err(None)))
		Registry(r) => match Nightlies.list_registry!(fx, { roots: facts.roots, origin: r.origin, version: r.version, offline: facts.offline or r.kept, host: facts.host, log: r.log, source: r.source }) {
			Ok(listed) => Ok({ ..Nightlies.via({ releases: listed.releases, source: listed.source, changed: listed.changed, dropped: listed.dropped }, facts.source, Err(None)), rows: listed.rows, tags: listed.tags, yanked: listed.yanked })
			Err(fail) => {
				# R-RG9 (Design Q601): the first request of a run gives no answer from the built-in default: the list is the GitHub list. `log:N` needs the registry (`Fallback.decide!`).
				# Slice 269b (Q651 (D)): never for a compiler download (`fall` false): the failure of the read (exit 15).
				if (!r.first or !facts.fall) return Err(fail)
				fell = Fallback.decide!(fx, fail, { origin: r.origin, log: r.log })?
				Ok(Nightlies.via(Nightlies.list!(fx, { net: facts.net, roots: facts.roots, now: facts.now, offline: facts.offline, host: facts.host })?, Direct, Ok(fell)))
			}
		}
	}

	## R-CV5 (slice 206e2): the `sha256_source` of a compiler of the list of `source`: `GithubDigest` for `Direct`, `Registry` for a registry row.
	digest_source : Nightlies.Source -> Db.Source
	digest_source = |source| match source {
		Direct => GithubDigest
		Registry(_) => Registry
	}
}

# The pin rows of a list: one for each release with an asset and a sha256, with the source of the list.
pins_of : Host, List(Release), Db.Source -> List(Db.Pinned)
pins_of = |host, list, source| list.keep_oks(
	|release| match release.asset {
		Ok(asset) => match asset.sha256 {
			Ok(sha256) => Ok({ tag: release.id, target: Nightlies.target(host), sha256, source })
			Err(_) => Err(NoRow)
		}
		Err(_) => Err(NoRow)
	},
)

# R-CV2, R-CV3, R-AP50: the release of one registry row. A row has `size` (0 is no asset, R-AP80) and no URL: the URL is the GitHub download of the tag (Q1 of slice 204).
row_release : RegistryToolchains.Row -> Release
row_release = |row| {
	sha = if (is_sha256(row.sha256)) Ok(row.sha256) else Err(None)
	# Slice 269d1 (B2, R-AP80, mutant M4): the repo follows from the tag form: `roc-lang/roc` for a release.
	url = "https://github.com/${Nightlies.repo_of(row.tag) ?? "roc-lang/nightlies"}/releases/download/${row.tag}/${row.asset_name}"
	# Slice 277, row A5 (R-CV2): a twin takes only a `-safe` asset, and a plain id never takes one, as in `read_asset`.
	safe_name = row.asset_name.ends_with("-safe.tar.gz") or row.asset_name.ends_with("-safe.zip")
	asset = if (safe_name == is_twin(row.tag) and Ident.safe_part(row.asset_name) and row.size > 0) Ok({ name: row.asset_name, url, size: row.size, sha256: sha }) else Err(NoAsset)
	{ id: row.tag, published_at: row.published_at // 1000, asset }
}

# Slice 269d1 (B1, R-CV1, Q269d1-1 (a)): the tag forms of a registry row that are compilers: a nightly in either tag form, its `-safe` twin (slice 277, row A5), or a release `X.Y.Z` inside the limits of D-ID.
row_form : Str -> Bool
row_form = |tag| Nightlies.parts(tag).is_ok() or is_twin(tag) or (PinOrder.is_release(tag) and !PinOrder.over_limit(tag))

# Slice 277a (R-CV1, Q277-15): a nightly tag and `-safe`.
is_twin : Str -> Bool
is_twin = |tag| match PinOrder.plain_of(tag) {
	Ok(plain) => Nightlies.parts(plain).is_ok()
	Err(NotTwin) => Bool.False
}

# The pin of a registry row (R-CV6).
row_pin : RegistryToolchains.Row -> Db.Pinned
row_pin = |row| { tag: row.tag, target: row.target, sha256: row.sha256, source: Registry }

# One row for each tag: the row with the smaller `log_index` stays, wherever it is in the list. The place of a tag in `acc` stays.
keep_first : List(RegistryToolchains.Row), RegistryToolchains.Row -> List(RegistryToolchains.Row)
keep_first = |acc, row| match acc.find_first_index(|o| o.tag == row.tag) {
	Err(_) => acc.append(row)
	Ok(i) => match acc.get(i) {
		Ok(old) if row.log_index < old.log_index => acc.set(i, row) ?? acc
		_ => acc
	}
}

# 64 lower-case hex digits.
is_sha256 : Str -> Bool
is_sha256 = |text| text.count_utf8_bytes() == 64 and text.to_utf8().all(|b| (b >= '0' and b <= '9') or (b >= 'a' and b <= 'f'))

# The source that was recorded for an id, if any.
# Slice 277b2 (Q277-12 (a), Q277b2-2 (a)): the time that the age gate and the snapshot read for `r`: the time of the plain row for a twin (the same nightly in either tag form), else the own time. The list has no plain row: the own time.
gate_time : List(Nightlies.Release), Nightlies.Release -> U64
gate_time = |list, r| match PinOrder.plain_of(r.id) {
	Ok(plain) => match list.find_first(|one| one.id == plain or Nightlies.same_nightly(one.id, plain)) {
		Ok(found) => found.published_at
		Err(_) => r.published_at
	}
	Err(NotTwin) => r.published_at
}

note_of : List({ id : Str, source : Str }), Str -> Try(Str, [None])
note_of = |recorded, id| match recorded.find_first(|r| r.id == id) {
	Ok(r) => Ok(r.source)
	Err(_) => Err(None)
}

# R-NS1: the date of the tag, then `published_at`.
sort_key : Nightlies.Release -> List(U64)
sort_key = |r| match Channel.parse_id(PinOrder.plain_of(r.id) ?? r.id) {
	Ok(p) => [p.year, p.month, p.day, r.published_at]
	Err(NotChannelId) => [0, 0, 0, r.published_at]
}

compare_numbers : List(U64), List(U64) -> [Before, Same, After]
compare_numbers = |a, b| match (a, b) {
	([x, .. as xs], [y, .. as ys]) => if (x < y) Before else if (x > y) After else compare_numbers(xs, ys)
	_ => Same
}

field : List((Str, JsonDoc)), Str -> Try(JsonDoc, [NotFound])
field = |pairs, key| match pairs.find_first(|(k, _)| k == key) {
	Ok((_, value)) => Ok(value)
	Err(NotFound) => Err(NotFound)
}

is_true : List((Str, JsonDoc)), Str -> Bool
is_true = |pairs, key| match field(pairs, key) {
	Ok(Flag(b)) => b
	_ => Bool.False
}

text_field : List((Str, JsonDoc)), Str -> Str
text_field = |pairs, key| match field(pairs, key) {
	Ok(Text(t)) => t
	_ => ""
}

# One release of a page: the new list, or `Bad` for the cases of `BadPage`.
read_release : Nightlies.Host, { name : Str, source : Str, tag_prefix : Str, .. }, List(Nightlies.Release), JsonDoc -> Try(List(Nightlies.Release), [Bad])
read_release = |host, channel, found, doc| match doc {
	Obj(pairs) => {
		tag = match field(pairs, "tag_name") {
			Ok(Text(t)) => t
			_ => return Err(Bad)
		}
		# Slice 277a (A4, U3): a `-safe` tag of the `nightly` channel is the row of the twin id (the tag text).
		twin = channel.name == "nightly" and is_twin(tag)
		id = if (twin) Ok(tag) else Nightlies.id_of({ name: channel.name, tag_prefix: channel.tag_prefix, tag })
		if is_true(pairs, "draft") or is_true(pairs, "prerelease") or id.is_err() {
			Ok(found)
		} else {
			from = Channel.repo_of(channel.source)
			time = match field(pairs, "published_at") {
				Ok(Text(t)) => t
				_ => return Err(Bad)
			}
			(read_time, asset) = match from.host.kind {
				Github => (Clock.parse_utc(time), asset_of(host, channel.tag_prefix, twin, pairs))
				Forgejo | Gitlab | Sourcehut | Git => (Clock.parse_offset(time), host_asset(host, channel.tag_prefix, from, pairs))
			}
			published_at = read_time.map_err(|BadTime| Bad)?
			Ok(found.append({ id: id ?? tag, published_at, asset }))
		}
	}
	_ => Err(Bad)
}

# R-CV2: the one asset of the host, or the reason that there is none.
asset_of : Nightlies.Host, Str, Bool, List((Str, JsonDoc)) -> Try(Nightlies.Asset, [NoAsset, Several(U64)])
asset_of = |host, tag_prefix, twin, pairs| {
	prefix = Nightlies.asset_prefix({ tag_prefix, host })
	extension = match host {
		WindowsX64 | WindowsArm64 => ".zip"
		_ => ".tar.gz"
	}
	found = match field(pairs, "assets") {
		Ok(Arr(items)) => items.keep_oks(|item| read_asset(prefix, extension, twin, item))
		_ => []
	}
	match found {
		[one] => Ok(one)
		[] => Err(NoAsset)
		many => Err(Several(many.len()))
	}
}

# Slice 353i (R-CH19): `asset_of` for a Forgejo host. Only the attachments of the repository count, and the sha256 is in the file `<name>.sha256` of the release.
host_asset : Nightlies.Host, Str, { host : CodeHost, owner : Str, repo : Str }, List((Str, JsonDoc)) -> Try(Nightlies.Asset, [NoAsset, Several(U64)])
host_asset = |host, tag_prefix, from, pairs| {
	own = match field(pairs, "assets") {
		Ok(Arr(items)) => items.keep_oks(|item| own_file(from, item))
		_ => []
	}
	asset = asset_of(host, tag_prefix, Bool.False, [("assets", Arr(own.map(|file| file.item)))])?
	sha256 = match own.find_first(|file| file.name == "${asset.name}.sha256") {
		Ok(file) => Err(File({ url: file.url, size: file.size }))
		Err(NotFound) => Err(None)
	}
	Ok({ ..asset, sha256 })
}

# Slice 353i (R-CH19): an item of `assets` that is a file of the repository on its host: an attachment, with the name at the end of its URL. A link to another place is `NotOwn`.
own_file : { host : CodeHost, owner : Str, repo : Str }, JsonDoc -> Try({ name : Str, url : Str, size : U64, item : JsonDoc }, [NotOwn])
own_file = |from, item| match item {
	Obj(pairs) => {
		name = text_field(pairs, "name")
		url = text_field(pairs, "browser_download_url")
		here = match CodeHost.of_url(url) {
			Ok(got) => got.host == from.host and got.repo.caseless_ascii_equals("${from.owner}/${from.repo}")
			Err(NoHost) => Bool.False
		}
		if text_field(pairs, "type") == "attachment" and here and url.split_on("/").last() == Ok(name) {
			Ok({ name, url, size: size_of(pairs), item })
		} else {
			Err(NotOwn)
		}
	}
	_ => Err(NotOwn)
}

# The `size` of an asset. No number, or a negative one: 0.
size_of : List((Str, JsonDoc)) -> U64
size_of = |pairs| match field(pairs, "size") {
	Ok(Num(n)) => if (n >= 0) n.to_u64_wrap() else 0
	_ => 0
}

read_asset : Str, Str, Bool, JsonDoc -> Try(Nightlies.Asset, [NotAsset])
read_asset = |prefix, extension, twin, doc| match doc {
	Obj(pairs) => {
		name = text_field(pairs, "name")
		# Slice 269a4 (D11, F19): a `-safe` asset is never the asset of a plain id. Slice 277a (R-CV2): a twin takes only a `-safe` asset.
		safe_name = name.ends_with("-safe${extension}")
		if name.starts_with(prefix) and name.ends_with(extension) and safe_name == twin and Ident.safe_part(name) {
			Ok({ name, url: text_field(pairs, "browser_download_url"), size: size_of(pairs), sha256: sha256_of(text_field(pairs, "digest")) })
		} else {
			Err(NotAsset)
		}
	}
	_ => Err(NotAsset)
}

# R-CV3: `sha256:` and 64 lower case hex digits give the digits.
sha256_of : Str -> Try(Str, [None])
sha256_of = |digest| {
	hex = digest.drop_prefix("sha256:")
	is_hex = |b| (b >= '0' and b <= '9') or (b >= 'a' and b <= 'f')
	if (digest.starts_with("sha256:") and hex.count_utf8_bytes() == 64 and hex.to_utf8().all(is_hex)) Ok(hex) else Err(None)
}

# R-SL7: the id `n` places from `base` in `auto`. Slice 269c1 (Q648, B4): only the ids of the line of `base` count, so a step never goes into the other line.
step_from : List(Str), Try(Str, [None]), I64 -> Try(Str, Nightlies.PickError)
step_from = |all, base, n| match base {
	Err(None) => Err(NoBase)
	Ok(b) => {
		auto = all.keep_if(|id| PinOrder.line(id) == PinOrder.line(b))
		match auto.find_first_index(|id| id == b or Nightlies.same_nightly(id, b)) {
			Err(NotFound) => Err(BaseNotListed(b))
			Ok(i) => {
				from = auto.get(i) ?? b
				target = i.to_i64_wrap() + n
				if target < 0 {
					Err(OutOfRange({ base: from, step: n }))
				} else {
					match auto.get(target.to_u64_wrap()) {
						Ok(id) => Ok(id)
						Err(_) => Err(OutOfRange({ base: from, step: n }))
					}
				}
			}
		}
	}
}

# Slice 269a5 (Q650 D6, R-SC10, B11): is `text` a prefix of `id`? A text that parses as a full version is never a prefix. A shorter version text (`0.1`, `1`) matches only at a `.` (`0.1` is `0.1.x`, not `0.10.x`).
# Any other text is a prefix in byte order.
prefix_of : Str, Str -> Bool
prefix_of = |text, id| {
	numbers = text.split_on(".")
	short = numbers.len() <= 2 and numbers.all(|n| !n.is_empty() and n.to_utf8().all(|b| b >= '0' and b <= '9'))
	if Semver.parse(text).is_ok() {
		Bool.False
	} else if short {
		id.starts_with("${text}.")
	} else {
		id.starts_with(text)
	}
}

# R-SC10, R-SC13: a full id, the same nightly in the other tag form, or a prefix. The exact id wins over a longer id.
by_name : List(Str), Str -> Try(Str, Nightlies.PickError)
by_name = |named, text| {
	if text.is_empty() {
		Err(NoMatch(text))
	} else if named.contains(text) {
		Ok(text)
	} else {
		match named.find_first(|id| Nightlies.same_nightly(id, text)) {
			Ok(id) => Ok(id)
			# Slice 277a (Q277-10 (a)): a prefix matches plain ids only. A twin needs its full id.
			Err(NotFound) => match named.keep_if(|id| PinOrder.plain_of(id).is_err() and prefix_of(text, id)) {
				[] => Err(NoMatch(text))
				[one] => Ok(one)
				ids => Err(Ambiguous({ text, ids }))
			}
		}
	}
}

# Slice 269b1 (B1): one entry of a page of `roc-lang/roc`: a release of the line, or `Skip` for every other entry (never a bad page, M9).
read_stable : Nightlies.Host, JsonDoc -> Try(Nightlies.Release, [Skip])
read_stable = |host, doc| match doc {
	Obj(pairs) => {
		tag = text_field(pairs, "tag_name")
		if is_true(pairs, "draft") or is_true(pairs, "prerelease") or !PinOrder.is_release(tag) {
			Err(Skip)
		} else {
			published_at = match field(pairs, "published_at") {
				Ok(Text(t)) => Clock.parse_utc(t).map_err(|_| Skip)?
				_ => return Err(Skip)
			}
			Ok({ id: tag, published_at, asset: equal_asset(host, tag, pairs) })
		}
	}
	_ => Err(Skip)
}

# Slice 269b1 (D-ASSET, R-CV2): the one asset whose name is equal to `roc-<target>-<tag>.tar.gz` (`.zip` on Windows). Never a prefix (mutant M1).
equal_asset : Nightlies.Host, Str, List((Str, JsonDoc)) -> Try(Nightlies.Asset, [NoAsset, Several(U64)])
equal_asset = |host, tag, pairs| {
	extension = match host {
		WindowsX64 | WindowsArm64 => ".zip"
		_ => ".tar.gz"
	}
	want = "roc-${Nightlies.target(host)}-${tag}${extension}"
	found = match field(pairs, "assets") {
		Ok(Arr(items)) => items.keep_oks(
			|item| match item {
				Obj(ps) if text_field(ps, "name") == want => read_asset(want, extension, Bool.False, item)
				_ => Err(NotAsset)
			},
		)
		_ => []
	}
	match found {
		[one] => Ok(one)
		[] => Err(NoAsset)
		many => Err(Several(many.len()))
	}
}
