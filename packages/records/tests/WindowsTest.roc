import records.Closure

WindowsTest :: [].{}

# W0 tests of `compilers` as a list of windows in Closure.roc (slice 283, Design Q667, Registry R-AP16, R-AP44, R-AP51).
# These tests use the type of the end state: `Closure.Request.compilers : Try(List(Closure.Window), [None])`.
# Today `compilers` is `Try(Closure.Window, [None])`, so this file does not compile (the red state). The test agent has not added it to `w0.roc` and has not
# changed `WireTest.roc` (lines 78 to 89 write `compilers: Ok({ from, to })`): the code agent's step 1 is the type switch, and the lead adds `import WindowsTest` to `w0.roc` then.
# The JSON is written with ' in place of ", as in WireTest.roc.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

win : Str, Str -> Closure.Window
win = |from, to| { from: Ok(from), to: Ok(to) }

open : Closure.Window
open = { from: Err(None), to: Err(None) }

body : Str -> Str
body = |compilers| js("{'groups':[],'hashes':[],'compilers':${compilers}}")

req : Try(List(Closure.Window), [None]) -> Closure.Request
req = |compilers| { groups: [], hashes: [], compilers }

# R-AP16, R-AP44: a single object stays valid on the wire and reads as a list of 1 window. Missing and null `compilers` stay `Err(None)`. A missing end stays `Err(None)`.
expect {
	Closure.decode_request(body("{'from':'a','to':'b'}")) == Ok(req(Ok([win("a", "b")])))
		and Closure.decode_request(body("{'to':'b'}")) == Ok(req(Ok([{ from: Err(None), to: Ok("b") }])))
		and Closure.decode_request(body("{}")) == Ok(req(Ok([open])))
		and Closure.decode_request(body("null")) == Ok(req(Err(None)))
		and Closure.decode_request(js("{'groups':[],'hashes':[]}")) == Ok(req(Err(None)))
}

# R-AP16, Q667: a list of windows keeps the order. The records package does not know the limit of 4 (the Worker checks it, R-AP62 check 2), so a list of 5 decodes.
expect {
	Closure.decode_request(body("[{'from':'a','to':'b'},{'from':'c','to':'d'}]")) == Ok(req(Ok([win("a", "b"), win("c", "d")])))
		and Closure.decode_request(body("[{'from':'a'},{},{'to':'d'}]")) == Ok(req(Ok([{ from: Ok("a"), to: Err(None) }, open, { from: Err(None), to: Ok("d") }])))
		and Closure.decode_request(body("[{'from':'a','to':'b'}]")) == Ok(req(Ok([win("a", "b")])))
		and Closure.decode_request(body("[{},{},{},{},{}]")) == Ok(req(Ok([open, open, open, open, open])))
}

# R-AP51: a list member that is not an object, and a window member that is not text or null, are an error. A `compilers` that is neither an object nor a list is an error.
expect {
	bad = [
		"[1]",
		"['x']",
		"[null]",
		"[[]]",
		"[{'from':'a'},3]",
		"[{'from':5}]",
		"[{'to':{}}]",
		"'x'",
		"5",
	]
	bad.all(
		|c| match Closure.decode_request(body(c)) {
			Err(BadJson(_)) => Bool.True
			Ok(_) => Bool.False
		},
	)
}

# R-AP16, R-AP44: the encoder. A list of 1 window is written as the single object (the bytes of today, so a client of today is unchanged). A list of 2 or more is written
# as a list. `Err(None)` leaves the member out. A missing end is left out of its window. Each text reads back as the same request.
expect {
	one = Closure.encode_request(req(Ok([win("a", "b")])))
	two = Closure.encode_request(req(Ok([win("a", "b"), win("c", "d")])))
	none = Closure.encode_request(req(Err(None)))
	one.contains("\"compilers\":{")
		and !one.contains("\"compilers\":[")
		and two.contains("\"compilers\":[{")
		and !none.contains("compilers")
		and !two.contains("null")
}

expect {
	rows = [
		req(Ok([win("a", "b")])),
		req(Ok([win("a", "b"), win("c", "d")])),
		req(Ok([win("a", "b"), open, { from: Err(None), to: Ok("d") }, { from: Ok("e"), to: Err(None) }])),
		req(Ok([open])),
		req(Err(None)),
	]
	rows.all(|r| Closure.decode_request(Closure.encode_request(r)) == Ok(r))
}

# The text of a list of 1 window is the text of the single object of today: the same decode, the same encode.
expect {
	single = Closure.encode_request(req(Ok([win("a", "b")])))
	Closure.encode_request(req(Ok([win("a", "b")]))) == single
		and Closure.decode_request(single) == Closure.decode_request(body("[{'from':'a','to':'b'}]"))
}
