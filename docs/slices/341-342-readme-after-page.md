# Slices 341 and 342: an open tab survives a deploy, and the page does not wait for the README

Phase: site. Status: done on 2026-12-23 (tests, texts and a correction of the e2e tests approved by the user). Live since 2026-12-23 (site version 8b213946). Design question: Q743 (section 6, accepted by the user on 2026-12-23).

The user, 2026-12-23: "all of the package's page except the README should render normally if the README is not rendered into HTML yet, and the rendered readme should load in when it's done".

**Proposal: two slices.** They share only `Load.roc`. Neither changes the shape of `Api.Pkg`, so the order is free. A goes first: it repairs the message that the user saw.

| Slice | Content | Rules | Size (Guess) |
| --- | --- | --- | --- |
| A = 341 | An open tab after a deploy | S-113 to S-117 | 90 lines of code, 100 of tests. Browser only |
| B = 342 | The README after the page | S-118 to S-125 | 200 lines of code, 300 of tests (many e2e checks of slice 325 change) |

S-112 is the highest id in `docs/`, `site/` and `research/` (Run, grep).

Marks: **Run** = tried on 2026-12-23. **Read** = in the source. **Guess** = not proved; the slice must check it. Scripts of the runs: `.tmp/slice-readme/`.

## 1. What is wrong

"This is a problem on our side" did not come from the wait for the README, as far as the runs show: 0 of 108 packages fail with the current client, 9 of 9 with the old one (Run, `.tmp/err500/`). The wait is a second, separate fault.

| # | Fact | Mark |
| --- | --- | --- |
| F1 | `pkg!` waits for `compat!`, then `readme!` (GET to GitHub, at most 5 s, then the parse), for the HTML and for `/api/packages/...` | Read |
| F2 | The Cache API is separate for each data centre. A README is cold there at the first view in 24 h, so on a quiet site many views are cold | Read (slice 325); "many" is a Guess |
| F3 | A parse that kills its request gives 5xx, and the client shows the same "problem on our side" text. After slice B it cannot hit the page | Read |
| F4 | The deploy changed the **type** of `Api.Pkg.readme` (`Try(Str, [Missing])` to `Api.Readme`). It did not add the field | Read, git |
| F5 | `Json.parse` ignores an added field, and an absent `Try(_, [Missing])` field is `Err(Missing)`. A removed required field or `{"Shown":..}` for a `Str` is an error. **The tag text `"Absent"` decodes as a `Str`**: wrong data with no error | Run |
| F6 | `Load.problem` maps `HttpErr(Decode(_))` to `Broken`; its title is "The registry does not answer" | Read |
| F7 | **Old JSON for a new client is a real second case.** After a "deploy", a default `fetch` got the old JSON from the browser cache; `cache: "reload"` got the new JSON and replaced the kept one. The window is 60 s + 600 s | Run (Chrome, for the 60 s part) |
| F8 | Boink has `Http.web({ cache: Reload })`, `Io.load!`/`store!` with `Stored.session`, `Router.load!`, `ctx.port_send!` and `app.onPort`. It has no build id, no version check and no reload after a deploy | Read: core 0.0.7 and its JS; the guide only at 0.0.5 |
| F9 | `Router.load!` is `location.assign`. With `#x` in the current URL it loads **nothing**. With a page in the browser cache it shows the **old** page and asks no server. `location.reload()` asks the server, and keeps the `#` and the history length | Read, Run |
| F10 | `/_boink/boot.js` has no hash and is `no-cache`. So old HTML from the browser cache starts the **new** client, with an old seed. A build id in the flags would then name the wrong client | Read |
| F11 | `Response.after(work)` runs after the response, under `ctx.waitUntil`, for at most 30 s | Read |
| F12 | `robots.txt` has `Disallow: /api/`, so a crawler that runs JavaScript may not fetch a README below `/api/` | Read |

## 2. Slice A: an open tab after a deploy

### 2.1 Options

