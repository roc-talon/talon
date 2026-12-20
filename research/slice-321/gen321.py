# Slice 321: the generator of the W2 cases r321-* and of the changed g8 cases (run one time, from the worktree root). It takes the helpers of the slice 312 generator (research/slice-321/gen312.py, a copy of the slice 312 generator). Do not run it again: it writes over the cases.
import json,re
src=open(__import__('os').path.join(__import__('os').path.dirname(__file__),'gen312.py')).read()
exec(src[:src.index('# ---------- g6-write-200')]+src[src.index('def route_case('):src.index("c='about/g8-empty'")])
R_Q="@ SELECT n.value, r.provider, r.count, r.time FROM repo_ratings r JOIN names n ON n.id = r.repo ORDER BY n.value, r.provider\n"
def rq(rows): return R_Q+''.join(tsv(r) for r in rows)
def seed_rating(n,count,provider='github',time=T0): return [f"INSERT INTO repo_ratings (repo, provider, count, time) VALUES ({IDS[n][0]}, '{provider}', {count}, {time});"]
def repos(*ns): return sum((seed_repo(n) for n in ns),[])
def gh(c,n,stars,desc='"same"',**k):
    e=[('description',desc),('topics','["sql"]'),('license','{"spdx_id":"MIT"}')]
    if stars is not None: e.append(('stargazers_count',stars))
    e.append(('watchers_count','99'))
    gh_files(c,n,gh_repo(n,extra=e,**k))
def out(c,text): w(f'{ROOT}/{c}/expect/db.tsv',text)
same=['same','["sql"]','MIT']

c='reconcile/r321-write-200'; ns=['lib','two','new']
reconcile_case(c,'R-MD7 R-PU23 R-PU37','Slice 321 A2, A4. 1: 3 due repositories with no repo_ratings row. acme/lib has 12 stars, acme/two has 0: each gets a row of the provider github, time = the clock of the run (0 is a count). The answer of acme/new has no stargazers_count: no row. The number comes from the answer that the pass already reads: the calls are the same as before. The texts are written as before.',repos(*ns))
gh(c,'lib','12'); gh(c,'two','0'); gh(c,'new',None)
logs(c,api_reads(order(ns)))
out(c,rq([['acme/lib','github',12,NOW],['acme/two','github',0,NOW]])+dbq([['acme/'+n]+same+[NOW] for n in ('lib','new','two')])+checks(ns,[['acme/lib',NOW,0],['acme/new',NOW,0],['acme/two',NOW,0]]))

c='reconcile/r321-changed-and-equal'; ns=['lib','two','new','zed']
reconcile_case(c,'R-MD7 R-RE28','Slice 321 A3, A4. 1: 4 repositories with a row (time T0 = 1767000000000). acme/lib 12 to 13 and acme/two 5 to 4 (a user took a star back): the row has the new count and the time of the run. acme/new is equal (3): no write, its time stays T0, though its description changed (repo_about has the time of the run). acme/zed changed from 0 to 1. The texts of the other 3 are equal: a new count does not write repo_about (time T0). acme/lib has a row of another provider (gitlab): the write of github does not change it.',
 repos(*ns)+sum((seed_about(n,*(['old'] if n=='new' else ['same']),'["sql"]','MIT') for n in ns),[])+seed_rating('lib',12)+seed_rating('lib',7,'gitlab')+seed_rating('two',5)+seed_rating('new',3)+seed_rating('zed',0))
gh(c,'lib','13'); gh(c,'two','4'); gh(c,'new','3'); gh(c,'zed','1')
logs(c,api_reads(order(ns)))
out(c,rq([['acme/lib','github',13,NOW],['acme/lib','gitlab',7,T0],['acme/new','github',3,T0],['acme/two','github',4,NOW],['acme/zed','github',1,NOW]])+dbq([['acme/lib']+same+[T0],['acme/new']+same+[NOW],['acme/two']+same+[T0],['acme/zed']+same+[T0]]))

c='reconcile/r321-bad-count-keeps-row'; ns=['lib','two','new','priv','mid','zed']; bad={'lib':'null','two':'"12"','new':'-1','priv':'12.5','mid':'9223372036854775808','zed':None}
reconcile_case(c,'R-MD5 R-PU37','Slice 321 A2, A4. 1: 6 repositories with 5 stars (time T0). The answer has no usable count: null, a text, -1, 12.5, a number over 64 bits, no member. A fault of the count never fails the pass (fail_count 0, the texts are written) and never removes a rating: each row stays as it is.',repos(*ns)+sum((seed_rating(n,5) for n in ns),[]))
for n in ns: gh(c,n,bad[n])
logs(c,api_reads(order(ns)))
s=sorted(ns)
out(c,rq([[f'acme/{n}','github',5,T0] for n in s])+dbq([[f'acme/{n}']+same+[NOW] for n in s])+checks(ns,[[f'acme/{n}',NOW,0] for n in s]))

c='reconcile/r321-304-no-write'
reconcile_case(c,'R-MD7 R-PU31','Slice 321 A4, A8. 1: the repository read gives 304 (the stored repo_etag is sent). acme/lib keeps its row (12, T0). acme/two has no row and still gets none: this is why the migration and the re-scan set repo_etag to NULL one time (A8).',
 seed_repo('lib',repo_etag='W/"r-a"')+seed_repo('two',repo_etag='W/"r-b"')+seed_rating('lib',12))
