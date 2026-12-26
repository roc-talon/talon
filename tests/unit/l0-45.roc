app [main!] { lib: "../../cli/lib/main.roc" }

# l0 driver 45: `roc test` runs the `expect`s of the unit modules that it imports. Slice 347 (docs/slices/347-want-query.md, Design Q748): WantslotTest checks the candidates of a want
# (`PickIndex.want_candidates`) and the stop of a want `owner/repo` with only prefixed packages (`Index.want_prefixed`). Its own driver: until the code has the 2 new names, only this driver does not compile.
# Each unit module of this dir is imported by exactly one driver (`scripts/test.sh` checks it).

import WantslotTest

main! = |_args| Ok({})
