app [main!] { base58: "https://github.com/Karakatiza666/roc-base58/releases/download/0.1.0/BgUuQGqWY94NikfEx4rBkWkgxYhngMim3ZEnD8wpM4NS.tar.zst", header: "https://github.com/Karakatiza666/roc-app-header/releases/download/0.1.1/Ev4sYWkY8XDbQsPxtaaXZaARYjH9KS2x2dbmVch2d4qS.tar.zst", jwt: "https://github.com/Karakatiza666/roc-jwt/releases/download/0.0.2/7ESeFAzCDh6EXL1J5Mv4ThPDuPq6tUb9EgL5ur6Y8J7f.tar.zst", lib: "../../worker/lib/main.roc", records: "../../packages/records/main.roc", semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst", tar: "https://github.com/Karakatiza666/roc-tar/releases/download/0.0.2/ynGk61syE32Lobjgwd3ZNRURf78xPGxr8Nzi1bSuhUr.tar.zst" }

## Question 5 (research/zero-hash/RESULT.md): what the Worker code and roc-base58 do with the roc name of a hash with zero bytes,
## the same hash with a leading 1, and a prefixed name. `roc test ProbeWorker.roc`. Each expect is a fact of a run.
import lib.ArchiveRead
import lib.Ingest
import lib.Reads
import header.PackageUrl
import base58.Base58

# The archive that roc bundle wrote (try 64 of brute1.sh). BLAKE3 00dae20c... (one zero byte).
import "../../.tmp/zero-hash/brute1-n1127/hit/4LaiHGS8qsmwD2BoCzQ8axZhAknh56U8w6CrYwA28pn.tar.zst" as one_zero : List(U8)

main! = |_args| Ok({})

s1 = "4LaiHGS8qsmwD2BoCzQ8axZhAknh56U8w6CrYwA28pn" # roc name, 1 zero byte, 43 chars
s2 = "NH5EiEz8BWQmpwjqFRaZKMPAoQ3XW4qHrvYnKRhLE" # roc name, 2 zero bytes, 41 chars
e = "EpRBig42u4tccyXJNxecatKVxKJttpkvjcgzKUPSnqx" # roc name, first byte 0x03 (no zero byte), 43 chars
c = "Cd1SEf68CyCSosLFx9DmPmUp7h5phQ96c4SYnskTQULY" # roc name, no zero byte, 44 chars
len = |t| Base58.decode(t).map_ok(|b| b.len())

# roc-base58 reads the roc name as a byte string: each leading 1 is a zero byte, else the number in the fewest bytes.
expect len(s1) == Ok(31)
expect len("1${s1}") == Ok(32)
expect len(s2) == Ok(30)
expect len("1${s2}") == Ok(31)
expect len("11${s2}") == Ok(32)
expect len(e) == Ok(32)
expect len("1${e}") == Ok(33)
expect len(c) == Ok(32)

# The BLAKE3 of the real archive, encoded by roc-base58, is the form with the leading 1, not the roc name.
expect Base58.encode(Crypto.BLAKE3.hash(one_zero).to_bytes()) == "1${s1}"
expect Base58.decode("1${s1}") == Ok(Crypto.BLAKE3.hash(one_zero).to_bytes())

# Worker: asset names, hash bytes, artifact ids.
expect !Ingest.is_package_asset("${s1}.tar.zst")
expect Ingest.is_package_asset("1${s1}.tar.zst")
expect !Ingest.is_package_asset("${s2}.tar.zst")
expect Ingest.is_package_asset("11${s2}.tar.zst")
expect Ingest.is_package_asset("${e}.tar.zst")
expect !Ingest.is_package_asset("1${e}.tar.zst")
expect !Ingest.is_package_asset("engine-${c}.tar.zst")
expect Ingest.hash_bytes(s1).is_err()
expect Reads.artifact_id(s1).is_err()
expect Reads.artifact_id("1${s1}").is_ok()
expect Reads.base58_of_bytes(Crypto.BLAKE3.hash(one_zero).to_bytes()) == Ok("1${s1}")

# Dep URL hashes: PackageUrl keeps the prefix, ArchiveRead.url_hash too.
expect PackageUrl.parse("https://github.com/o/r/releases/download/0.0.1/engine-${c}.tar.zst").map_ok(|u| u.hash()) == Ok("engine-${c}")
expect PackageUrl.parse("https://github.com/o/r/releases/download/0.0.1/${s1}.tar.zst").map_ok(|u| u.hash()) == Ok(s1)
expect ArchiveRead.url_hash("https://x.org/a/engine-${c}.tar.zst") == Ok("engine-${c}")
