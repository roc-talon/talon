import Add
import Args
import Bird
import CacheClean
import CacheGc
import CacheShow
import ChannelCmd
import DelFlow
import Exit
import Fail
import FirstRunFlow
import Fx
import GitDefault
import GitInstall
import Help
import Init
import Install
import Kind
import Ls
import Out
import OutdatedFlow
import PatchFlow
import PathFlow
import ProbeFlow
import ProbeSmokeFlow
import Proxy
import PublishFlow
import MoveFlow
import YankFlow
import Ref
import Remove
import RocInstall
import RocLink
import RocManage
import RocUse
import RunFlow
import Scope
import SetupFlow
import ShareAccountFlow
import ShareFlow
import ShareLogin
import TalonRemove
import TalonRemoveFlow
import TalonUpdate
import TalonUpdateFlow
import ToolGitFlow
import ToolManageFlow
import ToolsFlow
import ToolUpdateFlow
import Update
import Upgrade
import Verify
import Why
import AuditFlow
import XFlow

## The command code of `tln` (direct style, TESTING.md 2.2 part C).
Run :: [].{

	## Runs one `tln` call and gives the exit code. It reads the arguments and the environment from `fx`,
	## parses them (`Args.parse`), prints with `Out`, and chooses the code with `Exit.choose`.
	## Slice 001 has no command that works: a known command prints a failure of kind `Internal`
	## (proposal: `command '<name>' is not built yet`). A parse failure prints with `Out.fail`.
	## `--help`, `help` and `--version` print on stdout with code 0. No command prints the usage on stderr
	## with code 2 (Q7).
	## Slice 050c (R-ST10): on Windows (`Fx.windows!`, not in `calls.log`) `DelFlow.sweep!` runs first, before `args!`, in each start: the help, the version, a parse failure, each command and the `roc` proxy.
	run! : Fx => I32
	run! = |fx| {
		# Slice 050c (R-ST10): each start of `tln` first tries to delete the `.del` files of Windows. `Fx.windows!` is not in `calls.log`, so Linux and macOS start as before.
		if (fx.windows!()) DelFlow.sweep!(fx)
		if (Proxy.is_proxy(fx.program_name!())) Proxy.run!(fx) else Run.tln!(fx)
	}

	## The commands of `tln` (the program name is not `roc`, R-ST8).
	tln! : Fx => I32
	tln! = |fx| {
		words = fx.args!()
		# Slice 262a (R-CM26, R-CM27, Q262-7): `--help`, `-h` and `help <command>` print the text of the command; an unknown word is exit 2 with the hint.
		asked = Help.topic(words)
		# Slice 289 (R-SY26): `tln call --help` is the command `call` (it prints the menu). `tln help call` prints the menu too.
		help_first = words.first() == Ok("help")
		route = if (asked == Key("call") and !help_first) Command else if (asked == NoHelp) Help.route(words) else Help
		match route {
			Help => match asked {
				Unknown(typed) => {
					stop = Args.unknown_stop(typed.split_on(" "), words)
					fail!(fx, { command: stop.typed, json: stop.json, fail: stop.fail })
				}
				Key(key) => {
					fx.out!(if (key == "call") Bird.menu else Help.command(key) ?? Help.usage)
					0
				}
				_ => {
					fx.out!(Help.usage)
					0
				}
			}
			Version => {
				fx.out!("tln ${Help.version}\n")
				0
			}
			Command => match Args.parse(words) {
				# Slice 289 (R-CM26, R-SY26): `--help` wins over a bad flag, so `tln call --bogus --help` prints the menu.
				Err(_) if asked == Key("call") => {
					fx.out!(Bird.menu)
					0
				}
				Err(stop) => fail!(fx, { command: stop.typed, json: stop.json, fail: stop.fail })
				Ok(args) => if args.command.is_empty() {
					fx.err!(Help.usage)
					fx.err!("${Fail.new(Usage, "no command").line()}\n")
					Kind.code(Usage)
				} else if args.command == ["call"] {
					call!(fx, args)
				} else {
					match check_refs(args) {
						Err(failure) => fail!(fx, { command: args.typed, json: args.json, fail: failure })
						Ok({}) => match FirstRunFlow.before!(fx, args) {
							Err(failure) => fail!(fx, { command: args.typed, json: args.json, fail: failure })
							Ok(shown) => dispatch!(shown, args)
						}
					}
				}
			}
		}
	}
}

