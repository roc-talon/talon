## The listing cron (slice 271, Design Q651 (H), Q670 Q271-1 to Q271-4; slice 267 section 7). The decisions are in `lib/ReleaseCron.roc` and `lib/Toolchains.roc` (pure, W0).
## The tests are W2: `worker/tests/cases/cron/rc1-*` to `rc4-*`. One run, for each line whose switch is on (the nightlies first):
## 1. One `GET` of `ReleaseCron.list_url(line)` with the App token. A fault, or a status other than 200, is one log line `listing read failed`; the other line goes on.
## 2. For each tag of `ReleaseCron.due_tags` (oldest first): the steps 2, 6, the age and 7 of the PUT (R-AP57, D-DONE, D-ASSET, D-LEAF), with the assets of the list body.
## A tag that gives no row (too young, no asset, rows that are complete) is skipped with no log line. The run is ok.
import pf.Worker
import pf.Request
import pf.Env
import pf.Log
import pf.Time
import lib.ReleaseCron
import lib.Toolchains
import records.Id
import GithubRead
import ToolchainRoutes

ListingCron :: [].{

	run! : Worker.Scheduled => Try({}, [Fault(Str)])
	run! = |_s| {
		now = Time.now_ms!()
		if ReleaseCron.switch_on(setting!("NIGHTLY_LISTING")) {
			line!(Nightlies, now)
		}
		if ReleaseCron.switch_on(setting!("RELEASE_LISTING")) {
			line!(Releases, now)
		}
		Ok({})
	}

	setting! : Str => Try(Str, [NotFound])
	setting! = |name| Env.var!(name).map_err(|_| NotFound)

	## One line: the list read, then each due tag.
	line! : ReleaseCron.Line, U64 => {}
	line! = |line, now| {
		repo = ReleaseCron.repo(line)
		match list!(line) {
			Err(status) => Log.warn!("listing read failed", { repo: repo, status: status })
			Ok(listed) => {
				due = ReleaseCron.due_tags(line, listed.map(|l| { tag: l.tag, draft: l.release.draft, prerelease: l.release.prerelease }))
				for tag in due {
					match listed.find_first(|l| l.tag == tag) {
						Ok(l) => tag!(tag, l.release, now)
						Err(_) => {}
					}
				}
			}
		}
	}

	## The list read. `Err(status)`: the status of the answer, or 0 when there is no answer or the body is not a release list.
	list! : ReleaseCron.Line => Try(List(Toolchains.ListedRelease), U16)
	list! = |line| {
		res = GithubRead.send!(Request.get(ReleaseCron.list_url(line))).map_err(|_| 0)?
		status = res.status()
		if status != 200 {
			return Err(status)
		}
		text = GithubRead.text!(res).map_err(|_| 0)?
		Toolchains.parse_list(text).map_err(|_| 0)
	}

	## One tag: the rows of its id, then the new rows. A fault of D1 is one log line.
	tag! : Str, Toolchains.Release, U64 => {}
	tag! = |tag, release, now| match Id.compiler_id(tag) {
		Err(_) => {}
		Ok(nightly) => match ToolchainRoutes.read_rows!(nightly) {
			Err(_) => Log.warn!("listing row read failed", { tag: tag })
			Ok(rows) => {
				picked = match Toolchains.candidates(tag, release) {
					Ok(all) => all
					Err(_) => []
				}
				writes = match Toolchains.after_rows_at(tag, rows, now) {
					ReadGithub if Toolchains.old_enough(release.published_at, now) => Toolchains.writes_of({ tag, nightly, published_at: release.published_at, now_ms: now, picked })
					AddMissing(found) => match found.first() {
						Ok(first) => Toolchains.writes_of({ tag, nightly, published_at: first.published_at, now_ms: now, picked: Toolchains.missing_only(found, picked) })
						Err(_) => []
					}
					_ => []
				}
				if !writes.is_empty() {
					match ToolchainRoutes.write!(writes, nightly) {
						Ok(_) => {}
						Err(_) => Log.warn!("listing write failed", { tag: tag })
					}
				}
			}
		}
	}
}
