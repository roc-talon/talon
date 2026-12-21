// The case archive/pu38-zero-run (slice 123, Registry R-PU38 rows 3, 5, 10, 20, Design Q737; docs/slices/123-platform-003.md part 123c).
//   node worker/tests/tools/mk-zero-run.mjs        writes worker/tests/cases/archive/pu38-zero-run/ only (the other cases of mk-bundle.mjs stay as they are)
// A zstd frame with a long run of zero bytes has a high ratio: 32 MiB of zeros are about 1 KB packed. Platform 0.0.2 `ZstdStream.push!` stops one push at 16 MiB of output
// (`OutputLimit`, 422 "a block gives too many bytes"). Platform 0.0.3 `ZstdStream.feed!` gives the output in parts, so these assets are good candidates (200).
//   1. a package with a member `data/zeros.bin` of 32 MiB of zeros (inside the 512 MiB limit of row 5)
//   2. a package, then 32 MiB of zeros after the end blocks of the tar (row 4/6: zero bytes after the end are accepted)
//   3. Q441 (row 5): all decoded bytes count, the limit is 536,870,912 bytes (512 MiB, the limit of roc, Q737). A package then zeros so that the decoded total is the limit: 200.
//   4. The same with the limit + 1: 422 `the unpacked archive has more than 536870912 bytes`. (W0 `ArchiveReadTest` has the 422 with the hash order.)
//   5. Q441: a zstd frame of 1 raw block (the package tar) and 65,536 blocks of 128 KiB of zeros (8 GiB unpacked, 262 KB packed). The Worker must stop the decoding at the limit:
//      with no limit the case runs into its timeout. Same 422.
import { mkdirSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import { zstdCompressSync, constants } from 'node:zlib';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tar } from './mk-bundle.mjs';
import { rocHash } from './blake3.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const dir = join(here, '..', 'cases', 'archive', 'pu38-zero-run');
const window = join(here, '..', 'cases', 'archive', 'pu38-window');
const SEMVER = 'https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst';
const enc = (s) => Buffer.from(s, 'utf8');
const pkgHeader = `## A made package of slice 111.\npackage\n\t[\n\t\tZeta,\n\t\tAlpha,\n\t]\n\t{\n\t\tsemver: "${SEMVER}",\n\t}\n`;
const mod = (name) => `${name} :: [].{\n\tx : U64\n\tx = 1\n}\n`;
const members = [{ path: 'main.roc', data: pkgHeader }, { path: 'Zeta.roc', data: mod('Zeta') }, { path: 'Alpha.roc', data: mod('Alpha') }, { path: 'targets/x64mac/libhost.a', data: 'not a target of a package' }];
// A window of 1 MiB (windowLog 20), so the frame is inside the 8 MiB limit of row 3.
const z = (b) => zstdCompressSync(b, { params: { [constants.ZSTD_c_compressionLevel]: 3, [constants.ZSTD_c_windowLog]: 20 } });
const MiB32 = 32 * 1048576;

const inMember = z(tar([...members, { path: 'data/zeros.bin', data: Buffer.alloc(MiB32) }]));
const afterEnd = z(tar(members, { after: Buffer.alloc(MiB32) }));
const LIMIT = 536870912; // Q441, Q737: 512 MiB (the limit of roc)
const L = tar(members).length;
const atLimit = z(tar(members, { after: Buffer.alloc(LIMIT - L) }));
const overOne = z(tar(members, { after: Buffer.alloc(LIMIT - L + 1) }));
// A frame by hand: window 128 KiB (descriptor 0x38), one raw block of the tar, then RLE blocks of 128 KiB of the byte 0.
function bomb(blocks) {
  const t = tar(members);
  const parts = [Buffer.from([0x28, 0xb5, 0x2f, 0xfd, 0x00, 0x38])];
  const hdr = (n, type, last) => { const h = (n << 3) | (type << 1) | last; return Buffer.from([h & 255, (h >> 8) & 255, (h >> 16) & 255]); };
  parts.push(hdr(t.length, 0, 0), t);
  for (let i = 0; i < blocks; i++) parts.push(hdr(131072, 1, i === blocks - 1 ? 1 : 0), Buffer.from([0]));
  return Buffer.concat(parts);
}
const bombed = bomb(65536);
const detail = `the unpacked archive has more than ${LIMIT} bytes`;
const refused = { status: 422, problem: { type: '/errors/not-a-candidate', detail } };
const items = [['1.0.0', inMember], ['1.0.1', afterEnd], ['1.0.2', atLimit], ['1.0.3', overOne, refused], ['1.0.4', bombed, refused]];

// The good answer: the line of pu38-window request 1 with the hash and the size of this asset.
const wire = JSON.parse(readFileSync(join(window, 'expect', 'responses.jsonl'), 'utf8').split('\n')[0]);
rmSync(dir, { recursive: true, force: true });
const reqs = [], exps = [], log = [];
for (const [tag, asset, refusal] of items) {
  const hash = rocHash(asset);
  const url = `https://github.com/t/zero/releases/download/${tag}/${hash}.tar.zst`;
  const f = join(dir, 'github', 'github.com', 't', 'zero', 'releases', 'download', tag, `${hash}.tar.zst`);
  mkdirSync(dirname(f), { recursive: true });
  writeFileSync(f, asset);
  reqs.push(JSON.stringify({ method: 'GET', path: `/archive?url=${encodeURIComponent(url)}` }));
  log.push(`GET ${url}`);
  exps.push(JSON.stringify(refusal ?? { ...wire, json: { ...wire.json, hash, size: asset.length } }));
  console.log(`${tag}: ${asset.length} bytes packed, hash ${hash}`);
}
mkdirSync(join(dir, 'expect'), { recursive: true });
writeFileSync(join(dir, 'requests.jsonl'), `${reqs.join('\n')}\n`);
writeFileSync(join(dir, 'expect', 'responses.jsonl'), `${exps.join('\n')}\n`);
writeFileSync(join(dir, 'expect', 'github.log'), `${log.join('\n')}\n`);
writeFileSync(join(dir, 'rules'), 'R-PU38 R-PU6 R-AP21\n');
writeFileSync(join(dir, 'app'), 'archive\n');
writeFileSync(join(dir, 'timeout'), '60\n'); // the zeros past the limit are decoded up to the limit (about 537 MB each)
