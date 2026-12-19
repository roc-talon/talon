// The facet mark of a package: a pure function of (kind, lower-case name).
// Box 100 x 100. The mark grows out of the bottom right corner.
// package: a fan of 4 or 5 feathers. platform: a solid rock. tool: one claw.

// 32-bit FNV-1a of the name, then a linear congruential step for each next number.
function numbers(name) {
  let h = 2166136261;
  for (const byte of new TextEncoder().encode(name)) h = Math.imul(h ^ byte, 16777619) >>> 0;
  // next(n): an integer from 0 to n - 1
  return (n) => {
    h = (Math.imul(h, 1103515245) + 12345) >>> 0;
    return (h >>> 16) % n;
  };
}

const FEATHERS = [
  "fill-wing stroke-wing",
  "fill-feather stroke-feather",
  "fill-beak stroke-beak",
  "fill-feather stroke-feather",
  "fill-fold stroke-fold",
];
const GROUND = [
  "fill-amber stroke-amber",
  "fill-amber-deep stroke-amber-deep",
  "fill-amber-light stroke-amber-light",
  "fill-amber-fold stroke-amber-fold",
];

const round = (x) => Math.round(x * 10) / 10;

// A point at `angle` degrees (0: to the left, 90: up) and `radius` from the corner.
function polar(angle, radius) {
  const a = (angle * Math.PI) / 180;
  return [round(100 - radius * Math.cos(a)), round(100 - radius * Math.sin(a))];
}

export function facets(kind, name) {
  const next = numbers(name.toLowerCase());
  const corner = [100, 100];
  if (kind === "package") {
    const count = 4 + next(2);
    const step = 90 / count;
    const angles = [0];
    for (let i = 1; i < count; i++) angles.push(i * step + next(13) - 6);
    angles.push(90);
    const first = next(5);
    return angles.slice(0, count).map((angle, i) => ({
      points: [corner, polar(angle, 62 + next(38)), polar(angles[i + 1], 30 + next(22))],
      paint: FEATHERS[(first + i) % 5],
    }));
  }
  if (kind === "platform") {
    const inner = [56 + next(24), 56 + next(22)];
    const edge = [[0, 100], [12 + next(22), 48 + next(20)], [46 + next(20), 16 + next(24)], [100, next(20)], corner];
    const first = next(4);
    return edge.map((point, i) => ({
      points: [inner, point, edge[(i + 1) % 5]],
      // The fifth facet must differ from the fourth and the first.
      paint: GROUND[(first + (i === 4 ? 2 : i)) % 4],
    }));
  }
  const root = [100, 26 + next(16)];
  const back = [48 + next(16), 4 + next(14)];
  const bend = [58 + next(10), 52 + next(10)];
  const tip = [4 + next(14), 78 + next(14)];
  return [
    { points: [corner, root, bend], paint: "fill-tool-mid stroke-tool-mid" },
    { points: [root, back, bend], paint: "fill-tool stroke-tool" },
    { points: [back, tip, bend], paint: "fill-tool-light stroke-tool-light" },
  ];
}
