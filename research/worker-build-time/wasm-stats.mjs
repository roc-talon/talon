// The size of the code of a wasm file: `node wasm-stats.mjs <a.wasm> [--top N]`. One line of totals, then the N largest functions (body bytes, name or index).
// `sum(n^1.5)` grows faster than the size: it shows a few very large functions, which cost the optimizer the most.
import { readFileSync } from "node:fs"
const [file, flag, n] = process.argv.slice(2)
const b = readFileSync(file)
let p = 8
const leb = () => { let r = 0, s = 0, x; do { x = b[p++]; r += (x & 127) * 2 ** s; s += 7 } while (x & 128); return r }
const text = () => { const l = leb(), s = b.subarray(p, p + l).toString(); p += l; return s }
let imports = 0, names = new Map(), bodies = [], data = 0
while (p < b.length) {
	const id = b[p++], len = leb(), end = p + len
	if (id === 2) {
		for (let c = leb(); c > 0; c--) {
			text(); text()
			const k = b[p++]
			if (k === 0) { leb(); imports++ }
			else if (k === 1) { p++; const f = leb(); leb(); if (f & 1) leb() }
			else if (k === 2) { const f = leb(); leb(); if (f & 1) leb() }
			else if (k === 3) p += 2
			else { p++; leb() }
		}
	} else if (id === 10) {
		for (let c = leb(); c > 0; c--) { const l = leb(); bodies.push(l); p += l }
	} else if (id === 11) data = len
	else if (id === 0 && text() === "name") {
		while (p < end) { const s = b[p++], l = leb(), e = p + l; if (s === 1) for (let c = leb(); c > 0; c--) { const i = leb(); names.set(i, text()) } p = e }
	}
	p = end
}
const code = bodies.reduce((a, x) => a + x, 0)
const heavy = bodies.reduce((a, x) => a + x ** 1.5, 0)
console.log(`file ${b.length}  code ${code}  data ${data}  functions ${bodies.length}  sum(n^1.5) ${(heavy / 1e6).toFixed(1)}M  over 20k: ${bodies.filter((x) => x > 20000).length}`)
const top = flag === "--top" ? Number(n) : 0
bodies.map((l, i) => [l, names.get(i + imports) ?? `#${i + imports}`]).sort((a, c) => c[0] - a[0]).slice(0, top).forEach(([l, s]) => console.log(String(l).padStart(9), s))
