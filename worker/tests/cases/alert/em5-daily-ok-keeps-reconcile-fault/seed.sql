INSERT INTO faults (kind, key, first_at, last_at, count, detail) VALUES ('cron', '0 3 * * *', 1767135600000, 1767135600000, 1, 'old daily fault');
INSERT INTO faults (kind, key, first_at, last_at, count, detail) VALUES ('cron', '*/5 * * * *', 1767135600000, 1767135600000, 3, 'reconcile fault');
INSERT INTO alert_sent (channel, at) VALUES ('digest', 1767222000000);
INSERT INTO alert_sent (channel, at) VALUES ('fault', 1767222000000);
