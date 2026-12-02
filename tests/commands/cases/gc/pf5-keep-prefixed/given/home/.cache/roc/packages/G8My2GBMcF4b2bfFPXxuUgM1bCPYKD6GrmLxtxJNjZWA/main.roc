platform ""
	requires {
		[Store : st] for main : Engine.Program(st)
	}
	exposes [Engine, Web]
	packages { engine: "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/engine-AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst" }
	provides {
		"roc_engine_init": init_for_host,
	}