# The command itself. `fx` is the one that `FirstRunFlow.before!` gave back (`tty!` fixed when it asked the terminal, R-HF1).
# Slice 056 (R-FL12): `Args.parse` allows `--tool` for `install` (`add`), `remove`, `update` and `upgrade` only. These lines are the commands of `[tools]`: their operands are keys.
dispatch! : Fx, Args => I32
dispatch! = |fx, args| if args.options.any(|(name, _)| name == "--tool") and args.command != ["yank"] {
	ToolsFlow.run!(fx, args)
} else if args.command == ["init"] {
	Init.run!(fx, args)
} else if args.command == ["install"] {
	Install.run!(fx, args)
} else if args.command == ["remove"] {
	Remove.run!(fx, args)
} else if args.command == ["update"] {
	Update.run!(fx, args)
} else if args.command == ["upgrade"] {
	Upgrade.run!(fx, args)
} else if args.command == ["verify"] {
	Verify.run!(fx, args)
} else if args.command == ["list"] {
	Ls.run!(fx, args)
} else if args.command == ["why"] {
	Why.run!(fx, args)
} else if args.command == ["audit"] {
	AuditFlow.run!(fx, args)
} else if args.command == ["outdated"] {
	OutdatedFlow.run!(fx, args)
} else if args.command == ["patch"] {
	PatchFlow.run!(fx, args)
} else if args.command == ["probe"] and args.options.any(|(name, _)| name == "--smoke" or name == "--target") {
	ProbeSmokeFlow.run!(fx, args)
} else if args.command == ["probe"] {
	ProbeFlow.run!(fx, args)
} else if args.command == ["publish"] {
	PublishFlow.run!(fx, args)
} else if args.command == ["move"] {
	MoveFlow.run!(fx, args)
} else if args.command == ["yank"] {
	YankFlow.run!(fx, args)
} else if args.command == ["roc", "install"] {
	GitInstall.run!(fx, args)
} else if args.command == ["roc", "link"] {
	RocLink.link!(fx, args)
} else if args.command == ["roc", "list"] {
	RocManage.list!(fx, args)
} else if args.command == ["roc", "default"] {
	GitDefault.run!(fx, args)
} else if args.command == ["roc", "remove"] {
	RocManage.remove!(fx, args)
} else if args.command == ["roc", "update"] {
	RocManage.update!(fx, args)
} else if args.command == ["roc", "use"] {
	RocUse.use!(fx, args)
} else if args.command == ["roc", "channel"] {
	ChannelCmd.run!(fx, args)
} else if args.command == ["cache", "gc"] {
	CacheGc.run!(fx, args)
} else if args.command == ["cache", "clean"] {
	CacheClean.run!(fx, args)
} else if args.command == ["cache", "dir"] {
	CacheShow.dir!(fx, args)
} else if args.command == ["cache", "list"] {
	CacheShow.list!(fx, args)
} else if args.command == ["run"] {
	RunFlow.run!(fx, args, |inner| Run.tln!(inner))
} else if args.command == ["path"] {
	PathFlow.run!(fx, args)
} else if args.command == ["share"] {
	ShareFlow.status!(fx, args)
} else if args.command == ["share", "on"] {
	ShareFlow.on!(fx, args)
} else if args.command == ["share", "off"] {
	ShareFlow.off!(fx, args)
} else if args.command == ["share", "login"] {
	ShareLogin.login!(fx, args)
} else if args.command == ["share", "logout"] {
	ShareAccountFlow.logout!(fx, args)
} else if args.command == ["share", "forget"] {
	ShareAccountFlow.forget!(fx, args)
} else if args.command == ["setup"] {
	SetupFlow.run!(fx, args)
} else if args.command == ["x"] {
	XFlow.run!(fx, args)
} else if args.command == ["tool", "install"] {
	ToolGitFlow.run!(fx, args)
} else if args.command == ["tool", "list"] {
	ToolManageFlow.list!(fx, args)
} else if args.command == ["tool", "remove"] {
	if (TalonRemove.is_target(args)) TalonRemoveFlow.remove!(fx, args) else ToolManageFlow.remove!(fx, args)
} else if args.command == ["tool", "update"] {
	if (TalonUpdate.is_target(args)) TalonUpdateFlow.update!(fx, args) else ToolUpdateFlow.update!(fx, args)
} else if args.command == ["tool", "rebuild"] {
	ToolUpdateFlow.rebuild!(fx, args)
} else {
	fail!(fx, { command: args.typed, json: args.json, fail: Fail.new(Internal, "command '${args.typed}' is not built yet") })
}

