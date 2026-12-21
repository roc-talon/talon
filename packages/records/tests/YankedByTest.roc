import records.Release

YankedByTest :: [].{}

# W0 tests of the wire member `yanked_by` of a release (slice 333, Design Q738, R-AP49, R-RE10, R-AP44, R-AP51). The JSON is written with ' in place of ", so the text stays readable.
# The member is optional: a missing member and `null` both read as "not known" (`Err(MissingField)` on the optional field `yanked_by` of `Release.Row`).

js : Str -> Str
js = |text| text.replace_each("'", "\"")

# A yanked release without the member, as an old Worker writes it. `tail` is the text that follows `yanked_by`, with its own comma.
base : Str -> Str
base = |tail| js("{'log_index':7,'hash':'H1','group':'github.com/o/r/releases/download/{v}/','series':'4','version':'4.2.0','url':'https://github.com/o/r/releases/download/4.2.0/H1.tar.zst','tag':'4.2.0','roc_version':null,'repo':'o/r','published_at':1760000000000,'yanked':true,'yank_reason':'renamed','withdrawn':null,'provenance':['ingest']${tail}}")

by_of : Str -> Try(Str, [MissingField, BadJson(Str)])
by_of = |text| match Release.decode(text) {
	Ok(row) => row.?yanked_by.map_err(|_| MissingField)
	Err(e) => Err(e)
}

# R-AP49, R-RE10: `operator` and `author` are read from the member.
expect by_of(base(js(",'yanked_by':'operator'"))) == Ok("operator")
expect by_of(base(js(",'yanked_by':'author'"))) == Ok("author")

# R-AP49: a missing member is "not known" (an old Worker). It is never `BadJson`.
expect by_of(base("")) == Err(MissingField)

# R-AP49: `null` (a release that is not yanked) is the same as missing for a reader.
expect by_of(base(js(",'yanked_by':null"))) == Err(MissingField)

# R-AP44: a value that the reader does not know is kept as it is (the site then does not retire the release, S-111).
expect by_of(base(js(",'yanked_by':'moderator'"))) == Ok("moderator")

# R-AP49, R-AP51: a release row with `yanked_by` is written with the member, and it reads back the same.
expect {
	row = Release.decode(base(js(",'yanked_by':'operator'")))
	match row {
		Ok(r) => Release.encode(r).contains("\"yanked_by\":\"operator\"") and Release.decode(Release.encode(r)) == Ok(r)
		Err(_) => Bool.False
	}
}

# R-AP49: the other members do not change (`yank_reason` stays with `yanked_by`).
expect match Release.decode(base(js(",'yanked_by':'operator'"))) {
	Ok(r) => r.yanked and r.yank_reason == Ok("renamed") and r.log_index == 7
	Err(_) => Bool.False
}
