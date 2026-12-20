import lib.Ingest
import semver.Semver

SpellingTest :: [].{}

# W0 tests of the spelling of `owner/repo` (slice 316, docs/slices/316-github-spelling.md, rules G1, G2, G4, G5; Design Q726): `Ingest.respelled`, `Ingest.same_group` and `Ingest.placed`.

h1 = "4vJ9JU1bJJE96FWSJKvHsmmFADCg4gpZQff4P3bkLKi"

group = |name, rest| "github.com/${name}/releases/download/${rest}"

# The url, the owner, the repo and the group of the target of `name` (a request), after `respelled` with `full_name`. The other fields must not change.
after = |name, tag, file, full_name| {
	url = "https://github.com/${name}/releases/download/${tag}/${file}.tar.zst"
	match Ingest.parse_url(url) {
		Ok(t) => {
			r = Ingest.respelled(t, full_name)
			kept = r.name == t.name and r.tag == t.tag and r.hash == t.hash and r.version == t.version and r.column == t.column
			if (kept) Ok({ url: r.url, owner: r.owner, repo: r.repo, form: r.form }) else Err(Changed)
		}
		Err(_) => Err(BadUrl)
	}
}

# G1: the request in lower case gets the spelling of GitHub in the url, the owner, the repository and the group.
expect after("acme/roc-thing", "v1.2.0", h1, "Acme/Roc-Thing") == Ok({ url: "https://github.com/Acme/Roc-Thing/releases/download/v1.2.0/${h1}.tar.zst", owner: "Acme", repo: "Roc-Thing", form: group("Acme/Roc-Thing", "v{v}/") })

# G1: the reverse: GitHub has the lower case. And a mixed case on the 2 sides.
expect after("Acme/Roc-Thing", "1.2.0", h1, "acme/roc-thing") == Ok({ url: "https://github.com/acme/roc-thing/releases/download/1.2.0/${h1}.tar.zst", owner: "acme", repo: "roc-thing", form: group("acme/roc-thing", "{v}/") })
expect after("ACME/roc-Thing", "1.2.0", h1, "Acme/Roc-thing") == Ok({ url: "https://github.com/Acme/Roc-thing/releases/download/1.2.0/${h1}.tar.zst", owner: "Acme", repo: "Roc-thing", form: group("Acme/Roc-thing", "{v}/") })

# G4: the tag and the file prefix keep their case, also when they have the text of the owner and of the repository.
expect after("acme/lib", "Acme-Lib-1.2.0", "acme-LIB-${h1}", "ACME/Lib") == Ok({ url: "https://github.com/ACME/Lib/releases/download/Acme-Lib-1.2.0/acme-LIB-${h1}.tar.zst", owner: "ACME", repo: "Lib", form: group("ACME/Lib", "Acme-Lib-{v}/acme-LIB-") })

# G4, slice 274: a pre-release is in the version, not in the group. The respelled group has no pre-release.
expect after("acme/lib", "V3.0.0-RC1", h1, "Acme/Lib") == Ok({ url: "https://github.com/Acme/Lib/releases/download/V3.0.0-RC1/${h1}.tar.zst", owner: "Acme", repo: "Lib", form: group("Acme/Lib", "V{v}/") })

# G1: the same spelling changes nothing.
expect after("Acme/Lib", "1.0.0", h1, "Acme/Lib") == Ok({ url: "https://github.com/Acme/Lib/releases/download/1.0.0/${h1}.tar.zst", owner: "Acme", repo: "Lib", form: group("Acme/Lib", "{v}/") })

# Only the letter case can change: another repository, another owner, a name with more or fewer parts, and a text that is no name do not change the target. (A repository that moved is in the next test.)
expect {
	same = Ok({ url: "https://github.com/acme/lib/releases/download/1.0.0/${h1}.tar.zst", owner: "acme", repo: "lib", form: group("acme/lib", "{v}/") })
	["Acme/Lib2", "Other/Lib", "Acme-Lib", "Acme/Lib/x", "/Lib", "", "Acme/"].all(|name| after("acme/lib", "1.0.0", h1, name) == same)
}

