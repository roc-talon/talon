import ../../Readme
import ../../ReadmeDoc

## Slice 325: the URL rules of a README, S-95 (`Readme.link`) and S-96 (`Readme.image`).
## Boink refuses only a `javascript:` URL (F11), so these rules are the protection against each other form.
## Each test of a refused form also checks one allowed URL, so that a `link` that refuses all does not pass.
ReadmeLinkTest :: [].{}

ctx : Readme.Ctx
ctx = { owner: "o", repo: "r", tag: "1.0.0", prefixed: Bool.False }

blob = "https://github.com/o/r/blob/1.0.0"

raw = "https://raw.githubusercontent.com/o/r/1.0.0"

gives : Str, Str -> Bool
gives = |dest, href| Readme.link(ctx, dest) == Ok(href)

keeps : Str -> Bool
keeps = |dest| Readme.link(ctx, dest) == Ok(dest)

refused : List(Str) -> Bool
refused = |dests| keeps("https://a.example/") and dests.all(|d| Readme.link(ctx, d) == Err(NoLink))

# S-95: `https://`, `http://` and `mailto:` stay, the scheme with no ASCII case.
expect keeps("https://a.example/x?q=1#f") and keeps("http://a.example") and keeps("mailto:a@b.example")
expect keeps("HTTP://a.example/") and keeps("HttpS://a.example/") and keeps("MAILTO:a@b.example")

# S-95: `javascript:` in each form.
expect refused(["javascript:alert(1)", "JavaScript:alert(1)", "JAVASCRIPT:x", " javascript:x", "\tjavascript:x", "\njavascript:x", "java\tscript:x", "java\nscript:x", "javascript :x", "javascript:x\n"])

# S-95: the other schemes. It is an allow-list.
expect refused(["data:text/html,<script>x</script>", "DATA:x", "vbscript:x", "VbScript:x", "ftp://a.example/x", "file:///etc/passwd", "tel:1", "blob:https://a.example/1", "x:y", "a.b:c", "://a.example"])

# S-95: a scheme with no `//` is refused.
expect refused(["https:evil", "http:evil", "HTTPS:evil", "https:/a.example"])

# S-95: `//host` and a backslash (a browser reads it as `/`).
expect refused(["//evil.example", "//evil.example/x", "\\\\evil.example", "\\evil.example", "/\\evil.example", "https://a.example\\@evil.example", "docs\\a.md"])

# S-95: an empty value, a space, a control character.
expect refused(["", " ", "docs/a b.md", "https://a.example/a b", "https://a.example/\u(0)", "https://a.example/\u(1f)", "a\u(7f)b", " https://a.example/", "https://a.example/ "])

# A URL of `n` bytes.
url_of : U64 -> Str
url_of = |n| "https://a.example/${"x".repeat(n - 18)}"

# S-95: at most 2,000 bytes.
expect url_of(2000).count_utf8_bytes() == 2000 and keeps(url_of(2000)) and Readme.link(ctx, url_of(2001)) == Err(NoLink)

# S-95: the limit is in bytes, not in characters.
expect refused(["https://a.example/${"\u(e9)".repeat(992)}"]) and keeps("https://a.example/${"\u(e9)".repeat(991)}")

# S-95: `#frag` is the heading of the README; `#` alone is no link.
expect gives("#Install", "#readme-Install") and gives("#a-b-1", "#readme-a-b-1")
expect gives("#x", "#readme-x") and Readme.link(ctx, "#") == Err(NoLink)

# S-95: a relative path goes to the file on GitHub at the tag.
expect gives("docs/a.md", "${blob}/docs/a.md") and gives("LICENSE", "${blob}/LICENSE")
expect gives("./docs/a.md#b", "${blob}/docs/a.md#b")
expect gives("/docs/a.md", "${blob}/docs/a.md")
expect gives("docs/a:b.md", "${blob}/docs/a:b.md")

# S-95: `.` and `..` are resolved from the repository root and never go above it.
expect gives("docs/../a.md", "${blob}/a.md") and gives("a/b/../../c/./d", "${blob}/c/d")
expect gives("../../x", "${blob}/x") and gives("../../../o2/r2/x", "${blob}/o2/r2/x")
expect gives("/../x", "${blob}/x")

# S-95: `%2e` is read as `.`, in both cases.
expect gives("a/%2E%2e/%2e%2E/b", "${blob}/b")
expect gives("%2e%2e/%2E%2E/x", "${blob}/x") and gives(".%2e/x", "${blob}/x") and gives("%2e./x", "${blob}/x") and gives("a/%2e/b", "${blob}/a/b")

# S-95: the query and the fragment stay as they are.
expect gives("a.md?plain=1#L2", "${blob}/a.md?plain=1#L2") and gives("docs/../a.md?q=../..#x/../y", "${blob}/a.md?q=../..#x/../y")

# S-95: the tag and the names of the context are in the address.
expect Readme.link({ owner: "roc-lang", repo: "basic-cli", tag: "0.29.0", prefixed: Bool.True }, "a.md") == Ok("https://github.com/roc-lang/basic-cli/blob/0.29.0/a.md")

# S-95, Q-325-17: a tag is percent-encoded in the address, with `/` literal, and `..` does not go above the repository root into it.
odd : Readme.Ctx
odd = { owner: "o", repo: "r", tag: "core/a b#1%", prefixed: Bool.False }

odd_blob = "https://github.com/o/r/blob/core/a%20b%231%25"

