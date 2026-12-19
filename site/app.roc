app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.5/roc-boink-core-DhNXYYKaNor1WdAjncZUSXdfB9WT3QvAUA7RR2xdfqxN.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.5/roc-boink-html-CKxCC8DfKx5jVbbZFozpw2MXhPab92VcFD1WZcsKvn8.tar.zst",
	lib: "lib/main.roc",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.5/roc-boink-web-7Lf5iVosSN4BMTN37mRPtk7FFhxgk6LQiwPdNdjgkcmn.tar.zst",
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