| Option | For | Against |
| --- | --- | --- |
| **1. Act on a decode failure** (chosen): ask again past the browser cache, then one reload | No server change. Repairs both cases (old client, old JSON). No reload when the shapes fit. Two live versions do no harm when the shapes fit | Does not see a change that still decodes (F5) |
| 2. The build id in the query; the Worker refuses another build | Sees each deploy | Each deploy reloads each open tab. While two versions are live, good pages are refused. The flags can name the wrong build (F10) |
| 3. The build id in a response header; the client compares | Data still shows | A cached answer has an old header (F7), and F10. Needs option 1 too, for the answer that does not decode |

### 2.2 Rules

| Id | Rule |
| --- | --- |
| S-113 | An `/api/` answer of 200 that does not decode is asked for one more time with the fetch cache mode `reload`. If that decodes, it is shown |
| S-114 | If the second answer also does not decode, the tab does one full load of the current URL (`location.reload()`), which is the target of the click: the router pushed it before the request |
| S-115 | Loop guard: at most one such load in 60 s for each tab. The time is in `sessionStorage` (`talon.reload`), written before the load. If the storage cannot be read or written, there is no automatic load |
| S-116 | On `/search`, text that is typed and not in the URL yet goes into the URL (`Router.replace!`) before the load |
| S-117 | A decode failure never says that the registry does not answer. Texts: 2.4 |

### 2.3 Flow and types

```
 click -> router pushes the URL -> Load.ask!(path)
   200, decodes ----------------------------> page
   200, bad -> again, cache: reload
        decodes ----------------------------> page           (old JSON, F7)
        bad -> guard free?
             yes -> store the time -> NewVersion -> port "reload" -> location.reload()
             no  -> Outdated: text and button                 (no loop)
```

```roc
# Api.roc. The two new tags are made only in the browser.
Problem : [Offline, Broken, Absent, NewVersion, Outdated]

# Load.roc
last_load : Stored(I64)                                  # Stored.session("talon.reload", Codec.json({}))
may_reload : Try(I64, [None]), I64 -> Bool               # none; 60 s old or more; or later than now
unreadable! : Io(s) => Try(Api.Problem, [Canceled])      # NewVersion or Outdated
ask! : Str, Io(s) => Try(Try(a, Api.Problem), [Canceled])
	where [a.Json.Encodable(err), a.Json.Parseable([InvalidJson(Str)])]
```

These signatures, with bodies, pass `roc check` against core 0.0.7 (Run). `home!`, `found!` and `pkg!` use `ask!`.

| Part | Change |
| --- | --- |
| `Layout.boink` | One effect. Its key says if the entry of the current URL is `Failed(NewVersion)`. It does S-116, then `ctx.port_send!("reload", "")` |
| `shell/site.js` | `app.onPort("reload", () => location.reload())`. `window.app` exists only after the mount, so the script waits for it. The click listener also handles `[data-reload]`, so the button needs no port. If the browser blocks `sessionStorage`, Boink 0.0.7 never answers a read (Run), so `site.js` puts an object there that gives an error |

### 2.4 Output (proposal for the review)

| Problem | Title | Text | Button |
| --- | --- | --- | --- |
| `NewVersion` | The site has a new version | The page loads again now. | Load the page again |
| `Outdated` | The site has a new version | This tab could not read the answer. Load the page again. If this text stays, try again in a minute. | Load the page again |
| `Broken`, `Offline` | as now | as now | Try again |

### 2.5 While two versions are live

| Client | Answer | Result |
| --- | --- | --- |
| Any | A shape that fits | The page, no reload |
| Old | New shape | One reload, then the new client |
| New | Old shape, from the browser cache | The second request repairs it |
| New | Old shape, from an old Worker | One reload; the data is then in the HTML. If it fails again in 60 s: `Outdated` |

### 2.6 What this cannot repair