expect Readme.link(odd, "docs/a.md#b") == Ok("${odd_blob}/docs/a.md#b")
expect Readme.link(odd, "../../x") == Ok("${odd_blob}/x")
expect Readme.link({ owner: "o", repo: "r", tag: "a%2Fb", prefixed: Bool.False }, "a.md") == Ok("https://github.com/o/r/blob/a%252Fb/a.md")

# S-95, Q-325-17: a `+` stays the same tag (literal or percent-encoded).
expect {
	got = Readme.link({ owner: "o", repo: "r", tag: "1.0.0+b", prefixed: Bool.False }, "a.md")
	got == Ok("https://github.com/o/r/blob/1.0.0+b/a.md") or got == Ok("https://github.com/o/r/blob/1.0.0%2Bb/a.md") or got == Ok("https://github.com/o/r/blob/1.0.0%2bb/a.md")
}

# ---- S-96 ----

image : Str -> List(ReadmeDoc.Inline)
image = |src| Readme.image(ctx, src, "alt")

shown : Str -> List(ReadmeDoc.Inline)
shown = |src| [ReadmeDoc.Inline.Image({ src, alt: "alt", width: "", height: "" })]

alt_link : Str -> List(ReadmeDoc.Inline)
alt_link = |href| [ReadmeDoc.Inline.Link({ href, content: [ReadmeDoc.Inline.Text("alt")] })]

alt_text : List(ReadmeDoc.Inline)
alt_text = [ReadmeDoc.Inline.Text("alt")]

# S-96: a relative path is the raw file at the tag, with the path rules of S-95.
expect image("logo.png") == shown("${raw}/logo.png")
expect image("./a/../img/l.png?x=1#f") == shown("${raw}/img/l.png?x=1#f")
expect image("../../x.png") == shown("${raw}/x.png") and image("/img/x.png") == shown("${raw}/img/x.png")
expect image("a/%2E%2e/%2e%2E/b.png") == shown("${raw}/b.png")

# S-96: another `https://` URL stays and loads.
expect image("https://raw.githubusercontent.com/a/b/main/x.png") == shown("https://raw.githubusercontent.com/a/b/main/x.png")
expect image("https://img.shields.io/badge/a-b-green?style=flat&logo=x") == shown("https://img.shields.io/badge/a-b-green?style=flat&logo=x")
expect image("HTTPS://a.example/x.png") == shown("HTTPS://a.example/x.png")
expect image("https://github.com/a/b/actions/workflows/ci.yml/badge.svg") == shown("https://github.com/a/b/actions/workflows/ci.yml/badge.svg")

# S-96: the GitHub `raw` form and the `blob` form with `?raw=true` become the raw host.
expect image("https://github.com/a/b/raw/main/img/x.png") == shown("https://raw.githubusercontent.com/a/b/main/img/x.png")
expect image("https://github.com/a/b/blob/v1.0/img/x.png?raw=true") == shown("https://raw.githubusercontent.com/a/b/v1.0/img/x.png")

# S-96: a `blob` URL with no `?raw=true` is another https URL.
expect image("https://github.com/a/b/blob/main/x.png") == shown("https://github.com/a/b/blob/main/x.png")

# S-96: `http:` gives the alt text with a link, as `mailto:` (S-95 accepts them).
expect image("http://a.example/x.png") == alt_link("http://a.example/x.png")
expect image("HTTP://a.example/x.png") == alt_link("HTTP://a.example/x.png")
expect image("mailto:a@b.example") == alt_link("mailto:a@b.example")

# S-96: a form that S-95 refuses gives the alt text only.
refused_image : List(Str) -> Bool
refused_image = |srcs| image("x.png") == shown("${raw}/x.png") and srcs.all(|s| image(s) == alt_text)

expect refused_image(["data:image/png;base64,iVBORw0KGgo=", "data:image/svg+xml,<svg onload=alert(1)>", "DATA:x", "javascript:alert(1)", "JavaScript:x", "java\tscript:x", " javascript:x", "vbscript:x"])
expect refused_image(["//evil.example/x.png", "\\\\evil.example\\x.png", "https:evil.png", "x:y", "a b.png", "https://a.example/a b.png", "https://a.example\\x.png", "https://a.example/\u(0)"])

# S-95, S-96: at most 2,000 bytes.
url_of_2000 = "https://a.example/${"x".repeat(1982)}"

expect image(url_of_2000) == shown(url_of_2000) and image("${url_of_2000}x") == alt_text

# S-96, Q-325-17: the raw address of a relative image has the tag encoded, with `/` literal.
expect Readme.image({ owner: "o", repo: "r", tag: "core/a b#1%", prefixed: Bool.False }, "img/x.png", "alt") == shown("https://raw.githubusercontent.com/o/r/core/a%20b%231%25/img/x.png")
expect Readme.image({ owner: "o", repo: "r", tag: "a%2Fb", prefixed: Bool.False }, "x.png", "alt") == shown("https://raw.githubusercontent.com/o/r/a%252Fb/x.png")

# S-96, Q-325-19: an image that is not shown and has an empty alt gives nothing, also with no link.
expect image("x.png") == shown("${raw}/x.png") and ["http://a.example/x.png", "mailto:a@b.example", "data:image/png;base64,AAAA", "javascript:x", "//evil.example/x.png"].all(|src| Readme.image(ctx, src, "") == [])

# S-96: an image that is shown can have an empty alt.
expect Readme.image(ctx, "x.png", "") == [ReadmeDoc.Inline.Image({ src: "${raw}/x.png", alt: "", width: "", height: "" })]
