-- Slice 321a (Registry R-RE28, R-MD7; Design Q729): the ratings of a repository. A rating is the count of likes that a provider has for the repository (GitHub: `stargazers_count`).
-- repo: the id of the lower-case name (R-IK2), as `repo_about.repo`. provider: the lower-case name of the provider (`github`); an open set, so text (a deviation from R-IK7). count: 0 or more. time: the time of the last change of the count (ms, R-RE26).
-- One row for each repository and provider: a new provider is a row, with no change of the schema. Only the reconcile writes it. The withdraw of a repository deletes all its rows.
-- The table is new: a Worker that does not know it works as before.
CREATE TABLE repo_ratings (
  repo INTEGER NOT NULL,
  provider TEXT NOT NULL,
  count INTEGER NOT NULL CHECK (count >= 0),
  time INTEGER NOT NULL,
  PRIMARY KEY (repo, provider)
) STRICT, WITHOUT ROWID;

-- R-MD7: one time, so that the next pass of each repository reads the answer in full (a 304 carries no count). The Worker never sets `repo_etag` by this statement again.
UPDATE repo_checks SET repo_etag = NULL;
