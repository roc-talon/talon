import Catalog

## The facet mark of a package: a pure function of the kind and the lower-case name. The same polygons come out on the server and in the browser.
## It is the Roc form of `research/site-design/facet.mjs` (golden tests from its output). Rules S-70 to S-73.
##
## | Rule | Text |
## | --- | --- |
## | S-70 | The numbers: `h` = 32-bit FNV-1a of the UTF-8 bytes of the name in ASCII lower case (offset 2166136261, prime 16777619). `next(n)`: `h = (h * 1103515245 + 12345) mod 2^32`, then `(h >> 16) mod n`. All in 32-bit integers. |
## | S-71 | The shapes are those of `facet.mjs`: Package (4 or 5 feathers), Platform (5 facets of a rock), App (3 facets of a claw). The calls of `next` are in the order of `facet.mjs`. `Unknown` kind has no facets (`[]`). |
## | S-72 | A coordinate is an integer in tenths of a unit (box 100 x 100, so 0 to 1000). The one rounding rule: `floor(x * 10 + 0.5)` of the exact `F64` value (`facet.mjs`: `Math.round(x * 10) / 10`). `polar(angle, radius)` = `(100 - radius * cos(a), 100 - radius * sin(a))` with `a = angle * pi / 180`; an integer point of `facet.mjs` is in tenths as it is (`100` is `1000`). |
## | S-73 | `paint` is the class text of `facet.mjs` (`fill-wing stroke-wing`, ...) as it is. The name is made lower case first, so `Roc-Lang/Path` and `roc-lang/path` give one mark. |
Facet :: [].{

	Piece : { points : List((I64, I64)), paint : Str }

	## S-70: the start state, the 32-bit FNV-1a of the bytes. All values are U64 under 2^32.
	seed : Str -> U64
	seed = |name| name.to_utf8().fold(2_166_136_261, |h, b| (h.bitwise_xor(b.to_u64()) * 16_777_619) % 4_294_967_296)

	## S-70: `next(n)` gives the new state and a number from 0 to n - 1.
	next : U64, U64 -> (U64, U64)
	next = |h, n| {
		h2 = (h * 1_103_515_245 + 12_345) % 4_294_967_296
		(h2, (h2 // 65_536) % n)
	}

	## S-72: the one rounding rule, in tenths: `floor(x * 10 + 0.5)`.
	tenths : F64 -> I64
	tenths = |x| (x * 10.0 + 0.5).floor_to_i64_try() ?? 0

	## S-72: a point at `angle` degrees and `radius` from the corner (100, 100).
	polar : F64, F64 -> (I64, I64)
	polar = |angle, radius| {
		a = angle * F64.pi / 180.0
		(Facet.tenths(100.0 - radius * F64.cos(a)), Facet.tenths(100.0 - radius * F64.sin(a)))
	}

	## An integer point, in tenths.
	pt : U64, U64 -> (I64, I64)
	pt = |x, y| (x.to_i64_wrap() * 10, y.to_i64_wrap() * 10)

	feather_paints : List(Str)
	feather_paints = [
		"fill-wing stroke-wing",
		"fill-feather stroke-feather",
		"fill-beak stroke-beak",
		"fill-feather stroke-feather",
		"fill-fold stroke-fold",
	]

	ground_paints : List(Str)
	ground_paints = [
		"fill-amber stroke-amber",
		"fill-amber-deep stroke-amber-deep",
		"fill-amber-light stroke-amber-light",
		"fill-amber-fold stroke-amber-fold",
	]

	paint_at : List(Str), U64 -> Str
	paint_at = |paints, i| paints.get(i % paints.len()) ?? ""

	## S-71. The calls of `next` are in the order of `facet.mjs`.
	facets : Catalog.Kind, Str -> List(Facet.Piece)
	facets = |kind, name| {
		h0 = Facet.seed(name.with_ascii_lowercased())
		match kind {
			Package => Facet.feathers(h0)
			Platform => Facet.rock(h0)
			App => Facet.claw(h0)
			Unknown => []
		}
	}

	feathers : U64 -> List(Facet.Piece)
	feathers = |h0| {
		(h1, c) = Facet.next(h0, 2)
		count = 4 + c
		step = 90.0 / count.to_f64()
		# angles 1 to count - 1, then 90 at the end
		var $h = h1
		var $angles = [0.0]
		for i in U64.until(1, count) {
			(h, r) = Facet.next($h, 13)
			$h = h
			$angles = $angles.append(i.to_f64() * step + r.to_f64() - 6.0)
		}
		angles = $angles.append(90.0)
		(h2, first) = Facet.next($h, 5)
		var $g = h2
		var $out = []
		for i in U64.until(0, count) {
			(h3, r1) = Facet.next($g, 38)
			(h4, r2) = Facet.next(h3, 22)
			$g = h4
			a = angles.get(i) ?? 0.0
			b = angles.get(i + 1) ?? 90.0
			$out = $out.append({
				points: [Facet.pt(100, 100), Facet.polar(a, 62.0 + r1.to_f64()), Facet.polar(b, 30.0 + r2.to_f64())],
				paint: Facet.paint_at(Facet.feather_paints, first + i),
			})
		}
		$out
	}

	rock : U64 -> List(Facet.Piece)
	rock = |h0| {
		(h1, ix) = Facet.next(h0, 24)
		(h2, iy) = Facet.next(h1, 22)
		inner = Facet.pt(56 + ix, 56 + iy)
		(h3, e1x) = Facet.next(h2, 22)
		(h4, e1y) = Facet.next(h3, 20)
		(h5, e2x) = Facet.next(h4, 20)
		(h6, e2y) = Facet.next(h5, 24)
		(h7, e3y) = Facet.next(h6, 20)
		(_h8, first) = Facet.next(h7, 4)
		edge = [Facet.pt(0, 100), Facet.pt(12 + e1x, 48 + e1y), Facet.pt(46 + e2x, 16 + e2y), Facet.pt(100, e3y), Facet.pt(100, 100)]
		edge.map_with_index(
			|point, i| {
				next_point = edge.get((i + 1) % 5) ?? point
				# The fifth facet must differ from the fourth and the first.
				k = if (i == 4) 2 else i
				{ points: [inner, point, next_point], paint: Facet.paint_at(Facet.ground_paints, first + k) }
			},
		)
	}

	claw : U64 -> List(Facet.Piece)
	claw = |h0| {
		(h1, ry) = Facet.next(h0, 16)
		(h2, bx) = Facet.next(h1, 16)
		(h3, by) = Facet.next(h2, 14)
		(h4, nx) = Facet.next(h3, 10)
		(h5, ny) = Facet.next(h4, 10)
		(h6, tx) = Facet.next(h5, 14)
		(_h7, ty) = Facet.next(h6, 14)
		root = Facet.pt(100, 26 + ry)
		back = Facet.pt(48 + bx, 4 + by)
		bend = Facet.pt(58 + nx, 52 + ny)
		tip = Facet.pt(4 + tx, 78 + ty)
		[
			{ points: [Facet.pt(100, 100), root, bend], paint: "fill-tool-mid stroke-tool-mid" },
			{ points: [root, back, bend], paint: "fill-tool stroke-tool" },
			{ points: [back, tip, bend], paint: "fill-tool-light stroke-tool-light" },
		]
	}
}
