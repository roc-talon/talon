import lib.Rating

RatingTest :: [].{}

# W0 tests of worker/lib/Rating.roc (slice 321, docs/slices/321-ratings.md A1, A2; Registry R-MD7). The body is the answer of GET /repositories/{id}.

# A body with the members that GitHub gives. GitHub also gives the same number as `watchers_count` and `watchers`: they are not read.
repo = |extra| "{\"id\":600,\"name\":\"lib\",\"full_name\":\"acme/lib\",\"private\":false,\"owner\":{\"login\":\"acme\",\"id\":60}${extra},\"watchers_count\":99,\"forks_count\":98,\"visibility\":\"public\"}"

stars = |json| Rating.count_of(GitHub, repo(",\"stargazers_count\":${json}"))

# A1: the name of the provider.
expect Rating.name(GitHub) == "github"

# A2: the count. 0 is a count, not "none".
expect stars("12") == Ok(12)
expect stars("0") == Ok(0)

# A2: the largest count is U32. One more is no count.
expect stars("4294967295") == Ok(4294967295)
expect stars("4294967296") == Err(None)

# A2: no member, `null`, another type, a negative number, a fraction: no count.
expect Rating.count_of(GitHub, repo("")) == Err(None)
expect stars("null") == Err(None)
expect stars("\"12\"") == Err(None)
expect stars("true") == Err(None)
expect stars("[12]") == Err(None)
expect stars("-1") == Err(None)
expect stars("12.5") == Err(None)

# A2: only the top-level member counts (the answer of a fork has the repository `parent` with its own count).
expect Rating.count_of(GitHub, repo(",\"parent\":{\"stargazers_count\":500}")) == Err(None)
expect Rating.count_of(GitHub, repo(",\"parent\":{\"stargazers_count\":500},\"stargazers_count\":3")) == Ok(3)

# A2: a body that is not a JSON object: no count.
expect ["", "nope", "[]", "null", "5", "{\"stargazers_count\":12"].map(|body| Rating.count_of(GitHub, body)) == List.repeat(Err(None), 6)
