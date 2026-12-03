import { DatabaseSync } from 'node:sqlite'
import { readFileSync } from 'node:fs'
const B=n=>BigInt(n), ver=(c,x,y,z,p=511)=>BigInt.asIntN(64,(B(c)<<59n)+(B(x)<<47n)+(B(y)<<34n)+(B(z)<<9n)+B(p)), date=(c,d,s)=>BigInt.asIntN(64,(B(c)<<59n)+(B(d)<<28n)+B(s)), chan=(sub,d,s)=>(14n<<59n)+(B(sub)<<47n)+(B(d)<<28n)+B(s)
console.log('top',ver(15,4095,8191,(1<<25)-1)===(1n<<63n)-1n,'code 14 max < 15<<59',chan(4095,(1<<19)-1,(1<<28)-1)<(15n<<59n),'16 negative',ver(16,0,0,0)<0n,'31 negative',ver(31,0,1,0)<0n)
const LINE='CASE WHEN nightly>>59=14 THEN nightly>>47 ELSE nightly>>59 END', ORD='CASE WHEN (nightly>>59)&1 THEN nightly ELSE nightly>>28 END'
const db=new DatabaseSync(':memory:'); db.exec(readFileSync('sql/0001_init.sql','utf8'))
const R=[['n1',date(0,20780,7),10],['n2',date(0,20781,5),30],['n3',date(0,20781,3),20],['0.1.0',ver(1,0,1,0),15],['0.1.0rc',ver(1,0,1,0,257),99],['0.1.5',ver(1,0,1,5),60],['0.2.0',ver(1,0,2,0),50],['h8',date(8,20780,1),1],['h9',ver(9,1,0,0),2],['c0',chan(0,20780,7),12],['c1a',chan(1,20781,7),13],['c1b',chan(1,20780,7),14],['cmax',chan(4095,20780,7),3],['l31',ver(31,0,1,0),4],['l30',date(30,20780,1),5],['l16',date(16,20780,1),6]]
const ins=db.prepare("INSERT INTO toolchains (nightly,target,tag,asset_name,sha256,size,published_at,log_index) SELECT CAST(?1 AS INTEGER),'x',?2,?2,?2,1,?3,1"); for(const [n,i,t] of R) ins.run(String(i),n,t)
const D=`WITH d0 AS (SELECT nightly, MIN(tag) tag, MIN(published_at) t FROM toolchains GROUP BY nightly), d AS MATERIALIZED (SELECT nightly, tag, ${LINE} AS line, ROW_NUMBER() OVER w + DENSE_RANK() OVER (ORDER BY ${LINE}) AS ord, LAG(nightly) OVER (PARTITION BY ${LINE} ORDER BY ${ORD}, t, nightly) AS prev FROM d0 WINDOW w AS (ORDER BY ${LINE}, ${ORD}, t, nightly))`
const r=db.prepare(`${D} SELECT tag, line, ord, prev IS NULL AS first FROM d ORDER BY ord`).all()
let l, o=''; for(const x of r){ o+=(l!==undefined&&l!==x.line?'  ||  ':l===undefined?'':' < ')+x.tag; l=x.line } console.log(o)
const ords=r.map(x=>x.ord); console.log('ord unique',new Set(ords).size===ords.length,'| gap exactly at a line change',r.every((x,i)=>!i||((x.ord-ords[i-1]>1)===(x.line!==r[i-1].line))),'| prev NULL exactly once a line',r.filter(x=>x.first).length===new Set(r.map(x=>x.line)).size)
console.log('islands:',db.prepare(`${D} SELECT GROUP_CONCAT(tag,',') g FROM (SELECT tag, ord, ord - ROW_NUMBER() OVER (ORDER BY ord) k FROM d ORDER BY ord) GROUP BY k ORDER BY MIN(ord)`).all().map(x=>x.g).join(' | '))
