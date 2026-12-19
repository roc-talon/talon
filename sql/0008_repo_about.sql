-- Slice 312a (Registry R-RE28, R-MD1, R-MD7; Design Q721): the description, the topics and the licence of a GitHub repository.
-- repo: the id of the lower-case name (R-IK2), as `repos.repo`. description, license: text or NULL (absent). tags: a JSON array of text, [] for none. time: the time of the last change (ms, R-RE26).
-- Only the reconcile writes it. The withdraw of a repository deletes its rows (slice 312, G7).
CREATE TABLE repo_about (
  repo INTEGER PRIMARY KEY,
  description TEXT,
  tags TEXT NOT NULL,
  license TEXT,
  time INTEGER NOT NULL
) STRICT;

-- R-MD7: one time, so that the next pass of each repository reads the answer in full (a 304 would carry no text). The Worker never sets `repo_etag` by this statement again.
UPDATE repo_checks SET repo_etag = NULL;
