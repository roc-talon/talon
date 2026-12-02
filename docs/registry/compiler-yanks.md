# Yank and unyank a compiler

Design Q670 (yank Y2), slice 268. Each page of `GET /v1/toolchains` has the member `yanked`: the tags of the table `compiler_yanks` (migration `sql/0007_compiler_yanks.sql`), sorted in the byte order of the text. tln does not select a yanked compiler. There is no route: the operator writes the table with `wrangler d1 execute`.

## 1. The table

| Column | Value |
| --- | --- |
| `nightly` | The compiler id of the tag (R-IK9). One row for each id. |
| `tag` | The tag as the wire has it (`0.1.0`, `nightly-2026-10-21-5349569`). It must be equal to the `tag` of the `toolchains` rows. |
| `reason` | Why. For the operator only; it is not on the wire. |
| `at` | The time of the yank, in ms. |

The id is above 2^53 for a release and a twin. Do not compute it by hand: the SQL reads it from `toolchains`, and you read it back only with `CAST(nightly AS TEXT)` (R-IK2).

## 2. Yank

```sh
wrangler d1 execute talon-registry-weur --remote --command "INSERT INTO compiler_yanks (nightly, tag, reason, at) SELECT nightly, tag, 'the reason', CAST(unixepoch('subsec') * 1000 AS INTEGER) FROM toolchains WHERE tag = '0.1.0' LIMIT 1"
```

Check: the row count is 1. 0 rows: the tag has no `toolchains` row (check the text). An error `UNIQUE constraint failed`: the tag is yanked already.

## 3. Unyank

```sh
wrangler d1 execute talon-registry-weur --remote --command "DELETE FROM compiler_yanks WHERE tag = '0.1.0'"
```

## 4. After a change

The page answer stays in the Cache API for up to 300 s (`max-age=300`, R-AP55). Check with a request that skips the cache:

```sh
curl -s -H 'cache-control: no-cache' https://registry.roc-talon.org/v1/toolchains?after=999999999
```

The body is `{"toolchains":[],"more":false,"yanked":[...]}` with the new set.
