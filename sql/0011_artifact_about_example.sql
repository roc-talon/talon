-- Slice 322 (Registry R-RE29, R-MD3, R-MD5, R-RE28, R-MD7; Design Q730): the key `module_docs` of the `package.toml` of a release archive, and the GitHub homepage of a repository.
-- artifact_about.module_docs: the URL template of the module docs (rules M1 to M3), or NULL (absent). The key `example` is dropped (Design Q730 (7)): no column. The file name stays (the tests use it).
-- A row of before keeps its values; its new value is NULL. A Worker that does not know the column works as before (its insert names its columns).
ALTER TABLE artifact_about ADD COLUMN module_docs TEXT;

-- H1, H2: repo_about.homepage: the GitHub homepage, cleaned (a `/` at the end), or NULL (absent). Only the reconcile writes it.
ALTER TABLE repo_about ADD COLUMN homepage TEXT;

-- H2, R-MD7: one time, so that the next pass of each repository reads the answer in full (a 304 carries no homepage). The Worker never sets `repo_etag` by this statement again.
UPDATE repo_checks SET repo_etag = NULL;
