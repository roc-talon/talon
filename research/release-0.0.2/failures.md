# tln 0.0.2: tests that fail after Help.version = "0.0.2"

Counts: L2 582, L3 5. check, fmt, selftest, l0, w0 pass.

Logs: .work/logs/l2.log, .work/logs/l3.log. L3 had 5 failed, 19 skipped, 95 passed.

| Layer | Test / case | File | Failing diff lines | Reason |
|---|---|---|---|---|
| L2 | audit/ad10-redirect-host | tests/commands/cases/audit/ad10-redirect-host | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad11-redirect-none | tests/commands/cases/audit/ad11-redirect-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad12-archive-gone | tests/commands/cases/audit/ad12-archive-gone | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad13-guard-gone | tests/commands/cases/audit/ad13-guard-gone | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad17-real-clock-age | tests/commands/cases/audit/ad17-real-clock-age | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad1-direct | tests/commands/cases/audit/ad1-direct | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad2-direct-clean | tests/commands/cases/audit/ad2-direct-clean | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/ad9-guard | tests/commands/cases/audit/ad9-guard | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au13-successor-fix | tests/commands/cases/audit/au13-successor-fix | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au1-findings | tests/commands/cases/audit/au1-findings | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au1-tool | tests/commands/cases/audit/au1-tool | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au3-clean | tests/commands/cases/audit/au3-clean | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au3-warnings | tests/commands/cases/audit/au3-warnings | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au4-not-indexed | tests/commands/cases/audit/au4-not-indexed | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | audit/au9-ignore | tests/commands/cases/audit/au9-ignore | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | bot/b11-renew | tests/commands/cases/bot/b11-renew | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b12-renew-twice | tests/commands/cases/bot/b12-renew-twice | -tln: error[rejected]: the registry http://127.0.0.1:9 refused the OIDC token of this run (/errors/unauthenticated): D. Check that the run is the workflow of BOT_WORKFLOW_REF on the default branch of  | tln version text (User-Agent / --version) |
| L2 | bot/b13-sweep-incomplete | tests/commands/cases/bot/b13-sweep-incomplete | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b14-sweep-incomplete-twice | tests/commands/cases/bot/b14-sweep-incomplete-twice | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b15-done | tests/commands/cases/bot/b15-done | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b16-chunks | tests/commands/cases/bot/b16-chunks | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b17-refused | tests/commands/cases/bot/b17-refused | -tln: error[rejected]: the registry http://127.0.0.1:9 refused the OIDC token of this run (/errors/forbidden): D. Check that the run is the workflow of BOT_WORKFLOW_REF on the default branch of BOT_RE | tln version text (User-Agent / --version) |
| L2 | bot/b18-no-answer | tests/commands/cases/bot/b18-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (no answer). The bot stops, and the next run starts again. \| +tln: error[network] | tln version text (User-Agent / --version) |
| L2 | bot/b1-sweep | tests/commands/cases/bot/b1-sweep | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b21-registry-path | tests/commands/cases/bot/b21-registry-path | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | bot/b22-read-retry | tests/commands/cases/bot/b22-read-retry | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b23-read-no-answer | tests/commands/cases/bot/b23-read-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 did not take the get sweeps nightly-2026-10-29-aaaaaaa after 4 requests (no answer). The bot stops, and the next run starts again. \| +tln: error[n | tln version text (User-Agent / --version) |
| L2 | bot/b24-read-refused | tests/commands/cases/bot/b24-read-refused | -tln: error[rejected]: the registry http://127.0.0.1:9 refused the get sweeps nightly-2026-10-29-aaaaaaa (/errors/not-found): D. The bot stops. This is a fault of the bot or of the registry data, not  | tln version text (User-Agent / --version) |
| L2 | bot/b25-artifact-404 | tests/commands/cases/bot/b25-artifact-404 | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b26-artifact-503 | tests/commands/cases/bot/b26-artifact-503 | -tln: error[network]: the registry http://127.0.0.1:9 did not take the get artifact 3JF3sEqM796hk5WFqA6EtmEwJQ9quALszsfJyvXNQKy3 after 4 requests (503). The bot stops, and the next run starts again. \| | tln version text (User-Agent / --version) |
| L2 | bot/b27-list-no-nightly | tests/commands/cases/bot/b27-list-no-nightly | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | bot/b28-stats | tests/commands/cases/bot/b28-stats | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b29-stats-bad-time | tests/commands/cases/bot/b29-stats-bad-time | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b2-sweep-only | tests/commands/cases/bot/b2-sweep-only | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b30-stats-audit | tests/commands/cases/bot/b30-stats-audit | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b31-stats-no-fact | tests/commands/cases/bot/b31-stats-no-fact | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b32-stats-stop | tests/commands/cases/bot/b32-stats-stop | -tln: error[rejected]: the registry http://127.0.0.1:9 refused the OIDC token of this run (/errors/unauthenticated): D. Check that the run is the workflow of BOT_WORKFLOW_REF on the default branch of  | tln version text (User-Agent / --version) |
| L2 | bot/b33-stats-install-fails | tests/commands/cases/bot/b33-stats-install-fails | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b34-stats-install-signal | tests/commands/cases/bot/b34-stats-install-signal | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b35-stats-install-no-start | tests/commands/cases/bot/b35-stats-install-no-start | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b3-audit | tests/commands/cases/bot/b3-audit | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b5-no-fact | tests/commands/cases/bot/b5-no-fact | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b6-retry | tests/commands/cases/bot/b6-retry | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b7-no-release | tests/commands/cases/bot/b7-no-release | +tln: error[network]: the registry http://127.0.0.1:9 did not take the put nightly-2026-10-29-aaaaaaa after 4 requests (599). The bot stops, and the next run starts again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | bot/b8-find-tags | tests/commands/cases/bot/b8-find-tags | -  User-Agent: tln/0.0.1 \| -http_send GET http://127.0.0.1:8/token?api-version=2.0&audience=http%3A%2F%2F127.0.0.1%3A9 timeout=20 | tln version text (User-Agent / --version) |
| L2 | bot/b9-list-fails | tests/commands/cases/bot/b9-list-fails | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-no-user | tests/commands/cases/channels/ch07-no-user | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-pin-atleast | tests/commands/cases/channels/ch07-pin-atleast | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-pin-download | tests/commands/cases/channels/ch07-pin-download | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-pin-download-atleast | tests/commands/cases/channels/ch07-pin-download-atleast | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-pin-exact | tests/commands/cases/channels/ch07-pin-exact | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch07-pin-warn | tests/commands/cases/channels/ch07-pin-warn | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch08-bare-nightly | tests/commands/cases/channels/ch08-bare-nightly | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch08-named-latest | tests/commands/cases/channels/ch08-named-latest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch08-step | tests/commands/cases/channels/ch08-step | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch08-step-name | tests/commands/cases/channels/ch08-step-name | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch10-gate-first | tests/commands/cases/channels/ch10-gate-first | -tln: error[input]: $PROJECT/p/talon.toml:6: this project needs tln >=999.0.0, this is tln 0.0.1. Run: tln tool update talon \| +tln: error[input]: $PROJECT/p/talon.toml:6: this project needs tln >=999 | tln version text (User-Agent / --version) |
| L2 | channels/ch10-update-bad | tests/commands/cases/channels/ch10-update-bad | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch10-update-skip | tests/commands/cases/channels/ch10-update-skip | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch11-builtin-free | tests/commands/cases/channels/ch11-builtin-free | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch11-install | tests/commands/cases/channels/ch11-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch11-no-default | tests/commands/cases/channels/ch11-no-default | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch11-switch-off | tests/commands/cases/channels/ch11-switch-off | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch11-young | tests/commands/cases/channels/ch11-young | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add | tests/commands/cases/channels/ch12-add | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-conflict | tests/commands/cases/channels/ch12-add-conflict | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-forms | tests/commands/cases/channels/ch12-add-forms | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-given | tests/commands/cases/channels/ch12-add-given | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-json | tests/commands/cases/channels/ch12-add-json | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-noasset | tests/commands/cases/channels/ch12-add-noasset | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-nobuild | tests/commands/cases/channels/ch12-add-nobuild | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-page1 | tests/commands/cases/channels/ch12-add-page1 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch12-add-prefix | tests/commands/cases/channels/ch12-add-prefix | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch14-use-ref | tests/commands/cases/channels/ch14-use-ref | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-update | tests/commands/cases/channels/ch15-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-update-switch | tests/commands/cases/channels/ch15-update-switch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-upgrade | tests/commands/cases/channels/ch15-upgrade | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-upgrade-fallback | tests/commands/cases/channels/ch15-upgrade-fallback | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-upgrade-switch | tests/commands/cases/channels/ch15-upgrade-switch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch15-upgrade-young | tests/commands/cases/channels/ch15-upgrade-young | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | channels/ch16-registry-set | tests/commands/cases/channels/ch16-registry-set | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | closure/cl1-flow | tests/commands/cases/closure/cl1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | closure/cl2-chain | tests/commands/cases/closure/cl2-chain | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | closure/cl3-frozen-none | tests/commands/cases/closure/cl3-frozen-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | closure/cl4-frozen-age | tests/commands/cases/closure/cl4-frozen-age | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | consent/dl1-resolve | tests/commands/cases/consent/dl1-resolve | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | consent/dl2-verify-workspace | tests/commands/cases/consent/dl2-verify-workspace | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | consent/dl3-rank4 | tests/commands/cases/consent/dl3-rank4 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | consent/dl4-rank4-exclude | tests/commands/cases/consent/dl4-rank4-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | evidence/ev3-summary | tests/commands/cases/evidence/ev3-summary | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | evidence/ev4-baseline-note | tests/commands/cases/evidence/ev4-baseline-note | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | fetch/fe-flow | tests/commands/cases/fetch/fe-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | fetch/fe-flows | tests/commands/cases/fetch/fe-flows | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | fetch/fe-none | tests/commands/cases/fetch/fe-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | gaps/g1-slice009 | tests/commands/cases/gaps/g1-slice009 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | gate/tf10-install | tests/commands/cases/gate/tf10-install | -tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln >=999.0.0, this is tln 0.0.1. Run: tln tool update talon \| +tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln > | tln version text (User-Agent / --version) |
| L2 | gate/tf10-proxy | tests/commands/cases/gate/tf10-proxy | -tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln >=999.0.0, this is tln 0.0.1. Run: tln tool update talon \| -tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln > | tln version text (User-Agent / --version) |
| L2 | gate/tf10-run | tests/commands/cases/gate/tf10-run | -tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln >=999.0.0, this is tln 0.0.1. Run: tln tool update talon \| +tln: error[input]: $PROJECT/out/talon.toml:2: this project needs tln > | tln version text (User-Agent / --version) |
| L2 | gate/tf10-update-talon | tests/commands/cases/gate/tf10-update-talon | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | index/di-list-flow | tests/commands/cases/index/di-list-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | index/rg3-token-sources | tests/commands/cases/index/rg3-token-sources | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it1-app | tests/commands/cases/init/it1-app | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it2-platform | tests/commands/cases/init/it2-platform | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it3-platform-moved | tests/commands/cases/init/it3-platform-moved | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it4-nocompiler | tests/commands/cases/init/it4-nocompiler | -+        run: curl -fsSL https://github.com/roc-talon/talon/releases/download/v0.0.1/install.sh \| sh -s -- --yes --version 0.0.1 \| ++        run: curl -fsSL https://github.com/roc-talon/talon/release | tln version text (User-Agent / --version) |
| L2 | init/it5-version | tests/commands/cases/init/it5-version | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it6b-exclude-young-move | tests/commands/cases/init/it6b-exclude-young-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | init/it6-exclude | tests/commands/cases/init/it6-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | install/in1-flow | tests/commands/cases/install/in1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | install/in2-nocompiler | tests/commands/cases/install/in2-nocompiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ladder/bs1-build-skip | tests/commands/cases/ladder/bs1-build-skip | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ladder/bs2-build-skip-verify | tests/commands/cases/ladder/bs2-build-skip-verify | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ladder/bs3-build-record | tests/commands/cases/ladder/bs3-build-record | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ladder/ld-ladder-flow | tests/commands/cases/ladder/ld-ladder-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ladder/ld-no-check-refuse | tests/commands/cases/ladder/ld-no-check-refuse | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp10-no-key | tests/commands/cases/logproof/lp10-no-key | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp11-bad-env | tests/commands/cases/logproof/lp11-bad-env | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp11b-bad-config | tests/commands/cases/logproof/lp11b-bad-config | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp11c-trimmed-env | tests/commands/cases/logproof/lp11c-trimmed-env | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp11d-trimmed-config | tests/commands/cases/logproof/lp11d-trimmed-config | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp11e-space-inside | tests/commands/cases/logproof/lp11e-space-inside | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp12-dry-run-json | tests/commands/cases/logproof/lp12-dry-run-json | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp13-kept-values | tests/commands/cases/logproof/lp13-kept-values | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp15-url-differs | tests/commands/cases/logproof/lp15-url-differs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16b-tool-entry-differs | tests/commands/cases/logproof/lp16b-tool-entry-differs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16c-tool-not-included | tests/commands/cases/logproof/lp16c-tool-not-included | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16d-x | tests/commands/cases/logproof/lp16d-x | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16e-takeover | tests/commands/cases/logproof/lp16e-takeover | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16f-takeover-entry-differs | tests/commands/cases/logproof/lp16f-takeover-entry-differs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16g-takeover-other-hash | tests/commands/cases/logproof/lp16g-takeover-other-hash | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp16-tool | tests/commands/cases/logproof/lp16-tool | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17b-compiler-entry-differs | tests/commands/cases/logproof/lp17b-compiler-entry-differs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17c-compiler-not-included | tests/commands/cases/logproof/lp17c-compiler-not-included | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17-compiler | tests/commands/cases/logproof/lp17-compiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17d-roc-update | tests/commands/cases/logproof/lp17d-roc-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17e-other-target | tests/commands/cases/logproof/lp17e-other-target | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp17f-duplicate-row | tests/commands/cases/logproof/lp17f-duplicate-row | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp1-add-proof | tests/commands/cases/logproof/lp1-add-proof | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp2-kept-copies | tests/commands/cases/logproof/lp2-kept-copies | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp3-bad-signature | tests/commands/cases/logproof/lp3-bad-signature | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp4-entry-differs | tests/commands/cases/logproof/lp4-entry-differs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp5-tile-tampered | tests/commands/cases/logproof/lp5-tile-tampered | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp6b-behind-four-reads | tests/commands/cases/logproof/lp6b-behind-four-reads | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp6-behind | tests/commands/cases/logproof/lp6-behind | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp7b-tile-missing | tests/commands/cases/logproof/lp7b-tile-missing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp7-no-answer | tests/commands/cases/logproof/lp7-no-answer | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | logproof/lp8-fork | tests/commands/cases/logproof/lp8-fork | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | move/mv10-retries | tests/commands/cases/move/mv10-retries | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | move/mv11-retries-exhausted | tests/commands/cases/move/mv11-retries-exhausted | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer 4 times: no answer in 20 s. The move may be done. Run the command again. \| -tln: error[network]: the registry http | tln version text (User-Agent / --version) |
| L2 | move/mv12-registry-no-answer | tests/commands/cases/move/mv12-registry-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer: no answer in 20 s. \| -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 500: D. | tln version text (User-Agent / --version) |
| L2 | move/mv13-registry-flag | tests/commands/cases/move/mv13-registry-flag | +tln: error[network]: the registry http://127.0.0.1:9 (--registry) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | move/mv14-case-fold | tests/commands/cases/move/mv14-case-fold | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | move/mv15-read-not-retried | tests/commands/cases/move/mv15-read-not-retried | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 503: D. \| -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 503: D. | tln version text (User-Agent / --version) |
| L2 | move/mv1-set | tests/commands/cases/move/mv1-set | +{"schema":1,"command":"move","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | move/mv2-offer | tests/commands/cases/move/mv2-offer | +{"schema":1,"command":"move","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | move/mv3-undo | tests/commands/cases/move/mv3-undo | +{"schema":1,"command":"move","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | move/mv5-guard | tests/commands/cases/move/mv5-guard | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | move/mv6-refused | tests/commands/cases/move/mv6-refused | +{"schema":1,"command":"move","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | move/mv7-undo-holder | tests/commands/cases/move/mv7-undo-holder | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | move/mv8-token-refused | tests/commands/cases/move/mv8-token-refused | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | move/mv9-renew-401 | tests/commands/cases/move/mv9-renew-401 | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | moves/hm1-noninteractive | tests/commands/cases/moves/hm1-noninteractive | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | moves/hm2-interactive | tests/commands/cases/moves/hm2-interactive | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | moves/hm3-budget | tests/commands/cases/moves/hm3-budget | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | norank/nr1-order | tests/commands/cases/norank/nr1-order | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | norank/nr2-exclude | tests/commands/cases/norank/nr2-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | outdated/od1-table | tests/commands/cases/outdated/od1-table | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | outdated/od2-edges | tests/commands/cases/outdated/od2-edges | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | outdated/od3-exclude | tests/commands/cases/outdated/od3-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | patch/pa1-flow | tests/commands/cases/patch/pa1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | patch/pa2-resolve | tests/commands/cases/patch/pa2-resolve | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | patch/pa3-buildfail | tests/commands/cases/patch/pa3-buildfail | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | patch/pa4-base-missing | tests/commands/cases/patch/pa4-base-missing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | path/pt2-exclude | tests/commands/cases/path/pt2-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | path/pt3-nightly-switch | tests/commands/cases/path/pt3-nightly-switch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/dm1-domain | tests/commands/cases/probe/dm1-domain | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/lp1-loop | tests/commands/cases/probe/lp1-loop | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/lp2-fetch | tests/commands/cases/probe/lp2-fetch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pb1-ladder | tests/commands/cases/probe/pb1-ladder | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pb2-verify | tests/commands/cases/probe/pb2-verify | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pb3-bundle-no-project | tests/commands/cases/probe/pb3-bundle-no-project | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pc1-targets | tests/commands/cases/probe/pc1-targets | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pc2-range | tests/commands/cases/probe/pc2-range | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pc3-exclude | tests/commands/cases/probe/pc3-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pc4-range-facts | tests/commands/cases/probe/pc4-range-facts | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pd1-downloads | tests/commands/cases/probe/pd1-downloads | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/pn1-nocompiler | tests/commands/cases/probe/pn1-nocompiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/ps10-share-cap | tests/commands/cases/probe/ps10-share-cap | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | probe/ps12-share-totals-warning | tests/commands/cases/probe/ps12-share-totals-warning | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | probe/ps13-share-4xx-stops | tests/commands/cases/probe/ps13-share-4xx-stops | -tln: error[internal]: the registry http://127.0.0.1:9 refused the request (/errors/bad-request): D. This is a fault of tln 0.0.1 or a version skew. \| +tln: error[network]: the registry http://127.0.0 | tln version text (User-Agent / --version) |
| L2 | probe/ps14-share-after-12 | tests/commands/cases/probe/ps14-share-after-12 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/ps2-share-send | tests/commands/cases/probe/ps2-share-send | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | probe/ps3-share-guard | tests/commands/cases/probe/ps3-share-guard | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | probe/ps4-share-answers | tests/commands/cases/probe/ps4-share-answers | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 503: the registry is busy. \| -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer: no a | tln version text (User-Agent / --version) |
| L2 | probe/ps5-share-batches | tests/commands/cases/probe/ps5-share-batches | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 503: the registry is busy. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the an | tln version text (User-Agent / --version) |
| L2 | probe/ps6-share-no-share-json | tests/commands/cases/probe/ps6-share-no-share-json | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | probe/ps7-share-file-faults | tests/commands/cases/probe/ps7-share-file-faults | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/ps8-share-command | tests/commands/cases/probe/ps8-share-command | +tln: error[network]: the registry http://127.0.0.1:9 (config.toml) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | probe/ps9-share-command-fails | tests/commands/cases/probe/ps9-share-command-fails | -tln: error[network]: the registry http://127.0.0.1:9 (config.toml) answered 503: the registry is busy. \| +tln: error[network]: the registry http://127.0.0.1:9 (config.toml) answered 599: the answer i | tln version text (User-Agent / --version) |
| L2 | probe/sc1-scan | tests/commands/cases/probe/sc1-scan | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/sm8-no-compiler | tests/commands/cases/probe/sm8-no-compiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/un1-units | tests/commands/cases/probe/un1-units | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | probe/un3-verify-units | tests/commands/cases/probe/un3-verify-units | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | prompt/nm11-alias-stops | tests/commands/cases/prompt/nm11-alias-stops | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | proxy/px1-flow | tests/commands/cases/proxy/px1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | proxy/px2-install | tests/commands/cases/proxy/px2-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | proxy/px5-no-rank | tests/commands/cases/proxy/px5-no-rank | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt10-bin-dry-run | tests/commands/cases/ptool/pt10-bin-dry-run | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt14-bin-none | tests/commands/cases/ptool/pt14-bin-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt15-keep-unknown | tests/commands/cases/ptool/pt15-keep-unknown | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt16-keep-subkey | tests/commands/cases/ptool/pt16-keep-subkey | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt1-add | tests/commands/cases/ptool/pt1-add | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt2-install | tests/commands/cases/ptool/pt2-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt3-move | tests/commands/cases/ptool/pt3-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt5b-exclude-config | tests/commands/cases/ptool/pt5b-exclude-config | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt5c-exclude-hidden | tests/commands/cases/ptool/pt5c-exclude-hidden | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt5-exclude | tests/commands/cases/ptool/pt5-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt6-bin-lock | tests/commands/cases/ptool/pt6-bin-lock | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt7b-bin-no-gh | tests/commands/cases/ptool/pt7b-bin-no-gh | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt7-bin-skip | tests/commands/cases/ptool/pt7-bin-skip | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt8-bin-update | tests/commands/cases/ptool/pt8-bin-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | ptool/pt9-bin-digest | tests/commands/cases/ptool/pt9-bin-digest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu10-flags | tests/commands/cases/publish/pu10-flags | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu11-token-refused | tests/commands/cases/publish/pu11-token-refused | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu12-renew-twice | tests/commands/cases/publish/pu12-renew-twice | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu13-db-busy | tests/commands/cases/publish/pu13-db-busy | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu14-no-queue-send | tests/commands/cases/publish/pu14-no-queue-send | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu15-over-500 | tests/commands/cases/publish/pu15-over-500 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu16-no-previous | tests/commands/cases/publish/pu16-no-previous | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu17-no-compiler | tests/commands/cases/publish/pu17-no-compiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu18-pin-installed | tests/commands/cases/publish/pu18-pin-installed | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu19-bump-less | tests/commands/cases/publish/pu19-bump-less | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu1-publish-ok | tests/commands/cases/publish/pu1-publish-ok | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu20-bump-pass | tests/commands/cases/publish/pu20-bump-pass | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu21-bump-failed | tests/commands/cases/publish/pu21-bump-failed | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu22-bump-unreadable | tests/commands/cases/publish/pu22-bump-unreadable | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu23-bump-timeout | tests/commands/cases/publish/pu23-bump-timeout | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu24-group-read-fails | tests/commands/cases/publish/pu24-group-read-fails | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu25-pin-download | tests/commands/cases/publish/pu25-pin-download | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu26-default-roc-missing | tests/commands/cases/publish/pu26-default-roc-missing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu27-range-none | tests/commands/cases/publish/pu27-range-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu28-pin-download-default-set | tests/commands/cases/publish/pu28-pin-download-default-set | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu29-range-download | tests/commands/cases/publish/pu29-range-download | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu2-no-facts | tests/commands/cases/publish/pu2-no-facts | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu30-repository-changed | tests/commands/cases/publish/pu30-repository-changed | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu4-no-release | tests/commands/cases/publish/pu4-no-release | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu5-compat-too-new | tests/commands/cases/publish/pu5-compat-too-new | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu6-retries | tests/commands/cases/publish/pu6-retries | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu7-retries-exhausted | tests/commands/cases/publish/pu7-retries-exhausted | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 502 (/errors/upstream) 4 times. Try again later. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | publish/pu8-renew-401 | tests/commands/cases/publish/pu8-renew-401 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/pu9-refused | tests/commands/cases/publish/pu9-refused | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | publish/rg9-publish-no-answer | tests/commands/cases/publish/rg9-publish-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer 4 times: no answer in 20 s. The publish may be done. Run the command again. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-closure | tests/commands/cases/registry/ad35-add-closure | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-ingest-429 | tests/commands/cases/registry/ad35-add-ingest-429 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-latest | tests/commands/cases/registry/ad35-add-latest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-nomatch | tests/commands/cases/registry/ad35-add-nomatch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-real-clock | tests/commands/cases/registry/ad35-add-real-clock | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-series | tests/commands/cases/registry/ad35-add-series | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-add-two-groups | tests/commands/cases/registry/ad35-add-two-groups | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-ingest | tests/commands/cases/registry/ad35-ingest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-known | tests/commands/cases/registry/ad35-known | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-no-curl | tests/commands/cases/registry/ad35-no-curl | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-no-ingested | tests/commands/cases/registry/ad35-no-ingested | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-other-answers | tests/commands/cases/registry/ad35-other-answers | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-rate-limited | tests/commands/cases/registry/ad35-rate-limited | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-selector | tests/commands/cases/registry/ad35-selector | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-still-404 | tests/commands/cases/registry/ad35-still-404 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad35-stop-cases | tests/commands/cases/registry/ad35-stop-cases | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad36-add-snapshot | tests/commands/cases/registry/ad36-add-snapshot | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ad36-snapshot | tests/commands/cases/registry/ad36-snapshot | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al2-install-query | tests/commands/cases/registry/al2-install-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al2-update-query | tests/commands/cases/registry/al2-update-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al2-update-window | tests/commands/cases/registry/al2-update-window | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al2-upgrade-query | tests/commands/cases/registry/al2-upgrade-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al2-verify-query | tests/commands/cases/registry/al2-verify-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al4-shared-order | tests/commands/cases/registry/al4-shared-order | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/al8-closure-facts | tests/commands/cases/registry/al8-closure-facts | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap16-second-query | tests/commands/cases/registry/ap16-second-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap17-closure-index | tests/commands/cases/registry/ap17-closure-index | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap18-closure-log-size | tests/commands/cases/registry/ap18-closure-log-size | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap19-log-snapshot | tests/commands/cases/registry/ap19-log-snapshot | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap20-closure-errors | tests/commands/cases/registry/ap20-closure-errors | -tln: error[internal]: the registry http://127.0.0.1:9 refused the request (/errors/bad-request): groups is not a list. This is a fault of tln 0.0.1 or a version skew. \| +tln: error[internal]: the reg | tln version text (User-Agent / --version) |
| L2 | registry/ap24-read-cache | tests/commands/cases/registry/ap24-read-cache | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap28-no-curl | tests/commands/cases/registry/ap28-no-curl | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap28-other-answers | tests/commands/cases/registry/ap28-other-answers | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap28-rate-limited | tests/commands/cases/registry/ap28-rate-limited | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap28-unknown-values | tests/commands/cases/registry/ap28-unknown-values | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap28-update-unknown | tests/commands/cases/registry/ap28-update-unknown | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap30-held-move-notes | tests/commands/cases/registry/ap30-held-move-notes | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap30-outdated-notes | tests/commands/cases/registry/ap30-outdated-notes | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap30-update-error-notes | tests/commands/cases/registry/ap30-update-error-notes | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap30-update-notes | tests/commands/cases/registry/ap30-update-notes | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap30-upgrade-notes | tests/commands/cases/registry/ap30-upgrade-notes | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ap5-toolchain-rows | tests/commands/cases/registry/ap5-toolchain-rows | -tln: error[internal]: the registry http://127.0.0.1:13 refused the request (/errors/bad-request): after is not a number. This is a fault of tln 0.0.1 or a version skew. \| +tln: error[internal]: the r | tln version text (User-Agent / --version) |
| L2 | registry/au7-consent-refused-no-warning | tests/commands/cases/registry/au7-consent-refused-no-warning | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-failed-no-warning | tests/commands/cases/registry/au7-failed-no-warning | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-held-move | tests/commands/cases/registry/au7-held-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-ignore | tests/commands/cases/registry/au7-ignore | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-install-warnings | tests/commands/cases/registry/au7-install-warnings | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-no-finding | tests/commands/cases/registry/au7-no-finding | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-transitive | tests/commands/cases/registry/au7-transitive | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-verify-failed-no-warning | tests/commands/cases/registry/au7-verify-failed-no-warning | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/au7-write-conflict-no-warning | tests/commands/cases/registry/au7-write-conflict-no-warning | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cm7-why-flag | tests/commands/cases/registry/cm7-why-flag | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cm7-why-pins | tests/commands/cases/registry/cm7-why-pins | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cm7-why-pin-unset | tests/commands/cases/registry/cm7-why-pin-unset | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cm7-why-registry | tests/commands/cases/registry/cm7-why-registry | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-held-offer | tests/commands/cases/registry/cv1-held-offer | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-held-pick | tests/commands/cases/registry/cv1-held-pick | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-outdated-query | tests/commands/cases/registry/cv1-outdated-query | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-proxy-range | tests/commands/cases/registry/cv1-proxy-range | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-registry-nightlies | tests/commands/cases/registry/cv1-registry-nightlies | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-roc-default | tests/commands/cases/registry/cv1-roc-default | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-roc-install-unread | tests/commands/cases/registry/cv1-roc-install-unread | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-roc-use | tests/commands/cases/registry/cv1-roc-use | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-upgrade-free | tests/commands/cases/registry/cv1-upgrade-free | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/cv1-upgrade-unread | tests/commands/cases/registry/cv1-upgrade-unread | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/di1-install-no-free | tests/commands/cases/registry/di1-install-no-free | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/dt3-update-range-log | tests/commands/cases/registry/dt3-update-range-log | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/e6-add-first-read | tests/commands/cases/registry/e6-add-first-read | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef1-rank2-free | tests/commands/cases/registry/ef1-rank2-free | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef1-rank2-held | tests/commands/cases/registry/ef1-rank2-held | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef1-rank2-ladder | tests/commands/cases/registry/ef1-rank2-ladder | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef1-rank2-verify | tests/commands/cases/registry/ef1-rank2-verify | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef3-bot-author | tests/commands/cases/registry/ef3-bot-author | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef3-note-tuple | tests/commands/cases/registry/ef3-note-tuple | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ef3-note-verify | tests/commands/cases/registry/ef3-note-verify | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ep15-epoch-no-probe | tests/commands/cases/registry/ep15-epoch-no-probe | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/fe10-install-404 | tests/commands/cases/registry/fe10-install-404 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/in1-init-version | tests/commands/cases/registry/in1-init-version | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/in2-init-no-release | tests/commands/cases/registry/in2-init-no-release | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/in3-init-package | tests/commands/cases/registry/in3-init-package | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ix6-offline-groups | tests/commands/cases/registry/ix6-offline-groups | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/ix6-offline-registry | tests/commands/cases/registry/ix6-offline-registry | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc10-install-no-note | tests/commands/cases/registry/oc10-install-no-note | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc11-failed-no-note | tests/commands/cases/registry/oc11-failed-no-note | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc1-update-recreate | tests/commands/cases/registry/oc1-update-recreate | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc2-update-transfer | tests/commands/cases/registry/oc2-update-transfer | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc3-event-before | tests/commands/cases/registry/oc3-event-before | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc4-outdated | tests/commands/cases/registry/oc4-outdated | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc5-upgrade | tests/commands/cases/registry/oc5-upgrade | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc6-update-named | tests/commands/cases/registry/oc6-update-named | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc8-two-aliases | tests/commands/cases/registry/oc8-two-aliases | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/oc9-platform | tests/commands/cases/registry/oc9-platform | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/of6-online-count-series | tests/commands/cases/registry/of6-online-count-series | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/op8-add-exact-direct-online | tests/commands/cases/registry/op8-add-exact-direct-online | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/pb3-outdated-runs | tests/commands/cases/registry/pb3-outdated-runs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg2-config-direct | tests/commands/cases/registry/rg2-config-direct | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg2-default-registry | tests/commands/cases/registry/rg2-default-registry | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg2-example-add-short | tests/commands/cases/registry/rg2-example-add-short | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg4-guard | tests/commands/cases/registry/rg4-guard | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-add-full-down | tests/commands/cases/registry/rg9-add-full-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-closure-429 | tests/commands/cases/registry/rg9-closure-429 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-closure-503 | tests/commands/cases/registry/rg9-closure-503 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-default-down | tests/commands/cases/registry/rg9-default-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-install-note | tests/commands/cases/registry/rg9-install-note | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-later-down | tests/commands/cases/registry/rg9-later-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-list-then-closure | tests/commands/cases/registry/rg9-list-then-closure | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-login-down | tests/commands/cases/registry/rg9-login-down | -Open http://127.0.0.1:8/login/device \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-logout-down | tests/commands/cases/registry/rg9-logout-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-outdated-note | tests/commands/cases/registry/rg9-outdated-note | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-set-down | tests/commands/cases/registry/rg9-set-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-short-down | tests/commands/cases/registry/rg9-short-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-toolchains-down | tests/commands/cases/registry/rg9-toolchains-down | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/rg9-upgrade-list-then-closure | tests/commands/cases/registry/rg9-upgrade-list-then-closure | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa1-add-moved | tests/commands/cases/registry/sa1-add-moved | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa2-add-moved-withdrawn | tests/commands/cases/registry/sa2-add-moved-withdrawn | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa3-add-missing-successor | tests/commands/cases/registry/sa3-add-missing-successor | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa4-add-yanked-no-successor | tests/commands/cases/registry/sa4-add-yanked-no-successor | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa5-add-selector-moved | tests/commands/cases/registry/sa5-add-selector-moved | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sa7-install-names-moved | tests/commands/cases/registry/sa7-install-names-moved | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sc3-tool-install | tests/commands/cases/registry/sc3-tool-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sc3-tool-nomatch | tests/commands/cases/registry/sc3-tool-nomatch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sc4-x-nomatch | tests/commands/cases/registry/sc4-x-nomatch | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sc4-x-registry | tests/commands/cases/registry/sc4-x-registry | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-bot-fail | tests/commands/cases/registry/sm6-bot-fail | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-bot-fail-update | tests/commands/cases/registry/sm6-bot-fail-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-interval | tests/commands/cases/registry/sm6-interval | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-local-pass | tests/commands/cases/registry/sm6-local-pass | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-other-target | tests/commands/cases/registry/sm6-other-target | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sm6-pass-builds | tests/commands/cases/registry/sm6-pass-builds | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sn6-install-short | tests/commands/cases/registry/sn6-install-short | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sn6-install-short-one | tests/commands/cases/registry/sn6-install-short-one | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sn6-short-names | tests/commands/cases/registry/sn6-short-names | -tln: error[internal]: the registry http://127.0.0.1:9 refused the request (/errors/bad-request): a short value is empty. This is a fault of tln 0.0.1 or a version skew. \| +tln: error[internal]: the r | tln version text (User-Agent / --version) |
| L2 | registry/sn7-short-answers | tests/commands/cases/registry/sn7-short-answers | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/so13-range-none | tests/commands/cases/registry/so13-range-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-held-move-drop | tests/commands/cases/registry/sp24-held-move-drop | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-ingest-held-move | tests/commands/cases/registry/sp24-ingest-held-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-second-epochs | tests/commands/cases/registry/sp24-second-epochs | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-second-epochs-hints | tests/commands/cases/registry/sp24-second-epochs-hints | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-second-evidence | tests/commands/cases/registry/sp24-second-evidence | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/sp24-update-held-move | tests/commands/cases/registry/sp24-update-held-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su11-outdated-successor | tests/commands/cases/registry/su11-outdated-successor | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su12-follow-second-alias | tests/commands/cases/registry/su12-follow-second-alias | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su13-follow-missing | tests/commands/cases/registry/su13-follow-missing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su14-follow-cut | tests/commands/cases/registry/su14-follow-cut | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su1-update-follow | tests/commands/cases/registry/su1-update-follow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su2-upgrade-follow | tests/commands/cases/registry/su2-upgrade-follow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su3-series-limit | tests/commands/cases/registry/su3-series-limit | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su4-named-forms | tests/commands/cases/registry/su4-named-forms | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su5-follow-no-release | tests/commands/cases/registry/su5-follow-no-release | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su6-follow-cycle | tests/commands/cases/registry/su6-follow-cycle | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su7-follow-chain | tests/commands/cases/registry/su7-follow-chain | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/su8-platform-follow | tests/commands/cases/registry/su8-platform-follow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf10-update-held-count | tests/commands/cases/registry/yf10-update-held-count | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf1-update-yanked | tests/commands/cases/registry/yf1-update-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf2-add-yanked | tests/commands/cases/registry/yf2-add-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf3-x-yanked | tests/commands/cases/registry/yf3-x-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf4-update-named-yanked | tests/commands/cases/registry/yf4-update-named-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf5-add-each-yanked | tests/commands/cases/registry/yf5-add-each-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf5b-add-each-yanked-version | tests/commands/cases/registry/yf5b-add-each-yanked-version | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf5c-add-each-withdrawn | tests/commands/cases/registry/yf5c-add-each-withdrawn | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf6-add-named-yanked | tests/commands/cases/registry/yf6-add-named-yanked | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | registry/yf8-add-nomatch-close | tests/commands/cases/registry/yf8-add-nomatch-close | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-exclude-age | tests/commands/cases/resolve/rs-exclude-age | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-exclude-age-none | tests/commands/cases/resolve/rs-exclude-age-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-failures | tests/commands/cases/resolve/rs-failures | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-highest-use | tests/commands/cases/resolve/rs-highest-use | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-install-add-key | tests/commands/cases/resolve/rs-install-add-key | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-new-toml | tests/commands/cases/resolve/rs-new-toml | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-unmanaged | tests/commands/cases/resolve/rs-unmanaged | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-update-scope | tests/commands/cases/resolve/rs-update-scope | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-want-platform | tests/commands/cases/resolve/rs-want-platform | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | resolve/rs-workspace-shared-group | tests/commands/cases/resolve/rs-workspace-shared-group | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/bs1-base | tests/commands/cases/roc/bs1-base | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/bs2-no-pin | tests/commands/cases/roc/bs2-no-pin | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/bs3-range | tests/commands/cases/roc/bs3-range | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/cv1-pins | tests/commands/cases/roc/cv1-pins | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/df1-default | tests/commands/cases/roc/df1-default | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/gi1-install | tests/commands/cases/roc/gi1-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/gi2-zig | tests/commands/cases/roc/gi2-zig | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/gi3-nozon | tests/commands/cases/roc/gi3-nozon | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/gi4-operand | tests/commands/cases/roc/gi4-operand | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/ri1-flow | tests/commands/cases/roc/ri1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/so1-ranks | tests/commands/cases/roc/so1-ranks | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/up1-update | tests/commands/cases/roc/up1-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/up2-exclude | tests/commands/cases/roc/up2-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/up3-project-hint | tests/commands/cases/roc/up3-project-hint | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/us1-use | tests/commands/cases/roc/us1-use | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/us3-step | tests/commands/cases/roc/us3-step | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/us5-both-missing | tests/commands/cases/roc/us5-both-missing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | roc/us6-exclude-steps | tests/commands/cases/roc/us6-exclude-steps | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | run/rn2-words | tests/commands/cases/run/rn2-words | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L2 | setup/st10-no-record | tests/commands/cases/setup/st10-no-record | +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json \| +-{"format":1,"tools":{"foo":{},"talon":{"name":"roc-talon/talon","source":{"kind":"prebuilt","version":"0.0.1","url":"https://github.com | tln version text (User-Agent / --version) |
| L2 | setup/st11-exclude | tests/commands/cases/setup/st11-exclude | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st12-talon-newer-kind | tests/commands/cases/setup/st12-talon-newer-kind | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st1-flow | tests/commands/cases/setup/st1-flow | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st2-copy-fallback | tests/commands/cases/setup/st2-copy-fallback | +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json \| -{"format":1,"tools":{"talon":{"name":"roc-talon/talon","source":{"kind":"prebuilt","version":"0.0.1","url":"https://github.com/roc-talon | tln version text (User-Agent / --version) |
| L2 | setup/st3-gaps | tests/commands/cases/setup/st3-gaps | +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json \| -{"format":1,"tools":{"talon":{"name":"roc-talon/talon","source":{"kind":"prebuilt","version":"0.0.1","url":"https://github.com/roc-talon | tln version text (User-Agent / --version) |
| L2 | setup/st5-talon-entry | tests/commands/cases/setup/st5-talon-entry | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st6-talon-in-file | tests/commands/cases/setup/st6-talon-in-file | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st7-talon-bad | tests/commands/cases/setup/st7-talon-bad | -recorded talon 0.0.1 in $HOME/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st8-first-default | tests/commands/cases/setup/st8-first-default | -recorded talon 0.0.1 in $HOME2/.local/share/talon/tools.json \| +recorded talon 0.0.2 in $HOME2/.local/share/talon/tools.json | tln version text (User-Agent / --version) |
| L2 | setup/st9-stale-recorded | tests/commands/cases/setup/st9-stale-recorded | +recorded talon 0.0.2 in $HOME/.local/share/talon/tools.json \| -{"format":1,"tools":{"foo":{"bin":{"foo":"b1010ec5c8ba8be01cebccf448d07df80dd195912d9970e6601f4b1ad1c8d048"}},"talon":{"name":"roc-talon | tln version text (User-Agent / --version) |
| L2 | share/sh23-login-flow | tests/commands/cases/share/sh23-login-flow | -Open http://127.0.0.1:8/login/device \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh24-login-default-json | tests/commands/cases/share/sh24-login-default-json | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh26-login-declined | tests/commands/cases/share/sh26-login-declined | -Open http://127.0.0.1:8/login/device \| -Open http://127.0.0.1:8/login/device | tln version text (User-Agent / --version) |
| L2 | share/sh27-login-no-answer | tests/commands/cases/share/sh27-login-no-answer | -Open http://127.0.0.1:8/login/device \| -Open http://127.0.0.1:8/login/device | tln version text (User-Agent / --version) |
| L2 | share/sh28-login-errors | tests/commands/cases/share/sh28-login-errors | -{"schema":1,"command":"share login","ok":false,"data":null,"error":{"kind":"rejected","code":20,"message":"the registry http://127.0.0.1:9 refused the login (/errors/unauthenticated): D. Run tln shar | tln version text (User-Agent / --version) |
| L2 | share/sh30-login-no-share-json | tests/commands/cases/share/sh30-login-no-share-json | -Open http://127.0.0.1:8/login/device \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh32-login-quiet | tests/commands/cases/share/sh32-login-quiet | -Open http://127.0.0.1:8/login/device \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh33-logout | tests/commands/cases/share/sh33-logout | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh34-forget-account | tests/commands/cases/share/sh34-forget-account | +{"schema":1,"command":"share forget","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem det | tln version text (User-Agent / --version) |
| L2 | share/sh35-forget-machine | tests/commands/cases/share/sh35-forget-machine | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh37-status-account | tests/commands/cases/share/sh37-status-account | +warning: http://127.0.0.1:9 answered 599 and the answer is not problem details. Check the registry setting. \| +warning: http://127.0.0.1:9 answered 599 and the answer is not problem details. Check th | tln version text (User-Agent / --version) |
| L2 | share/sh38-status-stopped | tests/commands/cases/share/sh38-status-stopped | +warning: http://127.0.0.1:9 answered 599 and the answer is not problem details. Check the registry setting. \| +warning: http://127.0.0.1:9 answered 599 and the answer is not problem details. Check th | tln version text (User-Agent / --version) |
| L2 | share/sh41-status-get-fails | tests/commands/cases/share/sh41-status-get-fails | -warning: the registry http://127.0.0.1:9 gave no answer: no answer in 20 s. Try again later. \| +warning: http://127.0.0.1:9 answered 599 and the answer is not problem details. Check the registry sett | tln version text (User-Agent / --version) |
| L2 | share/sh43-logout-stopped | tests/commands/cases/share/sh43-logout-stopped | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | share/sh45-forget-stopped | tests/commands/cases/share/sh45-forget-stopped | -tln: error[rejected]: the registry http://127.0.0.1:9 refused the account delete (/errors/unauthenticated): D. Run tln share login, and then tln share forget. \| +tln: error[network]: the registry htt | tln version text (User-Agent / --version) |
| L2 | share/sh47-delete-fails | tests/commands/cases/share/sh47-delete-fails | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer: no answer in 20 s. \| -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 502: D. | tln version text (User-Agent / --version) |
| L2 | share/sh49-update-share | tests/commands/cases/share/sh49-update-share | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh50-update-share-off | tests/commands/cases/share/sh50-update-share-off | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh51-send-install | tests/commands/cases/share/sh51-send-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh51-send-outdated | tests/commands/cases/share/sh51-send-outdated | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh51-send-upgrade | tests/commands/cases/share/sh51-send-upgrade | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh51-send-verify | tests/commands/cases/share/sh51-send-verify | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh51-send-why | tests/commands/cases/share/sh51-send-why | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh52-update-share-header | tests/commands/cases/share/sh52-update-share-header | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh57-no-send-exit15 | tests/commands/cases/share/sh57-no-send-exit15 | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh57-send-after-error | tests/commands/cases/share/sh57-send-after-error | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh58-send-upgrade-roc | tests/commands/cases/share/sh58-send-upgrade-roc | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh5-first-skips | tests/commands/cases/share/sh5-first-skips | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh60-ladder-share | tests/commands/cases/share/sh60-ladder-share | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh61-ladder-share-header | tests/commands/cases/share/sh61-ladder-share-header | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh62-no-send-init | tests/commands/cases/share/sh62-no-send-init | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh62-no-send-roc-install | tests/commands/cases/share/sh62-no-send-roc-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh62-no-send-roc-update | tests/commands/cases/share/sh62-no-send-roc-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh70-smoke-build | tests/commands/cases/share/sh70-smoke-build | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh71-smoke-build-skipped | tests/commands/cases/share/sh71-smoke-build-skipped | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh72-smoke-bot-row | tests/commands/cases/share/sh72-smoke-bot-row | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh73-smoke-fail | tests/commands/cases/share/sh73-smoke-fail | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh74-smoke-machine-error | tests/commands/cases/share/sh74-smoke-machine-error | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh75-smoke-off | tests/commands/cases/share/sh75-smoke-off | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh76-smoke-hang | tests/commands/cases/share/sh76-smoke-hang | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh78-smoke-moved-platform | tests/commands/cases/share/sh78-smoke-moved-platform | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | share/sh79-smoke-update | tests/commands/cases/share/sh79-smoke-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | target/tg1-ladder | tests/commands/cases/target/tg1-ladder | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | target/tg2-workspace | tests/commands/cases/target/tg2-workspace | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | target/tg3-constraint | tests/commands/cases/target/tg3-constraint | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/dl1b-denied | tests/commands/cases/tool/dl1b-denied | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/dl1-sweep | tests/commands/cases/tool/dl1-sweep | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/dx1-xtake-windows | tests/commands/cases/tool/dx1-xtake-windows | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/dx2-source-windows | tests/commands/cases/tool/dx2-source-windows | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tc1-order | tests/commands/cases/tool/tc1-order | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tc2-nothing | tests/commands/cases/tool/tc2-nothing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tc3-newest | tests/commands/cases/tool/tc3-newest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tg1-git | tests/commands/cases/tool/tg1-git | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tg2-gitstops | tests/commands/cases/tool/tg2-gitstops | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/th3-self-update-bad-config | tests/commands/cases/tool/th3-self-update-bad-config | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti1-install | tests/commands/cases/tool/ti1-install | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti2-refusals | tests/commands/cases/tool/ti2-refusals | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti3-compiler | tests/commands/cases/tool/ti3-compiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti4-nothing | tests/commands/cases/tool/ti4-nothing | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti5-stale-recorded | tests/commands/cases/tool/ti5-stale-recorded | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti6b-exclude-none | tests/commands/cases/tool/ti6b-exclude-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ti6-exclude | tests/commands/cases/tool/ti6-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tk1-takeover | tests/commands/cases/tool/tk1-takeover | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tk2-takeover-project | tests/commands/cases/tool/tk2-takeover-project | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tk3-takeover-stale | tests/commands/cases/tool/tk3-takeover-stale | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tn4-newer-self-update | tests/commands/cases/tool/tn4-newer-self-update | -updated talon 0.0.1 to 0.3.4 (roc-talon/talon) \| +updated talon 0.0.2 to 0.3.4 (roc-talon/talon) | tln version text (User-Agent / --version) |
| L2 | tool/tr1-rebuild | tests/commands/cases/tool/tr1-rebuild | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tr2-selected | tests/commands/cases/tool/tr2-selected | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts10b-exclude-other | tests/commands/cases/tool/ts10b-exclude-other | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts10c-exclude-current | tests/commands/cases/tool/ts10c-exclude-current | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts10-exclude-talon | tests/commands/cases/tool/ts10-exclude-talon | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts1-update | tests/commands/cases/tool/ts1-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts2-stops | tests/commands/cases/tool/ts2-stops | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts3b-foreign | tests/commands/cases/tool/ts3b-foreign | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts3-nostart | tests/commands/cases/tool/ts3-nostart | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts4-rocforeign | tests/commands/cases/tool/ts4-rocforeign | -updated talon 0.0.1 to 0.3.4 (roc-talon/talon) \| +updated talon 0.0.2 to 0.3.4 (roc-talon/talon) | tln version text (User-Agent / --version) |
| L2 | tool/ts5b-winfresh | tests/commands/cases/tool/ts5b-winfresh | -updated talon 0.0.1 to 0.3.4 (roc-talon/talon) \| +updated talon 0.0.2 to 0.3.4 (roc-talon/talon) | tln version text (User-Agent / --version) |
| L2 | tool/ts5-windows | tests/commands/cases/tool/ts5-windows | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts6-source | tests/commands/cases/tool/ts6-source | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts7-source-nostart | tests/commands/cases/tool/ts7-source-nostart | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts8-attest | tests/commands/cases/tool/ts8-attest | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/ts9-stale-recorded | tests/commands/cases/tool/ts9-stale-recorded | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu1-update | tests/commands/cases/tool/tu1-update | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu2-updatestops | tests/commands/cases/tool/tu2-updatestops | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu3-evidence | tests/commands/cases/tool/tu3-evidence | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu4b-exclude-none | tests/commands/cases/tool/tu4b-exclude-none | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu4c-exclude-keep | tests/commands/cases/tool/tu4c-exclude-keep | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | tool/tu4-exclude | tests/commands/cases/tool/tu4-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | update/au7-direct-held-move | tests/commands/cases/update/au7-direct-held-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | update/au7-direct-offline | tests/commands/cases/update/au7-direct-offline | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | update/au7-direct-series | tests/commands/cases/update/au7-direct-series | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | update/up1-flow | tests/commands/cases/update/up1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | update/up2-exclude | tests/commands/cases/update/up2-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug1-flow | tests/commands/cases/upgrade/ug1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug2-lag | tests/commands/cases/upgrade/ug2-lag | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug3-move | tests/commands/cases/upgrade/ug3-move | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug4-hint-order | tests/commands/cases/upgrade/ug4-hint-order | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug5-exclude | tests/commands/cases/upgrade/ug5-exclude | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ug6-list-once | tests/commands/cases/upgrade/ug6-list-once | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur10-real-clock-age | tests/commands/cases/upgrade/ur10-real-clock-age | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur11-real-clock-nightlies | tests/commands/cases/upgrade/ur11-real-clock-nightlies | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur1-roc | tests/commands/cases/upgrade/ur1-roc | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur2-consent | tests/commands/cases/upgrade/ur2-consent | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur3-list | tests/commands/cases/upgrade/ur3-list | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur4-candidate | tests/commands/cases/upgrade/ur4-candidate | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur5-optional | tests/commands/cases/upgrade/ur5-optional | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur6-moves | tests/commands/cases/upgrade/ur6-moves | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur7-nocompiler | tests/commands/cases/upgrade/ur7-nocompiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur8-exclude-nightly | tests/commands/cases/upgrade/ur8-exclude-nightly | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | upgrade/ur9-no-tuple-run | tests/commands/cases/upgrade/ur9-no-tuple-run | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | verify/au7-direct | tests/commands/cases/verify/au7-direct | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | verify/vf1-flow | tests/commands/cases/verify/vf1-flow | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | verify/vn1-nocompiler | tests/commands/cases/verify/vn1-nocompiler | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | workspace/ws1-closure-keys | tests/commands/cases/workspace/ws1-closure-keys | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | workspace/ws2-verify-members | tests/commands/cases/workspace/ws2-verify-members | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | x/x1-run | tests/commands/cases/x/x1-run | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | x/x2-offline | tests/commands/cases/x/x2-offline | -  User-Agent: tln/0.0.1 \| +  User-Agent: tln/0.0.2 | tln version text (User-Agent / --version) |
| L2 | yank/yk10-retries-exhausted | tests/commands/cases/yank/yk10-retries-exhausted | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer 4 times: no answer in 20 s. The yank may be done. Run the command again. \| -tln: error[network]: the registry http | tln version text (User-Agent / --version) |
| L2 | yank/yk11-registry-no-answer | tests/commands/cases/yank/yk11-registry-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer: no answer in 20 s. \| -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 500: D. | tln version text (User-Agent / --version) |
| L2 | yank/yk12-registry-flag | tests/commands/cases/yank/yk12-registry-flag | +tln: error[network]: the registry http://127.0.0.1:9 (--registry) answered 599: the answer is not problem details. \| -  User-Agent: tln/0.0.1 | tln version text (User-Agent / --version) |
| L2 | yank/yk14-undo-no-answer | tests/commands/cases/yank/yk14-undo-no-answer | -tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) gave no answer 4 times: no answer in 20 s. The undo may be done. Run the command again. \| +tln: error[network]: the registry http | tln version text (User-Agent / --version) |
| L2 | yank/yk1-yank-undo | tests/commands/cases/yank/yk1-yank-undo | +{"schema":1,"command":"yank","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | yank/yk2-same-state | tests/commands/cases/yank/yk2-same-state | +{"schema":1,"command":"yank","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | yank/yk5-no-release | tests/commands/cases/yank/yk5-no-release | +{"schema":1,"command":"yank","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | yank/yk6-token-refused | tests/commands/cases/yank/yk6-token-refused | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | yank/yk7-refused | tests/commands/cases/yank/yk7-refused | +{"schema":1,"command":"yank","ok":false,"data":null,"error":{"kind":"network","code":15,"message":"the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details."," | tln version text (User-Agent / --version) |
| L2 | yank/yk8-renew-401 | tests/commands/cases/yank/yk8-renew-401 | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L2 | yank/yk9-retries | tests/commands/cases/yank/yk9-retries | +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answered 599: the answer is not problem details. \| +tln: error[network]: the registry http://127.0.0.1:9 (TALON_REGISTRY) answere | tln version text (User-Agent / --version) |
| L3 | compilers/px1-proxy | tests/scenarios/compilers/px1-proxy | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L3 | help/q7-version | tests/scenarios/help/q7-version | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |
| L3 | init/it1-platform-version | tests/scenarios/init/it1-platform-version | -+        run: curl -fsSL https://github.com/roc-talon/talon/releases/download/v0.0.1/install.sh \| sh -s -- --yes --version 0.0.1 \| ++        run: curl -fsSL https://github.com/roc-talon/talon/release | tln version text (User-Agent / --version) |
| L3 | setup/st1-setup-real | tests/scenarios/setup/st1-setup-real | -recorded talon 0.0.1 in $WORK/data/talon/tools.json \| +recorded talon 0.0.2 in $WORK/data/talon/tools.json | tln version text (User-Agent / --version) |
| L3 | tools/dl1-linux-keeps-del | tests/scenarios/tools/dl1-linux-keeps-del | -tln 0.0.1 \| +tln 0.0.2 | tln version text (User-Agent / --version) |

## Notes

- Many L2 diffs show missing `http_send`/`sleep` lines after the User-Agent line. The fake Fx matches the request by header text (`User-Agent: tln/0.0.1`), so the stale version makes the fake answer 599 and the command stops early. The root cause is the version text.
- Other places in cli/ where 0.0.1 is the tln version: none. Every other match of `0.0.1` in cli/ is part of `127.0.0.1`. The only tln version is `version` in cli/lib/Help.roc line 8.
- L3 it1-platform-version and st1-setup-real also contain the release URL `v0.0.1/install.sh` and `tln-x64musl` URL in expected output.

## Fix (test agent)

Only the running tln version changed (0.0.1 to 0.0.2). Method: targeted `sed`, no UPDATE=1.

| Pattern | Where |
|---|---|
| `tln/0.0.1` (User-Agent) | tests/commands, tests/scenarios, tests/tools generators |
| `fault of tln 0.0.1`, `this is tln 0.0.1` | expect stderr (bad-request text, TlnGate text) |
| line `tln 0.0.1` (`--version` output) | expect stdout of L2 and 5 L3 scenarios |
| `v0.0.1/install.sh ... --version 0.0.1` | `tln init` ci.yml text in expect (L2 and L3 init/it1) |
| `"talon_version":"0.0.1"` | POST /v1/compat bodies (the running tln) |
| queue column `\t0.0.1\t<date>` | share_queue.tsv given and expect (the queue row holds the running tln version) |
| `recorded talon 0.0.1`, prebuilt `"version":"0.0.1"` + `v0.0.1/tln-x64musl` | `tln setup` expect (L2 setup, L3 setup/st1) |
| `updated talon 0.0.1 to 0.3.4` | tool/tn4, ts4, ts5b expect stdout |

Hand-checked cases:

- ch10-gate-first, gate/tf10-*: the range is `>=999.0.0`, only the "this is tln" text changed. Intent kept.
- tool/tn4-newer-self-update, ts4-rocforeign, ts5b-winfresh: "from" is the running tln; 0.3.4 is still newer. Intent kept.
- setup/st2-copy-fallback, st3-gaps, st9-stale-recorded, st10-no-record: the given tools.json holds a `talon` record that must match the running tln (setup keeps it, no write). Given and expect now say 0.0.2 (also the note in st9 `fx/commands`). Intent kept.
- share/sh79 and the share/probe cases: queue rows of another tln version were not sent; given rows now 0.0.2, so they stay sent.
- Not changed: package/tool/compiler versions, fixture release lists, 127.0.0.1, the `version` argument of pure unit tests in tests/unit (a test of `YankCheck.request` passes "0.0.1" itself; the first sed changed 4 unit files, reverted).

Results: check, fmt, selftest, l0, w0, l3 pass. l2: 819 passed, 4 failed (registry/pf1, pf2, pf4, pf6). These are untracked red tests of slice 264 (docs/slices/264-missing-roc-probe.md) from another agent; they are not from the version bump.
