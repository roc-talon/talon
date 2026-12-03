import { join, dirname } from 'node:path'
import { createRequire } from 'node:module'
const B=1n<<62n, id=(x,y,z,p=511n)=>B+x*(1n<<50n)+y*(1n<<34n)+z*(1n<<9n)+p
const top=id(4095n,65535n,(1n<<25n)-1n)
console.log('top = 2^63-1:', top===(1n<<63n)-1n, 'prev finals ordered:', id(0n,1n,5n)<id(0n,2n,0n), 'nightly max < 2^62:', 5579422150289n<B)
const mfDir=process.env.MINIFLARE; const req=createRequire(join(mfDir,'package.json'))
const { Miniflare, convertV4MiniflareOptions }=req(mfDir)
const mf=new Miniflare(convertV4MiniflareOptions({modules:[{type:"ESModule",path:process.cwd()+"/w.js",contents:"export default { fetch() { return new Response(\"x\"); } }"}],modulesRoot:process.cwd(),compatibilityDate:"2026-10-01",d1Databases:["DB"]}))
const db=await mf.getD1Database('DB')
await db.exec('CREATE TABLE toolchains (nightly INTEGER NOT NULL, target TEXT NOT NULL, t INTEGER, PRIMARY KEY (nightly, target)) STRICT, WITHOUT ROWID')
await db.exec('CREATE TABLE compat (artifact INTEGER NOT NULL, nightly INTEGER NOT NULL, PRIMARY KEY (artifact, nightly)) STRICT, WITHOUT ROWID')
const pub=[['n',5579422150289n,500],['0.1.0',id(0n,1n,0n),100],['0.1.0rc',id(0n,1n,0n,129n),150],['0.2.0',id(0n,2n,0n),200],['0.1.5',id(0n,1n,5n),300],['top',top,50]]
for(const [,i,t] of pub) await db.prepare("INSERT INTO toolchains (nightly,target,t) SELECT ?,?,? WHERE NOT EXISTS (SELECT 1 FROM toolchains WHERE nightly = ? AND target = ?)").bind(String(i),'x',t,String(i),'x').run()
const all=async(s,...p)=>(await db.prepare(s).bind(...p).all()).results
console.log('stored exactly:', (await all("SELECT CAST(nightly AS TEXT) n, typeof(nightly) y FROM toolchains")).every(r=>r.y==='integer'&&pub.some(p=>String(p[1])===r.n)))
for(const [n,i] of pub) if((await all("SELECT 1 FROM toolchains WHERE nightly = ?",String(i))).length!==1||(await all("SELECT 1 FROM toolchains WHERE nightly = CAST(?1 AS INTEGER)",String(i))).length!==1) console.log('LOOKUP FAIL',n)
console.log('near miss top-1:', (await all("SELECT 1 FROM toolchains WHERE nightly = ?",String(top-1n))).length, '| over i64 text 2^63:', JSON.stringify(await all("SELECT COUNT(*) c FROM toolchains WHERE nightly = ?",String(1n<<63n))), 'CAST clamps:', JSON.stringify(await all("SELECT CAST(CAST(?1 AS INTEGER) AS TEXT) v",String(1n<<63n))))
await db.prepare("INSERT INTO compat SELECT 1, json_extract(j.value,'$.nightly') FROM json_each(?1) j").bind(`[{"nightly":${id(0n,1n,0n)}},{"nightly":${top}}]`).run()
console.log('json_extract exact:', (await all("SELECT CAST(nightly AS TEXT) n FROM compat ORDER BY nightly")).map(r=>r.n).join()===[id(0n,1n,0n),top].join())
console.log('join:', (await all("SELECT COUNT(*) c FROM compat c JOIN toolchains t ON t.nightly=c.nightly"))[0].c)
console.log('plain read of top (JS):', JSON.stringify(await all("SELECT nightly FROM toolchains WHERE nightly = ?",String(top))))
for(const w of ['nightly = ?','nightly = CAST(?1 AS INTEGER)']) console.log('plan',w,(await all('EXPLAIN QUERY PLAN SELECT t FROM toolchains WHERE '+w,String(top))).map(r=>r.detail).join('; '))
const name=Object.fromEntries(pub.map(p=>[String(p[1]),p[0]])), L='4611686018427387904'
for(const [l,o] of [['today','nightly >> 28, t, nightly'],['D-ORDER',`nightly >= ${L}, CASE WHEN nightly < ${L} THEN nightly >> 28 END, CASE WHEN nightly < ${L} THEN t END, nightly`]]) console.log(l,(await all('SELECT CAST(nightly AS TEXT) n FROM toolchains ORDER BY '+o)).map(r=>name[r.n]).join(' < '))
let e='accepted'; try{ await db.prepare("INSERT INTO toolchains VALUES (?,?,1)").bind(String(1n<<63n),'y').run() }catch(x){ e=x.message.slice(0,90) } console.log('insert of 2^63 text:', e)
await mf.dispose()
