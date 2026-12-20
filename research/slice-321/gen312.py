import json, os, hashlib
ROOT='worker/tests/cases'
NOW=1767225600000
T0=1767000000000
IDS={'lib':(261373930947811203,500,50),'two':(-2711836427192366856,600,60),'new':(-2663271308760731422,700,70),
     'old':(8281122563573572019,700,70),'priv':(4437289074814213627,800,80),'zed':(-4437870963071874154,900,90),
     'mid':(-7533300609816713100,1000,100),'lib2':(-3062947550741142837,500,50)}
def w(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path,'w').write(text)
def sqlq(v):
    if v is None: return 'NULL'
    if isinstance(v,int): return str(v)
    return "'"+v.replace("'","''")+"'"
def seed_repo(name, state=0, successor=None, due=None, app=0, etag=None, repo_etag=None, owner=None):
    rid,gid,oid=IDS[name]
    if owner is not None: oid=owner
    due = due if due is not None else 1767225420000
    s=[f"INSERT INTO names (id, kind, value) VALUES ({rid}, 3, 'acme/{name}');",
       f"INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) VALUES ({rid}, {gid}, {oid}, {state}, {sqlq(successor and IDS[successor][0])}, {T0}, {T0});",
       f"INSERT INTO repo_checks (repo, etag, checked_at, next_check_at, fail_count, app_installed, repo_etag) VALUES ({rid}, {sqlq(etag)}, {T0 if etag else 'NULL'}, {due}, 0, {app}, {sqlq(repo_etag)});"]
    return s
def seed_about(name, desc, tags, lic, time=T0):
    return [f"INSERT INTO repo_about (repo, description, tags, license, time) VALUES ({IDS[name][0]}, {sqlq(desc)}, {sqlq(tags)}, {sqlq(lic)}, {time});"]
def gh_repo(name, full=None, extra=None, private=False, visibility='public', owner_login='acme'):
    rid,gid,oid=IDS[name]
    full = full or f'acme/{name}'
    o={"id":gid,"node_id":"R_x","name":full.split('/')[1],"full_name":full,"private":private,"owner":{"login":owner_login,"id":oid,"type":"Organization"}}
    body=json.dumps(o,separators=(',',':'),ensure_ascii=False)
    extra_text=''.join(','+json.dumps(k)+':'+v for k,v in (extra or []))
    body=body[:-1]+extra_text+',"visibility":"'+visibility+'","default_branch":"main"}'
    return body
def gh_files(case, name, body, status=None, headers=None, require=None, list_name=None, list_status=None, list_headers=None, list_require=None, list_body='[]', no_list=False):
    d=f'{ROOT}/{case}/github/api.github.com'
    gid=IDS[name][1]
    meta={}
    if status: meta['status']=status
    if headers: meta['headers']=headers
    if require: meta['require']=require
    w(f'{d}/repositories/{gid}', body)
    if meta: w(f'{d}/repositories/{gid}.meta.json', json.dumps(meta,separators=(',',':')))
    if not no_list:
        ln=list_name or f'acme/{name}'
        lm={}
        if list_status: lm['status']=list_status
        if list_headers: lm['headers']=list_headers
        if list_require: lm['require']=list_require
        w(f'{d}/repos/{ln}/releases%3Fper_page=100', '' if list_status==304 else list_body)
        if lm: w(f'{d}/repos/{ln}/releases%3Fper_page=100.meta.json', json.dumps(lm,separators=(',',':')))
def order(names):
    return sorted(names, key=lambda n: IDS[n][0])
UA='token=1 ua=talon-registry accept=application/vnd.github+json'
def logs(case, reads):
    # reads: list of urls in order
    w(f'{ROOT}/{case}/expect/github.log', ''.join('GET '+u+'\n' for u in reads))
    w(f'{ROOT}/{case}/expect/auth.log', ''.join('GET '+u+' '+UA+'\n' for u in reads))
ABOUT_Q="@ SELECT n.value, a.description, a.tags, a.license, a.time FROM repo_about a JOIN names n ON n.id = a.repo ORDER BY n.value\n"
CHECK_Q="@ SELECT n.value, c.checked_at, c.fail_count FROM repo_checks c JOIN names n ON n.id = c.repo WHERE c.repo IN ({ids}) ORDER BY n.value\n"
def tsv(rows):
    return '\t'.join('\\N' if c is None else str(c) for c in rows)+'\n'
