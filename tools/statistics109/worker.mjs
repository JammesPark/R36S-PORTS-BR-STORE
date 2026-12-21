// Experimental endpoint: reuse the existing download ledger and use a separate vote D1.
const hex=v=>typeof v==="string"&&/^[a-f0-9]{32}$/.test(v)
const port=v=>typeof v==="string"&&/^[A-Za-z0-9][A-Za-z0-9._-]{0,119}$/.test(v)
const res=(body,status=200)=>Response.json(body,{status,headers:{"Cache-Control":"no-store","X-Content-Type-Options":"nosniff"}})
async function body(req){
  const r=req.body?.getReader();if(!r)return null
  let size=0;const chunks=[]
  while(true){const {done,value}=await r.read();if(done)break;size+=value.byteLength;if(size>2048){await r.cancel();return null}chunks.push(value)}
  const all=new Uint8Array(size);let off=0;for(const c of chunks){all.set(c,off);off+=c.length}
  try{return JSON.parse(new TextDecoder().decode(all))}catch{return null}
}
async function score(env,id){
 const downloads=await env.DB.prepare("SELECT downloads FROM download_totals WHERE catalog='r36sbr' AND port_id=?").bind(id).first()
 const v=env.VOTES_DB&&await env.VOTES_DB.prepare("SELECT COALESCE(SUM(value=1),0) AS positive,COALESCE(SUM(value=-1),0) AS negative FROM votes WHERE port_id=?").bind(id).first()
 const stars=env.VOTES_DB&&await env.VOTES_DB.prepare("SELECT COUNT(*) AS rating_count,COALESCE(SUM(value),0) AS rating_sum FROM star_votes WHERE port_id=? AND value>0").bind(id).first()
 return {port_id:id,downloads:downloads?.downloads||0,positive:v?.positive||0,negative:v?.negative||0,rating_count:stars?.rating_count||0,rating_sum:stars?.rating_sum||0}
}
const SQL={
 download:"INSERT OR IGNORE INTO download_events(event_id,catalog,port_id) SELECT ?,'r36sbr',? WHERE EXISTS(SELECT 1 FROM approved_ports WHERE catalog='r36sbr' AND port_id=? AND active=1)",
 vote:"INSERT INTO votes(installation,port_id,seq,value) VALUES (?,?,?,?) ON CONFLICT(installation,port_id) DO UPDATE SET seq=excluded.seq,value=excluded.value WHERE excluded.seq>votes.seq",
 stars:"INSERT INTO star_votes(installation,port_id,seq,value) VALUES (?,?,?,?) ON CONFLICT(installation,port_id) DO UPDATE SET seq=excluded.seq,value=excluded.value WHERE excluded.seq>star_votes.seq"
}
async function allowed(db,id){
 return !!await db.prepare("SELECT 1 AS allowed FROM approved_ports WHERE catalog='r36sbr' AND port_id=? AND active=1").bind(id).first()
}
async function limit(req,env,e){
 if(!env.EVENT_RATE_LIMITER||!req.headers.get("CF-Connecting-IP"))return false
 const ip=req.headers.get("CF-Connecting-IP")
 const a=await env.EVENT_RATE_LIMITER.limit({key:"ip:"+ip})
 if(!a.success)return false
 const b=await env.EVENT_RATE_LIMITER.limit({key:"install:"+e.installation})
 return b.success
}
export default {async fetch(req,env){
 try {
  const db=env.DB
  const url=new URL(req.url)
  if(req.method==="GET"&&url.pathname==="/v1/top"){
   if(url.searchParams.get("catalog")&&url.searchParams.get("catalog")!=="r36sbr")return res({error:"catalog"},400)
   const {results}=await db.prepare("SELECT port_id,downloads FROM download_totals WHERE catalog='r36sbr' AND downloads>0 ORDER BY downloads DESC,port_id LIMIT 50").all()
   return res({catalog:"r36sbr",ranking:results.map(x=>({catalog:"r36sbr",...x}))})
  }
  if(req.method==="GET"&&url.pathname==="/v1/port"){
   const id=url.searchParams.get("port_id")
   if(!port(id))return res({error:"port"},400)
   if(!await allowed(db,id))return res({error:"port"},422)
   if(!env.VOTES_DB)return res({error:"ratings_unavailable"},503)
   return res(await score(env,id))
  }
  if(req.method!=="POST"||url.pathname!=="/v1/event")return res({error:"route"},404)
  const e=await body(req)
  if(!e||!hex(e.id)||!hex(e.installation)||!port(e.port_id)||!["vote","stars","download"].includes(e.kind))return res({error:"event"},400)
  if(!await allowed(db,e.port_id))return res({error:"port"},422)
  if(!await limit(req,env,e))return res({error:"rate_limit"},429)
  let status
  if(e.kind==="download"){
   const q=await db.prepare(SQL.download).bind(e.id,e.port_id,e.port_id).run()
   const row=await db.prepare("SELECT catalog,port_id FROM download_events WHERE event_id=?").bind(e.id).first()
   if(!row)return res({error:"port"},422)
   if(row.catalog!=="r36sbr"||row.port_id!==e.port_id)return res({error:"id_conflict"},409)
   status=q.meta.changes===1?"accepted":"duplicate"
  }else{
   if(!Number.isInteger(e.seq)||e.seq<1||e.seq>2147483647||!(e.kind==="stars"?Number.isInteger(e.value)&&e.value>=0&&e.value<=5:[-1,0,1].includes(e.value)))return res({error:"vote"},400)
   if(!env.VOTES_DB)return res({error:"ratings_unavailable"},503)
   const q=await env.VOTES_DB.prepare(e.kind==="stars"?SQL.stars:SQL.vote).bind(e.installation,e.port_id,e.seq,e.value).run()
   const row=await env.VOTES_DB.prepare(e.kind==="stars"?"SELECT seq,value FROM star_votes WHERE installation=? AND port_id=?":"SELECT seq,value FROM votes WHERE installation=? AND port_id=?").bind(e.installation,e.port_id).first()
   if(row.seq===e.seq&&row.value!==e.value)return res({error:"vote_conflict"},409)
   status=q.meta.changes===1?"accepted":row.seq>e.seq?"superseded":"duplicate"
  }
  return res({ack:e.id,status,...await score(env,e.port_id)})
 }catch{return res({error:"unavailable"},503)}
}}