# Slice 289 (R-CM28, R-SY25 to R-SY28): `tln call [<word>]`. No word: the menu. One word: the help of that word, as `tln help <word>`. More: exit 2.
call! : Fx, Args => I32
call! = |fx, args| match args.operands {
	[] => {
		fx.out!(Bird.menu)
		0
	}
	[word] => match Help.topic(["help", word]) {
		Key(key) => {
			fx.out!(if (key == "call") Bird.menu else Help.command(key) ?? Help.usage)
			0
		}
		Unknown(typed) => {
			stop = Args.unknown_stop(typed.split_on(" "), [])
			fail!(fx, { command: args.typed, json: args.json, fail: stop.fail })
		}
		_ => {
			fx.out!(Help.usage)
			0
		}
	}
	many => fail!(fx, { command: args.typed, json: args.json, fail: Fail.new(Usage, "tln call takes one word at most, got ${many.len().to_str()}") })
}

# W1 to W4: the checks of the operands that need no file and no index (R-SL13). `probe` is not here (R-SC1:
# its operand can be a path), and `tool`, `x` and `roc` are P1.
check_refs : Args -> Try({}, Fail)
check_refs = |args| {
	commands = ["install", "update", "upgrade", "remove", "why", "patch"]
	# Slice 056: the operands of a line with `--tool` are keys of `[tools]` (`ToolsCmd.read` checks them).
	if !commands.contains(Str.join_with(args.command, " ")) or args.options.any(|(name, _)| name == "--tool") {
		return Ok({})
	}
	scope = Scope.of_command(args.command) ? |_| Fail.new(Internal, "no scope for '${args.typed}'")
	git = args.options.any(|(flag, _)| flag == "--git")
	for operand in args.operands {
		_ = Ref.parse(operand, scope, git)?
	}
	if args.command == ["install"] {
		Add.check_names({ names: args.operands.len(), as_alias: option_value(args, "--as") })
	} else {
		Ok({})
	}
}

# The value of a flag that has one, or `Unset`.
option_value : Args, Str -> Try(Str, [Unset])
option_value = |args, name| match args.options.find_first(|(flag, _)| flag == name) {
	Ok((_, value)) => value
	Err(NotFound) => Err(Unset)
}

# Print a failure with `Out.fail` and give its exit code.
fail! : Fx, { command : Str, json : Bool, fail : Fail } => I32
fail! = |fx, run| {
	shown = Out.fail(run)
	if (!shown.stdout.is_empty()) fx.out!(shown.stdout)
	fx.err!(shown.stderr)
	Exit.choose({ failures: [run.fail], child: Err(NoChild) })
}
