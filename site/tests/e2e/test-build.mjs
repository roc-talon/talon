// The test build of E13 (slice 325, 4.6): node test-build.mjs <a copy of site/>. It changes the sources of the copy; then build the copy with its build.sh.
// - No guard: `Readme.fits` lets each text through, so a README can kill its request.
// - A README with the text `wait <n> ms` waits that time between the marker and the parse.
// Never deploy this build. It refuses the site/ that this file is in.
import { readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dir = realpathSync(process.argv[2]);
if (dir === realpathSync(new URL('../..', import.meta.url).pathname)) throw new Error('give a copy of site/, not this one');
const change = (file, from, to) => {
  const text = readFileSync(join(dir, file), 'utf8');
  if (text.split(from).length !== 2) throw new Error(`${file}: not one place with: ${from}`);
  writeFileSync(join(dir, file), text.replace(from, () => to));
};
change('Readme.roc', 'if (Readme.fits(text)) Parse(text) else TooBig', 'Parse(text)');
change('Registry.roc', '\t\t\t\t\t\tReadme.parsed(text, ctx)\n', `\t\t\t\t\t\tafter = text.split_first("wait ").map_ok(|x| x.after) ?? ""
\t\t\t\t\t\tTime.sleep!(U64.from_str(after.split_first(" ms").map_ok(|x| x.before) ?? "") ?? 0)
\t\t\t\t\t\tReadme.parsed(text, ctx)
`);
