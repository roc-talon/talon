// Ties of the 16-bit pre-release code of R-IK5, with the model of research/semver-key/key.mjs (tested there against roc-semver's rule).
import * as K from '../semver-key/key.mjs';
const parse = K.parse, key = K.toKey ?? K.key;
for (const l of [['1.2.0-rc1', '1.2.0-rc2', '1.2.0-rc10', '1.2.0-rc.1', '1.2.0-rc.2'], ['1.2.0-RC1', '1.2.0-rc1'], ['1.2.0-alpha1', '1.2.0-alpine'], ['1.2.0-pre1', '1.2.0-preview'], ['1.2.0-nightly.20261130', '1.2.0-nightly.20261201'], ['1.2.0-4094', '1.2.0-4095', '1.2.0-9999']])
  console.log(l.map((t) => t + ' ' + BigInt.asUintN(64, BigInt((() => { const k = key(parse ? parse(t) : t); return k.key ?? k; })())).toString(16)).join('\n'), '\n');
