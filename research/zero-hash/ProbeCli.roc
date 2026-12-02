app [main!] { lib: "../../cli/lib/main.roc" }

## Question 5 (research/zero-hash/RESULT.md): what the CLI code does with a roc name of a hash with a zero byte, its form
## with a leading 1, and a prefixed name. `roc test ProbeCli.roc`. Each expect is a fact of a run.
import lib.Index
import lib.Ident

main! = |_args| Ok({})

s1 = "4LaiHGS8qsmwD2BoCzQ8axZhAknh56U8w6CrYwA28pn" # roc name, 1 zero byte, 43 chars
c = "Cd1SEf68CyCSosLFx9DmPmUp7h5phQ96c4SYnskTQULY" # roc name, no zero byte
base = "https://github.com/o/r/releases/download"

page = |names| {
	assets = Str.join_with(names.map(|n| "{\"name\": \"${n}\", \"size\": 1}"), ", ")
	"[{\"tag_name\": \"1.0.0\", \"draft\": false, \"prerelease\": false, \"published_at\": \"2026-11-01T00:00:00Z\", \"assets\": [${assets}]}]"
}
hashes_of = |names| match Index.candidates({ owner: "o", repo: "r", pages: [page(names)], known: [] }) {
	Ok(found) => found.list.map(|cand| cand.ident.hash)
	Err(_) => ["BadPage"]
}

# direct mode (GitHub as index, Index.roc:231): the roc name of a zero-byte hash is no package asset; the form with a 1 is.
expect hashes_of(["${s1}.tar.zst"]) == []
expect hashes_of(["1${s1}.tar.zst"]) == ["1${s1}"]
expect hashes_of(["engine-${c}.tar.zst"]) == []
expect hashes_of(["${c}.tar.zst"]) == [c]

# Ident.of_url (header entries): any safe path part is the hash, so the short form and a prefixed name pass, with the prefix.
expect Ident.of_url("${base}/1.0.0/${s1}.tar.zst").map_ok(|i| i.hash) == Ok(s1)
expect Ident.of_url("${base}/1.0.0/1${s1}.tar.zst").map_ok(|i| i.hash) == Ok("1${s1}")
expect Ident.of_url("${base}/1.0.0/engine-${c}.tar.zst").map_ok(|i| i.hash) == Ok("engine-${c}")
