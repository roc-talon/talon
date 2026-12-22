platform "acme-mpf"
	requires {
		[Model : model] for init! : () => model,
		update! : Str, U64 => {},
		render! : Str => Str,
	}
	exposes [Std]
	packages {}
	provides [main_for_host!]
	targets: {
		inputs_dir: "targets/",
		wasm32: { inputs: ["host.o", app] },
		x64musl: { inputs: ["host.o", app] },
	}
