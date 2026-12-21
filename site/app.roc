app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.6/roc-boink-core-4k6t2mV6VJa2EHiX437H6XcTXjmYvdkMEwtn8fDq5Qpc.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.6/roc-boink-html-2GnUHY4F6u7S8DHn1ezwwzo6ec2WE9SKMk9SmGNFtkU2.tar.zst",
	lib: "lib/main.roc",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.6/roc-boink-web-DyozR6SwEz32TkZkLuc3KbpQC6DtBkQb1ddNP9eHdNFu.tar.zst",
	roc: "nightly-2026-12-16-0107675",
}

## The browser half. The Worker (server.roc) renders the same Routes.view from the same flags.
import core.App
import core.View
import core.Ctx
import core.Template
import Routes

Model : Routes.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Routes.init!(flags, ctx)

view : View(Model)
view = Routes.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Routes.ops
