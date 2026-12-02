Slice 277b, test agent tools (2026-12-02).

gen_cases.py <root> stand|final writes the given/ and fx/ files of the L2 cases proxy/sf11 to sf15 and roc/sf16.
fix.py <cases root> turns the baked files of `stand` into the final expected files of the cases that the code of today can bake (sf11, sf13, sf14, sf16, and the calls of sf12).
How the expected files were made (no setting code exists, so UPDATE=1 cannot bake the final form):
 1. gen_cases.py .tmp/sfcases-b-stand stand      the twin is a plain stand-in nightly (S = ...-38a302a), the setting key is a comment
 2. UPDATE=1 CASES=.tmp/sfcases-b-stand tests/commands/run.sh <case>
 3. fix.py .tmp/sfcases-b-stand                  S becomes X-safe, and the by-hand edits of each case (see the comments in fix.py)
 4. gen_cases.py tests/commands/cases final      the final given/ and fx/ (the setting is on, pins are X)
 5. the baked expect/ files of step 3 are copied to tests/commands/cases/<case>/expect/
sf15 run 2 (the roc on PATH) and the texts of sf12 are written by hand (from the calls of proxy/px1-flow run 8 and from the proposed texts).
