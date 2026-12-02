# Fix sketch of slice 273b (a check that the tests can be met, NOT product code). Usage: python3 mirror-fix.py <mirror dir> (a copy of worker/ lib, tests; packages/records beside it).
import sys
M=sys.argv[1]+'/worker/'
def sub(p,a,b):
    s=open(M+p).read(); assert s.count(a)==1,(p,a[:60],s.count(a)); open(M+p,'w').write(s.replace(a,b))
I='lib/Ingest.roc'
sub(I,'				hash = file.drop_suffix(".tar.zst")\n','				hash = match PackageUrl.parse(url) {\n					Ok(p0) => p0.hash()\n					Err(_) => file.drop_suffix(".tar.zst")\n				}\n')
sub(I,'	is_package_asset = |name| name.ends_with(".tar.zst") and hash_bytes(name.drop_suffix(".tar.zst")).is_ok()','''	is_package_asset = |name| match PackageUrl.parse("https://h/1.0.0/${name}") {
		Ok(p0) => name.to_utf8().all(plain_byte) and hash_bytes(p0.hash()).is_ok()
		Err(_) => Bool.False
	}

	plain_byte : U8 -> Bool
	plain_byte = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9') or "-._~!$&'()*+,;=:@".to_utf8().contains(b)''')
sub(I,'''		found = release.assets.keep_if(is_package_asset)
		if release.draft {''','''		mine_file = target.url.split_on("/").last() ?? ""
		found = release.assets.keep_if(|n| is_package_asset(n) and prefix_of(n) == prefix_of(mine_file))
		if release.draft {''')
sub(I,'				[one] if one != "${target.hash}.tar.zst" => Err(other_asset(target.tag, one))','				[one] if one != mine_file => Err(other_asset(target.tag, one))')
sub(I,'Err(no_package_asset(target.tag, ""))','Err(no_package_asset(target.tag, prefix_of(mine_file)))')
sub(I,'Err(many_package_assets(target.tag, "", found.len()))','Err(many_package_assets(target.tag, prefix_of(mine_file), found.len()))')
sub(I,'no_package_asset = |tag, _prefix| Problem.new(NotACandidate, "the release ${tag} has no package asset <hash>.tar.zst")','no_package_asset = |tag, prefix| Problem.new(NotACandidate, "the release ${tag} has no package asset ${prefix}<hash>.tar.zst")')
sub(I,'many_package_assets = |tag, _prefix, n| Problem.new(NotACandidate, "the release ${tag} has ${n.to_str()} package assets <hash>.tar.zst, not 1")','many_package_assets = |tag, prefix, n| Problem.new(NotACandidate, "the release ${tag} has ${n.to_str()} package assets ${prefix}<hash>.tar.zst, not 1")')
sub(I,'	package_assets = |_names| crash "todo"','''	package_assets = |names| {
		pk = names.keep_if(is_package_asset)
		prefixes = pk.map(prefix_of)
		many = prefixes.fold([], |acc, pre| if (prefixes.keep_if(|q| q == pre).len() > 1 and !acc.contains(pre)) acc.append(pre) else acc)
		{ chosen: pk.keep_if(|n| !many.contains(prefix_of(n))), many }
	}

	prefix_of : Str -> Str
	prefix_of = |name| match PackageUrl.parse("https://h/1.0.0/${name}") {
		Ok(p0) => p0.prefix()
		Err(_) => ""
	}''')
sub(I,'	many_warning = |_input| crash "todo"','''	many_warning = |input| {
		pk = input.assets.keep_if(is_package_asset)
		prefixes = pk.map(prefix_of)
		many = package_assets(input.assets).many
		if many.is_empty() {
			Err(None)
		} else {
			parts = many.map(|pre| "no candidate for ${if (pre == "") "no prefix" else "the prefix ${pre}"} (${prefixes.keep_if(|q| q == pre).len().to_str()} package assets)")
			Ok("${input.full_name} ${input.tag}: ${Str.join_with(parts, ", ")}")
		}
	}''')
W='lib/Webhook.roc'
sub(W,'''		found = release.assets.keep_if(Ingest.is_package_asset)
		if release.draft or release.prerelease {''','''		pa = Ingest.package_assets(release.assets)
		found = pa.chosen.map(|n| "https://github.com/${input.full_name}/releases/download/${input.read.tag}/${n}")
		if release.draft or release.prerelease {''')
