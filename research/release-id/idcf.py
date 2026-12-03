# D-ID-f: signed 64 bits. code (5 bits) << 59 | payload 59. Even = date (days 28|sha), odd = version 12/13/25/9.
# 0..7 roc-lang, 8..13 hosted, 14 = 4096 hosted date channels (sub << 47), 15 never used, 16..31 (id < 0) local only.
import sqlite3, random
random.seed(2)
S=lambda u: u-2**64 if u>=2**63 else u
ver=lambda c,x,y,z,p=511: S(c<<59|x<<47|y<<34|z<<9|p)
date=lambda c,d,s,sub=0: S(c<<59|sub<<47|d<<28|s)
LINE="CASE WHEN id>>59=14 THEN id>>47 ELSE id>>59 END"
ORD=f"{LINE}, CASE WHEN (id>>59)&1 THEN id ELSE id>>28 END, t, id"
rows={}
for c in [x for x in range(32) if x!=15]:
  for sub in ([0,1,4095] if c==14 else [0]):
    for _ in range(800):
      t=random.randrange(10**6)
      if c&1:
        k=tuple(random.choice([0,1,m-1,random.randrange(m)]) for m in (4096,8192,2**25,512)); i=ver(c,*k)
      else:
        k=(random.choice([0,2**19-1,random.randrange(2**19)]),t,random.randrange(2**28)); i=date(c,k[0],k[2],sub)
      rows[i]=(i,t,(c,sub),k)
db=sqlite3.connect(":memory:"); db.execute("CREATE TABLE c(id INTEGER PRIMARY KEY,t INTEGER) STRICT")
db.executemany("INSERT INTO c SELECT CAST(? AS INTEGER),?",[(str(r[0]),r[1]) for r in rows.values()])
got=[(int(a),l) for a,l in db.execute(f"SELECT CAST(id AS TEXT),{LINE} FROM c ORDER BY {ORD}")]
seq={}; seen=[]
for i,l in got:
  if not seen or seen[-1]!=l: assert l not in seen; seen.append(l)
  assert (i<0)==(rows[i][2][0]>=16); seq.setdefault(l,[]).append(i)
want={}
for r in sorted(rows.values(),key=lambda r:r[3]): want.setdefault(r[2],[]).append(r[0])
assert sorted(seq.values())==sorted(want.values())
assert max(rows)<15<<59
assert date(0,5566048545575>>28,5566048545575&(2**28-1))==5566048545575
print("ok",len(rows),"ids",len(seq),"channels; min",min(rows),"max",max(rows),"0.1.0 =",ver(1,0,1,0))