# G1 (3): a repository that moved (GitHub answers with another name): the spelling of the request stays, also when it has upper case.
expect after("ACME/Old", "1.0.0", h1, "acme/new") == Ok({ url: "https://github.com/ACME/Old/releases/download/1.0.0/${h1}.tar.zst", owner: "ACME", repo: "Old", form: group("ACME/Old", "{v}/") })

# The version of the target stays (the column is the key of the label, R-IK5).
expect {
	match Ingest.parse_url("https://github.com/acme/lib/releases/download/1.2.0/${h1}.tar.zst") {
		Ok(t) => {
			r = Ingest.respelled(t, "Acme/Lib")
			r.version == Semver.new(1, 2, 0) and r.column == { version: "-9223090553288065025", version_text: "" } and r.name == "acme/lib" and r.owner == "Acme"
		}
		Err(_) => Bool.False
	}
}

# G5: the same group in another case of the owner and of the repository, each way.
expect {
	a = group("acme/roc-thing", "v{v}/")
	["Acme/Roc-Thing", "ACME/ROC-THING", "acme/roc-thing", "acme/Roc-thing"].all(|name| Ingest.same_group(a, group(name, "v{v}/")) and Ingest.same_group(group(name, "v{v}/"), a))
}

# G4: another case of the tag form or of the file prefix is another group.
expect Ingest.same_group(group("acme/lib", "V{v}/"), group("Acme/Lib", "v{v}/")) == Bool.False
expect Ingest.same_group(group("acme/lib", "{v}/Engine-"), group("Acme/Lib", "{v}/engine-")) == Bool.False
expect Ingest.same_group(group("acme/lib", "V{v}/Engine-"), group("Acme/Lib", "V{v}/Engine-"))

# Another repository, another tag form, or a file prefix on one side only: not the same group.
expect {
	a = group("acme/lib", "{v}/")
	[group("acme/lib2", "{v}/"), group("acme2/lib", "{v}/"), group("acme/lib", "v{v}/"), group("acme/lib", "{v}/engine-"), ""].all(|b| Ingest.same_group(a, b) == Bool.False)
}

# ---- G2, G5: `Ingest.placed` ----

v120 = "-9223090553288065025"

v110 = "-9223090557583032321"

# A row of the pre-read: the log index, the repository name of the group, the text after `download/`, the version column, the version text.
row : U64, Str, Str, Str, Str -> Ingest.LabelRow
row = |log_index, name, rest, version, version_text| {
	release: {
		log_index,
		hash: [],
		form: group(name, rest),
		version,
		version_text,
		url: "",
		tag: Err(Missing),
		roc_version: Err(Missing),
		repo: Ok(name.with_ascii_lowercased()),
		published_at: 0,
		yanked: Bool.False,
		withdrawn: Err(Missing),
		vias: Err(Missing),
		kind: Err(Missing),
	},
	has_ingest: Bool.False,
	is_app: Bool.False,
}

# The group and the url of the placed target, the log indexes of its rows, and `known`, for a request of `name` with the tag and the file.
place = |name, tag, file, rows| match Ingest.parse_url("https://github.com/${name}/releases/download/${tag}/${file}.tar.zst") {
	Ok(t) => {
		p = Ingest.placed(t, rows)
		Ok({ form: p.target.form, url: p.target.url, rows: p.rows.map(|r| r.release.log_index), known: p.known })
	}
	Err(_) => Err(BadUrl)
}

at = |name, tag| "https://github.com/${name}/releases/download/${tag}/${h1}.tar.zst"

# G1: the index has no release of the repository: the target stays, and GitHub decides.
expect place("acme/lib", "1.2.0", h1, []) == Ok({ form: group("acme/lib", "{v}/"), url: at("acme/lib", "1.2.0"), rows: [], known: Bool.False })

# G5: the label is in the index in another case: its row, and its spelling.
expect place("acme/lib", "1.2.0", h1, [row(4, "Acme/Lib", "{v}/", v120, "")]) == Ok({ form: group("Acme/Lib", "{v}/"), url: at("Acme/Lib", "1.2.0"), rows: [4], known: Bool.True })

