Slice 277a, test agent tools (2026-12-02).

gen_cases.py <root> stand|final writes the given/ and fx/ files of the L2 cases roc/sf1 to sf6 and proxy/sf7, sf8.
How the expected files of sf1, sf3, sf5 and sf8 were made (no twin code exists, so UPDATE=1 cannot bake them):
 1. gen_cases.py .tmp/sfcases-stand stand      the twin is a plain stand-in nightly (id ...-38a302a)
 2. UPDATE=1 CASES=.tmp/sfcases-stand tests/commands/run.sh <case>
 3. sed 's/2026-10-14-38a302a/2026-10-14-38a3029-safe/g' on the baked files (the tag, the asset name and the temp dir names become the twin form)
 4. by hand: the note line of Q277-9 (sf1, sf3, sf5), no default write in sf3 (stdout, calls.log, tree.diff)
sf2, sf6, sf7 are written by hand from the design (the texts are TW24 proposals); sf4 is baked from the code of today (a guard).
