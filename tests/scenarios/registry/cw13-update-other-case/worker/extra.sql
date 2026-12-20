-- The yank of Acme/Json 2.1.0 (log index 2), as the yank route writes it: the flag of the release and the row with the reason (R-YK7). The seed tool has no member for a yank.
UPDATE releases SET yanked = 1 WHERE log_index = 2;
INSERT INTO yanks (release, seq, action, by, claims, reason, time) VALUES (2, 1, 0, 1, NULL, 'parse bug', 1793530800000);
