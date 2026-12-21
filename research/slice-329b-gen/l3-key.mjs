// Slice 329b: the throwaway TEST log key of the L3 scenario cw14-version-prefix (as tests/tools/mk-log.mjs keyOf; node:crypto only).
// Prints the signer text (Worker LOG_KEY, worker/settings.json) and the verifier text (tln TALON_LOG_KEY, given/env). Usage: node l3-key.mjs [name] [seed text]
import { createHash, createPrivateKey, createPublicKey } from "node:crypto";
const sha = (...b) => createHash("sha256").update(Buffer.concat(b.map((x) => Buffer.from(x)))).digest();
const name = process.argv[2] ?? "127.0.0.1:8787/log";
const text = process.argv[3] ?? "talon slice 329b test key L3";
const seed = sha(text);
const priv = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), seed]), format: "der", type: "pkcs8" });
const pub = Buffer.from(createPublicKey(priv).export({ format: "jwk" }).x, "base64url");
const data = Buffer.concat([Buffer.from([1]), pub]);
const id = sha(Buffer.from(name), [10], data).subarray(0, 4).toString("hex");
console.log(`PRIVATE+KEY+${name}+${id}+${Buffer.concat([Buffer.from([1]), seed]).toString("base64")}`);
console.log(`${name}+${id}+${data.toString("base64")}`);
