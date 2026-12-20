## The ratings of a repository (slice 321, docs/slices/321-ratings.md A1, A2). A rating is the count of likes that a provider has for the repository: one like for each user of the provider. Pure: no effect, no platform import.
## This is the one place that knows a provider: its name, and how to read the count from an answer of it. A new provider is a new tag here, and the call that reads its answer.
## The effects are in the reconcile (`worker/ReconcileCron.roc`) and in the route (`worker/AboutRoutes.roc`). The tests are `worker/tests/unit/RatingTest.roc` (W0) and the cases `r321-*` of `worker/tests/cases/` (W2).
Rating :: [].{

	Provider : [GitHub]

	## A1: the name in the table `repo_ratings` and in the API: `github`.
	name : Rating.Provider -> Str
	name = |provider| match provider {
		GitHub => "github"
	}

	## A2: the count in an answer of the provider about one repository. `GitHub`: the member `stargazers_count` of the body of `GET /repositories/{id}` (the same answer that `About.of_repo` reads).
	## A whole number from 0 to 4,294,967,295 (U32), so the bind to D1 never fails. Anything else (no JSON object, no member, `null`, another type, negative, a fraction, a larger number): `Err(None)`.
	count_of : Rating.Provider, Str -> Try(U64, [None])
	count_of = |provider, body| match provider {
		GitHub => {
			# The reader takes only the top-level member and skips the others. A U32 reader refuses `null`, a text, a flag, a list, a negative number, a fraction and a larger number.
			member : Try({ stargazers_count : U32 }, _)
			member = Json.parse(body)
			match member {
				Ok(m) => Ok(m.stargazers_count.to_u64())
				Err(_) => Err(None)
			}
		}
	}
}