- **Tabs that are open before slice A is live.** Their client has none of this code. They keep the wrong text until the user reloads. The server cannot make them reload.
- A change that decodes but means something else (F5). A tab from before 2026-12-22 can show the word "Absent" as the README. Review rule: do not change the type of a field from or to `Str` under the same name.
- Letters typed between the start of the reload and the new page (Guess: less than 0.5 s), text in the header field outside `/search`, and the focus in the field.

### 2.7 Tests

| Layer | Case | Rule |
| --- | --- | --- |
| Unit | `Load.may_reload`: none; 59,999 ms; 60,000 ms; a time later than now | S-115 |
| Unit | `Load.problem`: 404, 503, network, timeout as before | S-117 |
| E2E, `route()` with a body of another shape | Bad one time, then good: the page shows, the same document, 2 requests | S-113 |
| | Always bad, click on a package: exactly 1 new document, at the target URL, and the page shows (its data is in the HTML) | S-114 |
| | The same with `#versions` in the URL: a load happens, the `#` stays | S-114 |
| | A second failure in 60 s: no load, the `Outdated` text; the button loads | S-115 |
| | `sessionStorage` blocked: no automatic load | S-115 |
| | Search: type, bad answers: after the load the URL and the field have the text | S-116 |
| | No text "registry does not answer" in any of these; 503 still has it | S-117 |
| E2E, a server with cached JSON | Old JSON in the browser cache: repaired with no reload | S-113 |
| By hand, before the deploy | `.tmp/err500/nav.mjs` with the build of slice A as the old client and changed JSON | all |

Mutants: no guard; the time stored after the load; the second request without `Reload`; `assign` for `reload`.

## 3. Slice B: the README after the page

### 3.1 Options

| Option | For | Against |
| --- | --- | --- |
| **1. The page reads only the cache. A miss starts the job after the response, and the browser asks a README route** (chosen) | The page never waits. A view with no JavaScript also starts the job. A parse that dies cannot hurt the page | One more request on a cold view |
| 2. Only the route does the job | Simpler | With no JavaScript the README never comes. If the visitor leaves, the job can be cut and leave a marker that later says "too large" |
| 3. Stream the HTML | One request | `Html.render` and the flags are whole texts, and the CSP has no inline script. It does not help client navigation |
| 4. The page waits a short time (300 ms) | More cold pages have the README | Each cold page is slower. The user asked for no wait |

### 3.2 Rules

| Id | Rule |
| --- | --- |
| S-118 | `/packages/...` and `/api/packages/...` never ask GitHub and never parse. They read the Cache API one time. `Shown`, `Absent` and `TooBig` are in the HTML and the JSON as now. Everything else is `Loading` with `cache-control: no-store` |
| S-119 | The job (GET, guard, parse, put) runs only in `Response.after`. The request that finds nothing first puts `Fetching(now)`, then answers, then does the job. A redirect carries its job too |
| S-120 | Markers. `Fetching`: 10 s, then a new job is allowed. `Started`: as in 325 section 4.6 (60 s old: `TooBig`; gone after 600 s). `Failed` is now kept, for 10 s, so that waiting readers do not all ask GitHub again |
| S-121 | `GET /api/readme/packages/{owner}/{repo}[/{shown}]` gives `Api.Readme`. While a marker waits, it reads the cache each 250 ms, at most 20 times, then answers `Loading`. If it finds nothing, it starts the job as in S-119 and answers `Loading` at once. No such package: 404. `Loading` and `Failed` are `no-store`; the others have the page's `cache-control` |
| S-122 | On `Loading` the browser asks this route at once, then after 0.5, 1, 2, 4, 8, 15, 15 and 15 s. It stops at the first answer that is not `Loading`. An error counts as `Loading`, but S-113 to S-115 apply, and `NewVersion` or `Outdated` ends the requests: else a tab could load again each minute. After the last one: `Failed`. The waits are 60.5 s, so a parse that died ends as "too large" |
| S-123 | Navigation away cancels the task and keeps nothing. A return asks again. A result stays in the model for the visit |
| S-124 | Place: the README section keeps a height of one window while it loads, only with JavaScript, so that what follows starts below the first screen. If the URL has `#readme-...`, the page goes to it one time when the README comes. A `role="status"` element, there from the start, says that the README loads and that it is loaded. The focus does not move |
| S-125 | `robots.txt` gets `Allow: /api/readme/` before `Disallow: /api/` |