# G2: a new version after a rename of the letter case: no row of the label, and the spelling of the oldest release, not the one of the request.
expect place("Acme/Lib", "1.2.0", h1, [row(4, "acme/lib", "{v}/", v110, "")]) == Ok({ form: group("acme/lib", "{v}/"), url: at("acme/lib", "1.2.0"), rows: [], known: Bool.True })

# G2: the smallest log index decides, in each order of the rows.
expect {
	a = row(9, "Acme/Lib", "v{v}/", v120, "")
	b = row(3, "ACME/lib", "{v}/", v110, "")
	want = Ok({ form: group("ACME/lib", "{v}/"), url: at("ACME/lib", "1.2.0"), rows: [], known: Bool.True })
	place("acme/lib", "1.2.0", h1, [a, b]) == want and place("acme/lib", "1.2.0", h1, [b, a]) == want
}

# G5: the row of the label comes before the oldest release, in each order. The oldest release is not in the rows of the label.
expect {
	a = row(9, "acme/lib", "{v}/", v120, "")
	b = row(3, "acme/lib", "{v}/", v110, "")
	want = Ok({ form: group("acme/lib", "{v}/"), url: at("acme/lib", "1.2.0"), rows: [9], known: Bool.True })
	place("ACME/LIB", "1.2.0", h1, [a, b]) == want and place("ACME/LIB", "1.2.0", h1, [b, a]) == want
}

# G4: another tag form or another file prefix of the same version is another label. The spelling comes from the index, and the tag form and the prefix from the request.
expect place("ACME/LIB", "V1.2.0", "Engine-${h1}", [row(3, "Acme/Lib", "v{v}/", v120, ""), row(5, "Acme/Lib", "V{v}/engine-", v120, "")]) == Ok({ form: group("Acme/Lib", "V{v}/Engine-"), url: "https://github.com/Acme/Lib/releases/download/V1.2.0/Engine-${h1}.tar.zst", rows: [], known: Bool.True })

# G5, 314c1 N6: a URL with no file prefix has 2 labels. The rows of both come, in another case, the plain label first, in each order. A row with the prefix of another name is no row of the label.
expect {
	plain = row(7, "Acme/Roc-Joy", "{v}/", v120, "")
	derived = row(5, "Acme/Roc-Joy", "{v}/joy-", v120, "")
	other = row(2, "Acme/Roc-Joy", "{v}/engine-", v120, "")
	want = Ok({ form: group("Acme/Roc-Joy", "{v}/"), url: at("Acme/Roc-Joy", "1.2.0"), rows: [7, 5], known: Bool.True })
	place("acme/roc-joy", "1.2.0", h1, [plain, derived, other]) == want and place("ACME/ROC-JOY", "1.2.0", h1, [other, derived, plain]) == want
}

# R-IK5: the version text is in the label: a row with another version text is not the row of the label.
expect place("acme/lib", "1.2.0", h1, [row(3, "Acme/Lib", "{v}/", v120, "1.2.0-rc1")]) == Ok({ form: group("Acme/Lib", "{v}/"), url: at("Acme/Lib", "1.2.0"), rows: [], known: Bool.True })

# G2: 2 ingests of a new repository at the same time, with 2 spellings: after the read of GitHub the 2 targets are the same record, so the write batches have the same label.
expect {
	want = Ok({ form: group("Acme/Lib", "{v}/"), url: at("Acme/Lib", "1.2.0"), owner: "Acme", repo: "Lib" })
	spelled = |name| match Ingest.parse_url(at(name, "1.2.0")) {
		Ok(t) => {
			r = Ingest.respelled(Ingest.placed(t, []).target, "Acme/Lib")
			Ok({ form: r.form, url: r.url, owner: r.owner, repo: r.repo })
		}
		Err(_) => Err(BadUrl)
	}
	spelled("acme/lib") == want and spelled("ACME/LIB") == want and spelled("Acme/Lib") == want
}
