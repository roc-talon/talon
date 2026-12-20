-- Slice 320 (Registry R-RE29, R-MD1 to R-MD3, R-MD5; Design Q728): the fields of the `package.toml` of a release archive.
-- artifact: the id of the hash (R-IK2), as `artifacts.artifact`. description, license, docs: text or NULL (absent). tags: a JSON array of text, [] for none.
-- The hash covers the file, so a row never changes and has no time. An artifact with no valid field has no row.
-- Only the write batch of an ingest, a publish or a queue job writes it (`IngestRoutes.writes_of`, WHERE NOT EXISTS). The table is new: a Worker that does not know it works as before.
CREATE TABLE artifact_about (
  artifact INTEGER PRIMARY KEY,
  description TEXT,
  tags TEXT NOT NULL,
  license TEXT,
  docs TEXT
) STRICT;