def reconcile_case(case, rules, notes, seed):
    d=f'{ROOT}/{case}'
    w(f'{d}/rules', rules+'\n')
    w(f'{d}/notes.txt', notes+'\n')
    w(f'{d}/seed.sql', '\n'.join(seed)+'\n')
    w(f'{d}/settings.json','{}\n')
    w(f'{d}/requests.jsonl', json.dumps({"cron":"*/5 * * * *","time":NOW,"now":NOW})+'\n')
    w(f'{d}/expect/responses.jsonl', '{"status":200,"json":{"outcome":"ok"},"queue_sent":[]}\n')

def api_reads(order_names, full=None, skip_list=()):
    out=[]
    for n in order_names:
        out.append(f'https://api.github.com/repositories/{IDS[n][1]}')
        if n not in skip_list:
            fn=(full or {}).get(n, f'acme/{n}')
            out.append(f'https://api.github.com/repos/{fn}/releases?per_page=100')
    return out


def dbq(rows):
    return ABOUT_Q+''.join(tsv(r) for r in rows)
def checks(case_names, rows):
    ids=','.join(str(IDS[n][0]) for n in case_names)
    return CHECK_Q.format(ids=ids)+''.join(tsv(r) for r in rows)

# ---------- g6-write-200
c='reconcile/g6-write-200'
seed=[]
for n in ['lib','two','new']: seed+=seed_repo(n)
reconcile_case(c,'G6 G2 G3 G4 G5 R-MD1 R-MD7 R-RE28',
 "1: 3 due repositories, no repo_about row. acme/lib: a description, topics with a dropped word (Roc), a licence. acme/two: description null, topics [], licence null: a row with the absent fields (NULL, [], NULL). acme/new: a description with a tab, new lines and an emoji, 10 topics, licence NOASSERTION: the fields of G3, G4 (the first 8 that are left) and G5 (NULL). The time of each row is the clock of the run. Each pass is a pass (fail_count 0). The text of the tags column is a compact JSON array (a proposal of the test agent).",
 seed)
