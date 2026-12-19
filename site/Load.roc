import core.Http
import core.Io
import core.Query
import core.Writer
import Api

## The requests of the browser to the routes under `/api/`.
Load :: [].{

	problem : Http.Error -> Api.Problem
	problem = |e| match e {
		HttpErr(Status(res)) => if (res.status == 404) Absent else Broken
		HttpErr(Network(_)) => Offline
		HttpErr(Timeout) => Offline
		_ => Broken
	}

	home! : Str, Io({}), Writer(Query(Api.Home, Api.Problem)) => Try({}, [Canceled])
	home! = |key, io, w| match Http.get("/api/home").send!(io, Http.as_json({})) {
		Err(Canceled) => Err(Canceled)
		answer => {
			at = io.now!()
			w.write!(|c| c.finished(key, answer.map_err(Load.problem), at))
			Ok({})
		}
	}

	found! : Str, Io({}), Writer(Query(Api.Found, Api.Problem)) => Try({}, [Canceled])
	found! = |key, io, w| match Http.get("/api/search${if (key == "?") "" else key}").send!(io, Http.as_json({})) {
		Err(Canceled) => Err(Canceled)
		answer => {
			at = io.now!()
			w.write!(|c| c.finished(key, answer.map_err(Load.problem), at))
			Ok({})
		}
	}

	pkg! : Str, Io({}), Writer(Query(Api.Pkg, Api.Problem)) => Try({}, [Canceled])
	pkg! = |key, io, w| match Http.get("/api${key}").send!(io, Http.as_json({})) {
		Err(Canceled) => Err(Canceled)
		answer => {
			at = io.now!()
			w.write!(|c| c.finished(key, answer.map_err(Load.problem), at))
			Ok({})
		}
	}
}
