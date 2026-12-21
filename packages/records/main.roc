## The API types of the registry and their JSON codecs (Registry 4, 5, 5.1; Design 6.1, R-PK7; slice 104). Pure Roc: no `Fx`, no clock. One dependency: `roc-semver` by its release URL (slice 329a, `VersionPrefix`; the same release as the CLI, the Worker and the site).
## It builds and passes its tests on both nightlies, `ROC_TAG` and `ROC_TAG_WORKER` (R-PK7, TESTING.md TW28, TW31).
## The CLI does not use it yet (PLAN G16, Design Q68). The records of `compat.db` are not here.
package
	[
		About,
		Account,
		Artifact,
		Audit,
		Closure,
		Code,
		Compat,
		DerivedName,
		Id,
		Index,
		ModuleDocs,
		Move,
		Problem,
		Release,
		Short,
		Sorted,
		Tlog,
		Toolchain,
		VersionPrefix,
		Work,
		Yank,
	]
	{
		semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst",
	}