Changed from 325: S-92 (`Failed` is not kept; the page asks GitHub), S-101 (texts), 4.6 (the first view waits; other views wait 500 ms).

### 3.3 Flow

```
 GET page or /api/packages             browser                 GET /api/readme/packages/...
   read cache                             |                       read cache
   Done(ok)  -> README in the answer      |                       Done    -> answer
   Wait      -> Loading                   |                       Wait    -> each 250 ms, 5 s -> answer
   nothing   -> put Fetching              |                       nothing -> put Fetching,
             -> answer: Loading --------> ask the route --------->           Loading, then the job
             -> after: the job            ^      |
                GET, guard                +------+ Loading: wait, ask again
                put Started, parse
                put Done
```

| Case | Result |
| --- | --- |
| Many readers | One job for each data centre and tag. Two requests that miss in the same few ms both do it: harmless |
| No JavaScript, cold | The page with the description, the link to GitHub and "Reload the page". The job runs, so the reload has the README |
| Crawler, cold | The same HTML. One that runs JavaScript can get the README (S-125). Its next visit has it only if the cache of that data centre is still warm |
| The parse dies in `after` | The visitor has the page. The marker gives "too large" after 60 s |
| A new client on an old Worker | The route is 404: it counts as `Loading`, and the next try gets it |

### 3.4 Types and signatures

```roc
# Readme.roc
Kept : [Done(Api.Readme), Fetching(U64), Started(U64)]
seen : Readme.Kept, U64 -> [Show(Api.Readme), Wait, Again]
keep_for : Api.Readme -> Try(U64, [NoKeep])              # Failed: 10

# Registry.roc
Job : { ctx : Readme.Ctx, key : Str }
page_readme! : Str, Catalog.Package, Dict(Str, Str) => { readme : Api.Readme, job : Try(Registry.Job, [NoJob]) }
route_readme! : Str, Catalog.Package, Dict(Str, Str) => { readme : Api.Readme, job : Try(Registry.Job, [NoJob]) }
run_job! : Registry.Job => {}

# server.roc: Data gets `job`
with_job : Response, Try(Registry.Job, [NoJob]) -> Response      # Response.after

# Load.roc
waits : List(U64)
readme! : Str, Io({}), Writer(Query(Api.Readme, Api.Problem)) => Try({}, [Canceled])

# Layout model: readmes : Query(Api.Readme, Api.Problem). Package: Props : { p : Api.Pkg, readme : Api.Readme }
shown_readme : Api.Readme, Remote(Api.Readme, Api.Problem) -> Api.Readme   # the page's own value wins, if it is not Loading
```

`seen` and the JSON of `Fetching` work, and the old `Kept` type refuses `Fetching`, so an old Worker sees a miss (Run). `rules_version` stays: `Done` does not change. The fragment: `Router.replace!` to the same URL does not work on a first load, because the URL that the server gives the app has no `#` (Run). So the page sends the port `readme`, and `shell/site.js` scrolls to `location.hash`.

### 3.5 Output (proposal; replaces the Q-325-24 texts)

| State | Text |
| --- | --- |
| `Loading`, JavaScript | "The README is loading" |
| `Loading`, no JavaScript | "The README is not ready yet. Reload the page to see it." |
| Status, for a screen reader | "The README is loading", then "The README is loaded", or the title of the stub |
| `Failed` | "The README could not be loaded" and a button "Try again" (it removes the entry, so the browser asks again) |
| `TooBig`, `Absent` | as now |

The link to the README on GitHub stays in each stub. "In about a minute" goes away.