for n,e in (('lib','W/"r-a"'),('two','W/"r-b"')): gh_files(c,n,'',status=304,headers={'etag':e},require={'if-none-match':e})
logs(c,api_reads(order(['lib','two'])))
out(c,rq([['acme/lib','github',12,T0]])+checks(['lib','two'],[['acme/lib',NOW,0],['acme/two',NOW,0]]))

c='reconcile/r321-rename'
reconcile_case(c,'R-TP18 R-MD7','Slice 321 A4. 1: acme/lib (repository 500, 12 stars) has the name Acme/Lib2 now. The count is written for the name F of the answer (acme/lib2), as the texts. The row of the old name stays (as Q312-5 for repo_about): the route does not show it, and the withdraw deletes it.',seed_repo('lib',app=1)+seed_rating('lib',12))
gh_files(c,'lib',gh_repo('lib',full='Acme/Lib2',owner_login='Acme',extra=[('description','"same"'),('topics','["sql"]'),('license','{"spdx_id":"MIT"}'),('stargazers_count','14')]),list_name='Acme/Lib2')
logs(c,['https://api.github.com/repositories/500','https://api.github.com/repos/Acme/Lib2/releases?per_page=100'])
out(c,rq([['acme/lib','github',12,T0],['acme/lib2','github',14,NOW]])+dbq([['acme/lib2']+same+[NOW]]))

c='reconcile/r321-withdrawn-deleted'; ns=['mid','two','new','priv']
z=[x.replace(f"VALUES ({IDS['zed'][0]}, 900, 90,",f"VALUES ({IDS['zed'][0]}, 1000, 100,") for x in seed_repo('zed',state=2,successor='mid',due=1769817600000)]
reconcile_case(c,'R-PU24 R-PU33 R-MD7','Slice 321 A4. 1: the repository read gives 404 (acme/mid), private (acme/priv) and internal (acme/two): the withdraw deletes the ratings of every provider (acme/mid has github and gitlab), also of acme/zed, the second name of the repository id of acme/mid. acme/new is public with the same count: its row stays, time T0.',
 repos(*ns)+z+seed_rating('mid',12)+seed_rating('mid',7,'gitlab')+seed_rating('zed',11)+seed_rating('two',1)+seed_rating('priv',2)+seed_rating('new',3))
gh_files(c,'mid','',status=404,no_list=True)
gh_files(c,'two',gh_repo('two',private=True,visibility='internal'),no_list=True)
gh_files(c,'priv',gh_repo('priv',private=True,visibility='private'),no_list=True)
gh(c,'new','3')
logs(c,api_reads(order(ns),skip_list=('mid','two','priv')))
out(c,rq([['acme/new','github',3,T0]]))

# ---- the route
def item(n,ratings): return '{"name":"acme/%s","description":"same","tags":["sql"],"license":"MIT","ratings":[%s]}'%(n,','.join('{"provider":"%s","count":%d}'%r for r in ratings))
def due(l): return [x.replace('1767225420000','1769817600000') for x in l]
c='about/r321-ratings'
seed=due(repos('two','lib','new')+seed_repo('priv',state=1)+seed_repo('old',state=2,successor='new'))
for n in ('two','lib','new','priv','old'): seed+=seed_about(n,*same)
seed+=seed_rating('lib',7,'gitlab')+seed_rating('lib',12)+seed_rating('two',0)+seed_rating('priv',50)+seed_rating('old',60)
b='{"repos":['+','.join([item('lib',[('github',12),('gitlab',7)]),item('new',[]),item('two',[('github',0)])])+'],"more":false}'
b2='{"repos":['+item('two',[('github',0)])+'],"more":false}'
e=etag_of(b)
route_case(c,'R-AP84 R-AP41 R-AP54','Slice 321 A5, A7. 1: each item has the member ratings last: one object for each provider, by provider in byte order (gitlab was inserted first), [] for none (acme/new), and a count of 0 (acme/two). A provider that this Worker does not write (gitlab) is given as it is. acme/priv (missing) and acme/old (moved) are not shown. One D1 call. 2: the ETag covers the ratings: 304. 3: a page after acme/new.',seed,
 [{"method":"GET","path":"/v1/repos"},{"method":"GET","path":"/v1/repos","headers":{"if-none-match":e}},{"method":"GET","path":"/v1/repos?after=acme/new"}],
 [JH(b),{"status":304,"headers":{"etag":e,"cache-control":"max-age=300","content-type":None},"body":""},JH(b2)])
w(f'{ROOT}/{c}/expect/d1-calls','1\n-\n1\n')

# ---- the old cases: the member ratings is [] (no repo_ratings row)
for c in ('g8-order-etag','g8-after'):
    p=f'{ROOT}/about/{c}/expect/responses.jsonl'; q=f'{ROOT}/about/{c}/requests.jsonl'
    ls=[json.loads(x) for x in open(p)]; m={}
    for r in ls:
        if r['body']:
            old=r['headers']['etag']; assert etag_of(r['body'])==old
            r['body']=re.sub(r'("license":(?:null|"[^"]*"))\}',r'\1,"ratings":[]}',r['body']); r['headers']['etag']=m[old]=etag_of(r['body'])
    for r in ls:
        if not r['body']: r['headers']['etag']=m[r['headers']['etag']]
    w(p,''.join(json.dumps(r,separators=(',',':'),ensure_ascii=False)+'\n' for r in ls))
    t=open(q).read()
    for a,b_ in m.items(): t=t.replace(json.dumps(a)[1:-1],json.dumps(b_)[1:-1])
    w(q,t)
