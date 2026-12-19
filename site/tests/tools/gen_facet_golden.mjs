// Prints the golden `expect` lines of site/tests/unit/FacetTest.roc from research/site-design/facet.mjs (tenths of a unit).
// Run from the talon root: node site/tests/tools/gen_facet_golden.mjs
import { facets } from "../../../research/site-design/facet.mjs";
const names = [
  ["package", "Package", "lukewilliamboswell/roc-parser"], ["package", "Package", "roc-lang/path"],
  ["platform", "Platform", "roc-lang/basic-cli"], ["platform", "Platform", "lukewilliamboswell/roc-signals"],
  ["tool", "App", "lukewilliamboswell/roc-blueprint/blueprint-sbom"], ["tool", "App", "karakatiza666/roc-boink/boink"],
];
for (const [k, tag, name] of names) {
  const pieces = facets(k, name).map((f) => `{ points: [${f.points.map((p) => `(${Math.round(p[0] * 10)}, ${Math.round(p[1] * 10)})`).join(", ")}], paint: "${f.paint}" }`);
  console.log(`expect Facet.facets(${tag}, "${name}") == [\n\t${pieces.join(",\n\t")},\n]\n`);
}