sub(W,'''			match found {
				[] => NoAsset
				[one] => Index("https://github.com/${input.full_name}/releases/download/${input.read.tag}/${one}")
				_ => TooMany
			}''','''			match (found, pa.many) {
				([], []) => NoAsset
				([], _) => TooMany
				([one], _) => Index(one)
				_ => IndexMany(found)
			}''')
sub(W,'	package_messages = |_input| crash "todo"','''	package_messages = |input| if (input.urls.len() < 2) [] else input.urls.map(|u| { action: input.action, installation_id: input.installation_id, repository_id: input.repository_id, release_id: input.release_id, asset: u.split_on("/").last() ?? "" })

	recorded : Webhook.Indexed -> Str
	recorded = |row| "${row.form.split_on("/").last() ?? ""}${row.hash}.tar.zst"''')
sub(W,'			there = assets.contains("${row.hash}.tar.zst")','			there = assets.contains(recorded(row))')
R='lib/Reconcile.roc'
s=open(M+R).read()
import re
# claim SQL: add grp and form
assert s.count("l.hash AS hash, COALESCE(r.withdrawn, '') AS withdrawn")==1
s=s.replace("l.hash AS hash, COALESCE(r.withdrawn, '') AS withdrawn","l.hash AS hash, l.grp AS form, COALESCE(r.withdrawn, '') AS withdrawn")
assert s.count("'hash', x.hash, 'withdrawn'")==1
s=s.replace("'hash', x.hash, 'withdrawn'","'hash', x.hash, 'form', x.form, 'withdrawn'")
s=s.replace('ClaimRow : { log_index : U64, tag : Str, version_text : Str, hash : Str, withdrawn : Str }','ClaimRow : { log_index : U64, tag : Str, version_text : Str, hash : Str, form : Str, withdrawn : Str }')
s=s.replace('hash: r.hash, form: "", withdrawn:','hash: r.hash, form: r.form, withdrawn:')
open(M+R,'w').write(s)
sub(R,'''				state = state_of(input.list.find_first(|item| item.tag == r.tag))
				match (state, r.withdrawn) {
					(Final({ assets, candidate }), Ok("repo-missing")) => if (candidate and assets.contains("${r.hash}.tar.zst")) [{ log_index: r.log_index, to: Err(Clear) }] else []
					_ => Webhook.row_changes({ state, rows: [{ log_index: r.log_index, hash: r.hash, form: r.form, withdrawn: r.withdrawn }] })''','''				rec = "${r.form.split_on("/").last() ?? ""}${r.hash}.tar.zst"
				state0 = state_of(input.list.find_first(|item| item.tag == r.tag))
				state = match state0 {
					Final({ assets, candidate: _ }) => Final({ assets, candidate: Ingest.package_assets(assets).chosen.contains(rec) })
					other => other
				}
				match (state, r.withdrawn) {
					(Final({ assets, candidate }), Ok("repo-missing")) => if (candidate and assets.contains(rec)) [{ log_index: r.log_index, to: Err(Clear) }] else []
					_ => Webhook.row_changes({ state, rows: [{ log_index: r.log_index, hash: r.hash, form: r.form, withdrawn: r.withdrawn }] })''')
sub(R,'''				if input.rows.any(|r| r.tag == item.tag and !input.old.contains(r.log_index)) or item.release.draft or item.release.prerelease {
					return Err(No)
				}
				match item.release.assets.keep_if(Ingest.is_package_asset) {
					[one] => match Ingest.parse_url("https://github.com/${input.full_name}/releases/download/${item.tag}/${one}") {
						Ok(_) => Ok(item.id)
						Err(_) => Err(No)
					}
					_ => Err(No)
				}''','''				if item.release.draft or item.release.prerelease {
					return Err(No)
				}
				chosen = Ingest.package_assets(item.release.assets).chosen
				fresh = |one| match Ingest.parse_url("https://github.com/${input.full_name}/releases/download/${item.tag}/${one}") {
					Ok(t) => !input.rows.any(|r| r.tag == item.tag and r.form == t.form and !input.old.contains(r.log_index))
					Err(_) => Bool.False
				}
				if chosen.any(fresh) Ok(item.id) else Err(No)''')
sub('IndexQueue.roc','form: "", withdrawn: r.withdrawn','form: "", withdrawn: r.withdrawn') if False else None

sub(I,'file.ends_with(".tar.zst") => {','file.ends_with(".tar.zst") and file.to_utf8().all(plain_byte) => {')
sub('lib/ArchiveRead.roc','		hash = last.drop_suffix(".tar.zst")\n','		hash = PackageUrl.parse("https://h/1.2.3/${last}").map_ok(|p0| p0.hash()) ?? ""\n')
