-- Slice 280 (Registry R-EM1 to R-EM9; Design Q666): the faults for the email alert and the times of the mails.
CREATE TABLE faults (
  kind TEXT NOT NULL,
  key TEXT NOT NULL,
  first_at INTEGER NOT NULL,
  last_at INTEGER NOT NULL,
  count INTEGER NOT NULL,
  detail TEXT NOT NULL,
  PRIMARY KEY (kind, key)
) STRICT;

CREATE TABLE alert_sent (
  channel TEXT PRIMARY KEY,
  at INTEGER NOT NULL
) STRICT;
