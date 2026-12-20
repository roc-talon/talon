import json,re,sys,hashlib
A='123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
def b58(b):
    n=int.from_bytes(b,'big'); s=''
    while n: n,r=divmod(n,58); s=A[r]+s
    return s or '1'
names={}  # id->bytes
kinds={}
def load(case):
    seed=open(case+'/seed.sql').read()
    names.clear(); kinds.clear()
    for m in re.finditer(r"\((-?\d+), 1, X'([0-9a-f]+)'\)",seed): names[int(m.group(1))]=bytes.fromhex(m.group(2))
    for m in re.finditer(r"INSERT INTO artifacts \(artifact, kind,[^)]*\) VALUES \((-?\d+), (\d)",seed): kinds[b58(names[int(m.group(1))])]=int(m.group(2))
TXT={0:'app',1:'package',2:'platform'}
def etag(body): return '"'+hashlib.sha256(body.encode()).hexdigest()[:32]+'"'
def fix(case):
    load(case)
    rq=open(case+'/requests.jsonl').read(); rs=open(case+'/expect/responses.jsonl').read()
    emap={}
    out=[]
    for line in rs.split('\n'):
        if not line.strip(): out.append(line); continue
        j=json.loads(line)
        b=j.get('body')
        if isinstance(b,str) and '"withdrawn"' in b:
            def rep(m):
                h=m.group(1)
                return '"hash":"%s","kind":"%s","log_index":'%(h,TXT[kinds[h]])
            nb=re.sub(r'"hash":"([^"]+)","log_index":',rep,b)
            old=j['headers'].get('etag')
            if old is not None:
                assert old==etag(b),(case,old,etag(b))
                emap[old]=etag(nb)
            def rawrep(m):
                h=m.group(1)
                return '\\"hash\\":\\"%s\\",\\"kind\\":\\"%s\\",\\"log_index\\":'%(h,TXT[kinds[h]])
            line2=re.sub(r'\\"hash\\":\\"([^"\\]+)\\",\\"log_index\\":',rawrep,line)
            assert line2!=line
            line=line2
        out.append(line)
    rs2='\n'.join(out)
    for o,n in emap.items():
        e=lambda t:t.replace('"','\\"')
        rq=rq.replace(e(o),e(n)); rs2=rs2.replace(e(o),e(n))
    open(case+'/requests.jsonl','w').write(rq); open(case+'/expect/responses.jsonl','w').write(rs2)
    print(case,len(emap),'etags')
for c in sys.argv[1:]: fix(c)
