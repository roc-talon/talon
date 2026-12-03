# Check of the channel layout D-ID-e: code(5 bits) << 58, payload 58 bits.
# Even code = date shape (sub << 47 | days << 28 | sha), odd code = version shape (12/12/25/9).
# Code 30 = many date channels, 11-bit sub number. Code 31 is never used.
import sqlite3, random
random.seed(1)
def ver(c,x,y,z,p=511):
    assert c<30 and c%2==1 and x<4096 and y<4096 and z<2**25 and p<512
    return c<<58|x<<46|y<<34|z<<9|p
def date(c,d,s,sub=0):
    assert c%2==0 and c<=30 and d<2**19 and s<2**28 and sub<2048 and (sub==0 or c==30)
    return c<<58|sub<<47|d<<28|s
LINE="CASE WHEN id>>58=30 THEN id>>47 ELSE id>>58 END"
ORD ="CASE WHEN (id>>58)&1 THEN id ELSE id>>28 END, t, id"
rows=[]
for line in [("v",1),("v",3),("v",29),("d",0,0),("d",2,0),("d",30,0),("d",30,1),("d",30,2047)]:
    for _ in range(3000):
        t=random.randrange(10**6)
        if line[0]=="v":
            k=tuple(random.choice([0,1,random.randrange(m),m-1]) for m in (4096,4096,2**25,512)); i=ver(line[1],*k); key=k
        else:
            d=random.choice([0,20788,2**19-1,random.randrange(2**19)]); s=random.randrange(2**28)
            i=date(line[1],d,s,line[2]); key=(d,t,s)
        rows.append((i,t,line,key))
rows=list({r[0]:r for r in rows}.values())
db=sqlite3.connect(":memory:"); db.execute("CREATE TABLE c(id INTEGER PRIMARY KEY, t INTEGER) STRICT")
db.executemany("INSERT INTO c VALUES(?,?)",[r[:2] for r in rows])
got={}
for i,l in db.execute(f"SELECT id,{LINE} FROM c ORDER BY {ORD}"): got.setdefault(l,[]).append(i)
want={}
for r in sorted(rows,key=lambda r:r[3]): want.setdefault(r[2],[]).append(r[0])
assert len(got)==len(want)==8
assert sorted(got.values())==sorted(want.values())
top=date(30,2**19-1,2**28-1,2047); assert top<2**63-1
assert date(0,5566048545575>>28,5566048545575&(2**28-1))==5566048545575  # R-IK4 example unchanged
print("ok", len(rows), "ids, 8 lines; 0.1.0 =", ver(1,0,1,0), "top =", top, "room under 2^63:", 2**63-1-top)
for v in [(2026,12,20261231),(4095,4095,2**25-1)]: print(v, ver(1,*v))