gh_files(c,'lib',gh_repo('lib',extra=[('description','"A SQL toolkit"'),('topics','["sql","Roc","database"]'),('license','{"key":"mit","name":"MIT License","spdx_id":"MIT"}')]))
gh_files(c,'two',gh_repo('two',extra=[('description','null'),('topics','[]'),('license','null')]))
gh_files(c,'new',gh_repo('new',extra=[('description','"  Fast\\n\\tparser 🚀  "'),('topics','["Roc","SQL","a1","a2","a3","a4","a5","a6","a7","a8"]'),('license','{"key":"other","name":"Other","spdx_id":"NOASSERTION"}')]))
logs(c, api_reads(order(['lib','two','new'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib','A SQL toolkit','["sql","database"]','MIT',NOW],['acme/new','Fast parser 🚀','["sql","a1","a2","a3","a4","a5","a6","a7"]',None,NOW],['acme/two',None,'[]',None,NOW]])+checks(['lib','two','new'],[[ 'acme/lib',NOW,0],['acme/new',NOW,0],['acme/two',NOW,0]]))

# ---------- g6-update-changed
c='reconcile/g6-update-changed'
seed=[]
for n in ['lib','two','new','zed']: seed+=seed_repo(n)
seed+=seed_about('lib','old text','["sql"]','MIT')+seed_about('two','same','["sql"]','MIT')+seed_about('new','same','["sql"]','MIT')+seed_about('zed','same','[]',None)
reconcile_case(c,'G6 G1 R-RE28',
 "1: 4 repositories with a row (time T0 = 1767000000000). Each has one field that changed on GitHub: acme/lib the description, acme/two the topics (a topic added), acme/new the licence (MIT to Apache-2.0), acme/zed the licence (none to MIT). Each row is updated, its time is the clock of the run (the time of the last change). The fields that did not change have the same values.",
 seed)
gh_files(c,'lib',gh_repo('lib',extra=[('description','"new text"'),('topics','["sql"]'),('license','{"spdx_id":"MIT"}')]))
gh_files(c,'two',gh_repo('two',extra=[('description','"same"'),('topics','["sql","db"]'),('license','{"spdx_id":"MIT"}')]))
gh_files(c,'new',gh_repo('new',extra=[('description','"same"'),('topics','["sql"]'),('license','{"spdx_id":"Apache-2.0"}')]))
gh_files(c,'zed',gh_repo('zed',extra=[('description','"same"'),('topics','[]'),('license','{"spdx_id":"MIT"}')]))
logs(c, api_reads(order(['lib','two','new','zed'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib','new text','["sql"]','MIT',NOW],['acme/new','same','["sql"]','Apache-2.0',NOW],['acme/two','same','["sql","db"]','MIT',NOW],['acme/zed','same','[]','MIT',NOW]]))

# ---------- g6-equal-no-write
c='reconcile/g6-equal-no-write'
seed=[]
for n in ['lib','two','new']: seed+=seed_repo(n)
seed+=seed_about('lib','A SQL toolkit','["sql","database"]','MIT')+seed_about('two',None,'[]',None)+seed_about('new','x','[]',None)
reconcile_case(c,'G6 G3 G4 G5',
 "1: 3 repositories with a row (time T0 = 1767000000000). What GitHub gives is another text, but it gives the same row after G3 to G5: acme/lib (spaces, a new line, a trailing space; topics with capital letters and the dropped word roc), acme/two (all null), acme/new (the topic roc only, licence NOASSERTION). No row changes: its time stays T0 (no write for no change, the time is the time of the last change). Each pass is a pass.",
 seed)
gh_files(c,'lib',gh_repo('lib',extra=[('description','"A  SQL\\ntoolkit "'),('topics','["SQL","roc","Database"]'),('license','{"spdx_id":"MIT"}')]))
gh_files(c,'two',gh_repo('two',extra=[('description','null'),('topics','null'),('license','null')]))
gh_files(c,'new',gh_repo('new',extra=[('description','"x"'),('topics','["roc"]'),('license','{"spdx_id":"NOASSERTION"}')]))
logs(c, api_reads(order(['lib','two','new'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib','A SQL toolkit','["sql","database"]','MIT',T0],['acme/new','x','[]',None,T0],['acme/two',None,'[]',None,T0]])+checks(['lib','two','new'],[['acme/lib',NOW,0],['acme/new',NOW,0],['acme/two',NOW,0]]))

# ---------- g6-304-no-write
c='reconcile/g6-304-no-write'
seed=seed_repo('lib',etag='W/"l-a"',repo_etag='W/"r-a"')+seed_repo('two',repo_etag='W/"r-b"')+seed_about('lib','old text','["sql"]','MIT')
reconcile_case(c,'G6 R-MD7 R-PU31',
 "1: acme/lib: its repo_etag is sent and GitHub gives 304 (no body, so no text), then the list is 304: the row has the time T0 and the old values: a 304 writes nothing to repo_about. acme/two: 304 for the repository read and it has no repo_about row: still no row (a new repository gets its texts with its first full read, R-MD7).",
 seed)
gh_files(c,'lib','',status=304,headers={'etag':'W/"r-a"'},require={'if-none-match':'W/"r-a"'},list_status=304,list_headers={'etag':'W/"l-a"'},list_require={'if-none-match':'W/"l-a"'})
gh_files(c,'two','',status=304,headers={'etag':'W/"r-b"'},require={'if-none-match':'W/"r-b"'})
logs(c, api_reads(order(['lib','two'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib','old text','["sql"]','MIT',T0]])+checks(['lib','two'],[['acme/lib',NOW,0],['acme/two',NOW,0]]))

# ---------- g3-removed
c='reconcile/g3-removed'
seed=[]
for n in ['lib','two','new']: seed+=seed_repo(n)
seed+=seed_about('lib','was here','["sql"]','MIT')+seed_about('two','text','["sql"]','MIT')+seed_about('new','keep','["a"]','MIT')
reconcile_case(c,'G6 G2 G3 G4 G5',
 "1: GitHub removed the texts: acme/lib has description null, topics [] and licence null; acme/two has a description of only spaces and new lines, no topics member and no licence member. The fields become absent: the row stays with (NULL, [], NULL) and the time of the run. acme/new has the same texts as its row: no change, time T0.",
 seed)
gh_files(c,'lib',gh_repo('lib',extra=[('description','null'),('topics','[]'),('license','null')]))
gh_files(c,'two',gh_repo('two',extra=[('description','"   \\n  \\t"')]))
gh_files(c,'new',gh_repo('new',extra=[('description','"keep"'),('topics','["a"]'),('license','{"spdx_id":"MIT"}')]))
logs(c, api_reads(order(['lib','two','new'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib',None,'[]',None,NOW],['acme/new','keep','["a"]','MIT',T0],['acme/two',None,'[]',None,NOW]]))

# ---------- g2-wrong-types
c='reconcile/g2-wrong-types'
seed=seed_repo('lib')+seed_repo('two')+seed_about('lib','old','["sql"]','MIT')
reconcile_case(c,'G2 G6 R-MD5',
 "1: a member of the repository answer has the wrong type: acme/lib has description 5, topics \"sql\" (a text), licence \"MIT\" (a text, not an object); acme/two has description [\"a\"], topics 5, licence {\"spdx_id\":5}. Each field is absent (G2), and a fault of the texts never fails the pass (R-MD5, G6): the list is read, fail_count 0, checked_at is the clock. The row of acme/lib is written with (NULL, [], NULL); acme/two gets such a row.",
 seed)
gh_files(c,'lib',gh_repo('lib',extra=[('description','5'),('topics','"sql"'),('license','"MIT"')]))
gh_files(c,'two',gh_repo('two',extra=[('description','["a"]'),('topics','5'),('license','{"spdx_id":5}')]))
logs(c, api_reads(order(['lib','two'])))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib',None,'[]',None,NOW],['acme/two',None,'[]',None,NOW]])+checks(['lib','two'],[['acme/lib',NOW,0],['acme/two',NOW,0]]))

# ---------- g6-rename
c='reconcile/g6-rename'
seed=seed_repo('lib',app=1)
reconcile_case(c,'G6 G1 R-TP18 R-TP10',
 "1: acme/lib (repository 500): the read by id says the name is Acme/Lib2 (a rename, R-TP18, no row for it yet). The texts are written for the row of the name F of the answer, acme/lib2 (its id is the hash of the lower-case name), with the clock of the run. There is no repo_about row for acme/lib (it had none, and the pass writes none for it). The list is read for Acme/Lib2.",
 seed)
gh_files(c,'lib',gh_repo('lib',full='Acme/Lib2',owner_login='Acme',extra=[('description','"Renamed library"'),('topics','["sql"]'),('license','{"spdx_id":"MIT"}')]),list_name='Acme/Lib2')
logs(c, ['https://api.github.com/repositories/500','https://api.github.com/repos/Acme/Lib2/releases?per_page=100'])
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/lib2','Renamed library','["sql"]','MIT',NOW]]))

# ---------- g7-withdrawn-deleted
c='reconcile/g7-withdrawn-deleted'
seed=[]
for n in ['mid','two','new','lib','priv']: seed+=seed_repo(n)
seed+=seed_repo('zed',state=2,successor='mid',due=1769817600000)
seed[-2]=seed[-2]  # keep
# zed shares repository id 1000 with mid
seed=[x.replace(f"VALUES ({IDS['zed'][0]}, 900, 90,", f"VALUES ({IDS['zed'][0]}, 1000, 100,") for x in seed]
for n,a in [('mid',('m','["a"]','MIT')),('zed',('z','["b"]',None)),('two',('t','["c"]',None)),('new',('keep','["d"]','MIT')),('lib',('l','["e"]',None)),('priv',('p','["f"]','MIT'))]:
    seed+=seed_about(n,*a)
reconcile_case(c,'G7 R-PU24 R-PU33 R-MD7 R-RE28',
 "1: the repository read gives 404 (acme/lib, acme/mid), private (acme/priv) and internal (acme/two): the withdraw (R-PU24, R-PU33) deletes the repo_about row, with no list read. acme/mid has a second name of the same repository id, acme/zed (moved, not due): its row is deleted too (the delete is by repository id). acme/new is public and has the same texts: its row stays, time T0.",
 seed)
gh_files(c,'mid','',status=404,no_list=True)
gh_files(c,'two',gh_repo('two',private=True,visibility='internal'),no_list=True)
gh_files(c,'new',gh_repo('new',extra=[('description','"keep"'),('topics','["d"]'),('license','{"spdx_id":"MIT"}')]))
gh_files(c,'lib','',status=404,no_list=True)
gh_files(c,'priv',gh_repo('priv',private=True,visibility='private'),no_list=True)
logs(c, api_reads(order(['mid','two','new','lib','priv']),skip_list=('mid','two','lib','priv')))
w(f'{ROOT}/{c}/expect/db.tsv', dbq([['acme/new','keep','["d"]','MIT',T0]]))

# ---------- about route cases
def route_case(case, rules, notes, seed, requests, responses):
    d=f'{ROOT}/{case}'
    w(f'{d}/rules', rules+'\n'); w(f'{d}/notes.txt', notes+'\n'); w(f'{d}/seed.sql','\n'.join(seed)+'\n'); w(f'{d}/settings.json','{}\n')
    w(f'{d}/requests.jsonl', ''.join(json.dumps(r,separators=(',',':'),ensure_ascii=False)+'\n' for r in requests))
    w(f'{d}/expect/responses.jsonl', ''.join(json.dumps(r,separators=(',',':'),ensure_ascii=False)+'\n' for r in responses))
def etag_of(body): return '"'+hashlib.sha256(body.encode()).hexdigest()[:32]+'"'
JH=lambda body: {"status":200,"headers":{"content-type":"application/json","cache-control":"max-age=300","etag":etag_of(body)},"body":body}

c='about/g8-empty'
body='{"repos":[],"more":false}'
route_case(c,'G8 R-AP84 R-AP24 R-AP54','1: no repo_about row: 200 with an empty list, never 404. max-age=300 and an ETag.',[ 'SELECT 1;'] if False else [],
 [{"method":"GET","path":"/v1/repos"}],[JH(body)])
w(f'{ROOT}/{c}/seed.sql','')

# the 5 repos of the order case, in an insert order that is not the byte order
def about_seed():
    s=[]
    for n,st,succ in [('two',0,None),('priv',1,None),('lib',0,None),('old',2,'new'),('new',0,None)]:
        s+=seed_repo(n,state=st,successor=succ,due=1769817600000)
    s+=seed_about('two','Two','["a"]','Apache-2.0')+seed_about('priv','Private now','["p"]','MIT')+seed_about('lib','A SQL toolkit','["sql","database"]','MIT')+seed_about('old','Old name','["o"]','MIT')+seed_about('new',None,'[]',None)
    return s
LIB='{"name":"acme/lib","description":"A SQL toolkit","tags":["sql","database"],"license":"MIT"}'
NEW='{"name":"acme/new","description":null,"tags":[],"license":null}'
TWO='{"name":"acme/two","description":"Two","tags":["a"],"license":"Apache-2.0"}'
c='about/g8-order-etag'
body='{"repos":['+LIB+','+NEW+','+TWO+'],"more":false}'
e=etag_of(body)
route_case(c,'G8 R-AP84 R-AP24 R-AP54 R-RE28 R-TP11',
 "1: 5 repositories, all with a repo_about row, inserted in another order. The answer has the 3 active ones, in the byte order of the name, with the fields as given (null for none, [] for no tag). acme/priv (missing) and acme/old (moved) are not in it. The ETag is the first 16 bytes of the SHA-256 of the body (R-AP54). Request 2: If-None-Match with that ETag gives 304 with the ETag and cache-control, no content-type. Request 3: an ETag of another body gives 200.",
 about_seed(),
 [{"method":"GET","path":"/v1/repos"},{"method":"GET","path":"/v1/repos","headers":{"if-none-match":e}},{"method":"GET","path":"/v1/repos","headers":{"if-none-match":'"0123456789abcdef0123456789abcdef"'}}],
 [JH(body),{"status":304,"headers":{"etag":e,"cache-control":"max-age=300","content-type":None},"body":""},JH(body)])

c='about/g8-after'
def page(*items,more=False): return '{"repos":['+','.join(items)+'],"more":'+('true' if more else 'false')+'}'
route_case(c,'G8 R-AP84',
 "1: the same 5 repositories. after=acme/lib: the names after it in byte order (new, two); the name after is not in the page. after=ACME/NEW: compared in lower case (two). after=acme/ne (not a name): the names above it (new, two). after=acme/two: the last name: an empty list. after=zzz: empty.",
 about_seed(),
 [{"method":"GET","path":"/v1/repos?after=acme/lib"},{"method":"GET","path":"/v1/repos?after=ACME/NEW"},{"method":"GET","path":"/v1/repos?after=acme/ne"},{"method":"GET","path":"/v1/repos?after=acme/two"},{"method":"GET","path":"/v1/repos?after=zzz"}],
 [JH(page(NEW,TWO)),JH(page(TWO)),JH(page(NEW,TWO)),JH(page()),JH(page())])

c='about/g8-more'
seed=["WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1001) INSERT INTO names (id, kind, value) SELECT 1000000 + i, 3, printf('acme/p%04d', i) FROM n;",
      "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1001) INSERT INTO repos (repo, repository_id, repository_owner_id, state, successor, state_at, time) SELECT 1000000 + i, i, 1, 0, NULL, 1767000000000, 1767000000000 FROM n;",
      "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1001) INSERT INTO repo_about (repo, description, tags, license, time) SELECT 1000000 + i, 'text', '[]', NULL, 1767000000000 FROM n;"]
route_case(c,'G8 R-AP84',
 "1: 1001 active repositories with a row (acme/p0001 to acme/p1001). The first page has 1000 (the limit is a first guess) and more is true. after=acme/p1000: one repository, more false. 1001 is not a hidden limit: the next page has the last one.",
 seed,
 [{"method":"GET","path":"/v1/repos"},{"method":"GET","path":"/v1/repos?after=acme/p1000"}],
 [{"status":200,"json_len":{"repos":1000},"json_at":{"more":True,"repos.0.name":"acme/p0001","repos.999.name":"acme/p1000"}},
  {"status":200,"json_len":{"repos":1},"json_at":{"more":False,"repos.0.name":"acme/p1001"}}])
