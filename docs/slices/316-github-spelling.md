# Slice 316: the registry stores GitHub's spelling of a repository name

Status: the decision is accepted by the user on 2026-12-20 (Design Q726). Next: the design check and the tests.

| Id | Rule |
| --- | --- |
| G1 | For a `github.com` release, the stored `url` and the group have the owner and the repository as GitHub spells them now, for each way in (ingest, publish, webhook, reconcile). The text of the request never decides it |
| G2 | One repository has one spelling in the log. When the index already has a group of this repository with another letter case, see the open points |
| G3 | A name that a person types, and a name in a read route, stays case-insensitive: `tln add`, `tln tool install`, `tln x`, `tln yank`, `?q=`, `?short=`, the site |
| G4 | The tag, the file prefix and the hash keep their case. Other hosts do not change |
| G5 | An ingest in another spelling of an indexed release is 200 with the indexed release, and writes nothing |
