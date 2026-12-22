platform "acme-multi"
	requires {
		[Model : model] for init! : () => model,
		update! : Str, U64 => {},
		render! : Str => Str,
	}
	exposes []
	packages {}
	provides { "roc_init": init_for_host!, "roc_update": update_for_host!, "roc_render": render_for_host! }

## The host calls each value of `requires` (slice 331, Design Q736: the stub app of `tln init --platform` gives each of them).
init_for_host! : I32 => Box(Model)
init_for_host! = |_| Box.box(init!())

update_for_host! : Str, U64 => {}
update_for_host! = |text, n| update!(text, n)

render_for_host! : Str => Str
render_for_host! = |text| render!(text)
