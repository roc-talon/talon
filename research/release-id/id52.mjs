import { DatabaseSync } from 'node:sqlite'
const id=(x,y,z,p=255n)=>(1n<<52n)+x*(1n<<40n)+y*(1n<<24n)+z*(1n<<8n)+p
const vs=[[0n,0n,0n,0n],[0n,1n,0n,129n],[0n,1n,0n],[0n,1n,1n],[0n,1n,5n],[0n,2n,0n],[1n,0n,0n],[2026n,12n,31n],[4095n,65535n,65535n]]
const ids=vs.map(v=>id(...v))
console.log('sorted',ids.every((v,i)=>!i||v>ids[i-1]),'top',ids.at(-1)===(1n<<53n)-1n,'min>>28',ids[0]>>28n,'> nightly max >>28',(1n<<19n))
const db=new DatabaseSync(':memory:')
db.exec('CREATE TABLE t(nightly INTEGER NOT NULL, t INTEGER) STRICT')
const ins=db.prepare('INSERT INTO t SELECT CAST(?1 AS INTEGER),?2')
// published out of version order: 0.2.0 before 0.1.5; the rc after its final; and one nightly
const pub=[['n',5579422150289n,500],['0.1.0',id(0n,1n,0n),100],['0.1.0rc',id(0n,1n,0n,129n),150],['0.2.0',id(0n,2n,0n),200],['0.1.5',id(0n,1n,5n),300]]
for(const [,i,t] of pub) ins.run(String(i),t)
const name=Object.fromEntries(pub.map(p=>[String(p[1]),p[0]]))
const show=(l,o)=>console.log(l,db.prepare('SELECT CAST(nightly AS TEXT) n FROM t ORDER BY '+o).all().map(r=>name[r.n]).join(' < '))
show('R-MX16 today :','nightly >> 28, t, nightly')
show('D-ORDER      :','nightly >= 4503599627370496, CASE WHEN nightly < 4503599627370496 THEN nightly >> 28 END, CASE WHEN nightly < 4503599627370496 THEN t END, nightly')
console.log('json',db.prepare("SELECT CAST(json_extract(?1,'$.n') AS TEXT) x").get('{"n":9007199254740991}').x)
