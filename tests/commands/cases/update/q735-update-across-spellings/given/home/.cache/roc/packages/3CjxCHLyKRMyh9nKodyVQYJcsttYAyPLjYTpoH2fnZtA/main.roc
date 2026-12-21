platform "windows"
	requires {
		main! : () => {}
	}
	exposes [Std]
	packages {}
	provides { "roc_main": main_for_host! }