### 3.6 Tests

| Layer | Case | Rule |
| --- | --- | --- |
| Unit | `seen`: `Fetching` 9,999 and 10,000 ms; `Started` 59,999 and 60,000 ms; a time later than now; `Done(Failed)` | S-120 |
| Unit | `keep_for(Failed)` is 10; JSON of each `Kept` | S-120 |
| Unit | The sum of `Load.waits` is at least 60,000; `shown_readme`, each pair | S-122 |
| Unit | `Head.robots`: the `Allow` line, only when indexed | S-125 |
| E2E, `fake-readme.mjs` with a delay of 3 s | Cold page: 200 before the README host answers, `Loading`, `no-store`, Versions and Dependencies there. Then the README shows in the same document, with no reload | S-118, S-122 |
| | The same after client navigation | S-118 |
| | Warm page: the README is in the HTML, and the browser does not call the route | S-118 |
| | 5 views at the same time after the marker: 1 GET | S-119 |
| | JavaScript off: the text, then a reload has the README | S-119 |
| | 500: `Failed`, 1 GET for all readers in 10 s; "Try again" after that gets the README | S-120 |
| | Leave in the load: no more requests, no console error; back: the README | S-123 |
| | `#readme-install` on a cold page is in view at the end; layout shift below 0.1; the focus stays; axe on `Loading` | S-124 |
| E2E, test build with no guard | A parse that dies: the page is 200, and the open page says "too large" after about 60 s with no reload | S-120, S-122 |

Slice 325 checks that change: `keep_for` and `seen` in `ReadmeTest.roc`; E1 to E12, which need a warm-up through the route; E6, E10 and E13. The e2e run gets longer than its limit of 280 s if the marker section is in the same run (Guess).

Mutants: the job before the response; no `Fetching`; `Failed` kept 24 h; the page `Loading` with `max-age`; the task not canceled.

## 4. The test results (`compat!`) block the page in the same way

Yes (Read). They are kept for 5 minutes only. On a miss the page waits for `/v1/toolchains` (at most 15 s) and for up to 13 versions, 6 at a time, at most 5 s for each group: 30 s at worst. The usual cost is small: 12 live packages took 96 to 479 ms at the first request and 36 to 200 ms at the second (Run; the first time includes the connection, and the parts were not measured alone). It is **not** in this slice: Q743-3.

## 5. Risks

| Risk | Answer |
| --- | --- |
| `after` does not run when the visitor closes the connection early (Guess: it runs) | `Fetching` ends after 10 s, and the next view starts again. Check it on staging |
| The browser reaches another data centre than the page did | The route finds nothing and starts its own job |
| A cold page has no README for a crawler | S-125, and Q743-2 |
| Old HTML with a new client (F10): the seed does not decode, so the page loads its data again | Already so today. S-113 to S-115 cover the request |
| `cache: "reload"` in Safari and Firefox | It is in the Fetch standard; tried only in Chrome |
| More client code (the JSON reader for a bare `Api.Readme`) | Measure the wasm. `Api.Pkg` has the same reader (Guess: small) |

## 6. Questions for the user (Q743: all three recommendations accepted on 2026-12-23)

| Id | Question | Recommendation |
| --- | --- | --- |
| Q743-1 | When does an open tab reload: only when it cannot read an answer, or after each deploy? | Only when it cannot read an answer. A deploy that changes no shape then disturbs nobody. The cost: an old tab can keep an old look, and F5 |
| Q743-2 | A README is cold again in each data centre each 24 h. Do we move the READMEs to KV, which is one store for all? Then only the first view of a release is cold, also for crawlers | Not now. Log the misses for a week after slice B, then decide |
| Q743-3 | Do the test results get the same treatment (the page first, the results after)? | Yes, as the slice after B. It can use the same pattern |

## 7. Out of scope

KV for READMEs, `compat!`, a push of new versions to open tabs, the hash of `boot.js` (Boink), a deploy.
