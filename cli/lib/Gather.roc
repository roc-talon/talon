import ClosureIndex
import Fail
import Fetch
import Fx
import Ident
import Item
import Net
import NoRank
import Roots

## The one fetch of header facts (R-AL8, R-FE1, R-DI7). The pick (`PickLoop.run!`) and the closure walk (`Walk.level!`) both call `get!` for a list of ids.
## The facts that the command has (R-AL8, source 1) are not asked for: the caller gives only the ids that it lacks.
##
## | Step | Call | Source (R-AL8) |
## | --- | --- | --- |
## | 1 | `Fetch.packages!` for the release URLs of the list, in the order of the ids. It downloads only the archives that are not in `packages/`. No call when no id is a URL. The first failure, in the order of the ids, is the failure. | 4 |
## | 2 | One `read_files!` for `packages/<hash>/main.roc` of each URL and the file of each path id, in the order of the ids. A file that cannot be read: kind `Environment`, `cannot read <path>`. | 3 |
##
## The caller reads the text: `Release.read` for a URL, `Release.entries_of` for a path file.
Gather :: [].{

	## `id` is a release URL, or the absolute file of a path node. `path` is the file that was read.
	Got : { id : Str, path : Str, text : Str }

	## Slice 294: `wait` goes to `Fetch.packages!` (the downloads draw). Left out: no drawing.
	get! : Fx, { roots : Roots, net : Net.Settings, offline : Bool, selected : Str, none : NoRank.Fallback, wait ?: { quiet : Bool, json : Bool, bird : Bool, env : List((Str, Str)) } }, List(Str) => Try(List(Got), Fail)
	get! = |fx, facts, ids| {
		urls = ids.keep_if(|id| Ident.of_url(id).is_ok())
		if !urls.is_empty() {
			results = Fetch.packages!(fx, { roots: facts.roots, urls, offline: facts.offline, unbundler: Choose({ selected: facts.selected, none: facts.none }), downloader: facts.net.downloader, wait: facts.?wait ?? no_wait })
			for result in results {
				match result {
					Ok(_) => {}
					Err(fail) => return Err(fail)
				}
			}
		}
		paths = ids.map(|id| file_of(facts.roots, id))
		texts = fx.read_files!(paths)
		var $got = no_got
		for (id, path, text) in ids.map2(paths.map2(texts, |p, t| (p, t)), |i, (p, t)| (i, p, t)) {
			match text {
				Ok(body) => {
					$got = $got.append({ id, path, text: body })
				}
				Err(_) => return Err(Fail.new(Environment, "cannot read ${path}"))
			}
		}
		Ok($got)
	}

	## Slice 206 (R-AL8 source 2, R-DI14): one fact of an id. `Record`: the header facts of a release from the artifact record of the closure answer. `Text`: the text of its header file, as `get!` gives it (sources 3 and 4).
	Fact : [Record({ id : Str, header : ClosureIndex.Header }), Text(Got)]

	## Slice 206 (R-AL8, R-DI14): the facts of the ids, in the order of the ids. With `index` `Answer(a)`: an id that is a release URL whose hash has an artifact record in `a.answer` is `Record` (`ClosureIndex.header`), with no fetch and no read.
	## The other ids go to one `get!` call, in their order, each as `Text`; when there is no other id, no call. With `Direct` or `Offline`: one `get!` call for all ids. The failure of `get!` is the failure.
	facts! : Fx, { roots : Roots, net : Net.Settings, offline : Bool, selected : Str, none : NoRank.Fallback, index : ClosureIndex.Source, wait ?: { quiet : Bool, json : Bool, bird : Bool, env : List((Str, Str)) } }, List(Str) => Try(List(Fact), Fail)
	facts! = |fx, facts, ids| {
		settings = { roots: facts.roots, net: facts.net, offline: facts.offline, selected: facts.selected, none: facts.none, wait: facts.?wait ?? no_wait }
		match facts.index {
			Answer(a) => {
				found = ids.map(|id| (id, ClosureIndex.header(a.answer, id)))
				rest = found.keep_oks(
					|(id, header)| match header {
						Ok(_) => Err(InAnswer)
						Err(NotInAnswer) => Ok(id)
					},
				)
				got = if (rest.is_empty()) no_got else Gather.get!(fx, settings, rest)?
				var $facts = no_facts
				var $at = 0
				for (id, header) in found {
					match header {
						Ok(h) => {
							$facts = $facts.append(Record({ id, header: h }))
						}
						Err(NotInAnswer) => {
							match got.get($at) {
								Ok(g) => {
									$facts = $facts.append(Text(g))
								}
								Err(_) => return Err(Fail.new(Internal, "the read gave no text for ${id}"))
							}
							$at = $at + 1
						}
					}
				}
				Ok($facts)
			}
			Direct | Offline(_) => Gather.get!(fx, settings, ids).map_ok(|got| got.map(|g| Text(g)))
		}
	}

	## The header file of an id: `main.roc` of a release in the package cache, else the path file itself.
	file_of : Roots, Str -> Str
	file_of = |roots, id| match Ident.of_url(id) {
		Ok(ident) => "${Roots.item(roots, Item.Package(ident.hash))}/main.roc"
		Err(Foreign) => id
	}
}

no_got : List(Gather.Got)
no_got = []

no_facts : List(Gather.Fact)
no_facts = []

# Slice 294: no drawing.
no_wait : { quiet : Bool, json : Bool, bird : Bool, env : List((Str, Str)) }
no_wait = { quiet: Bool.True, json: Bool.False, bird: Bool.False, env: [] }
