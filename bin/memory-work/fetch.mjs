import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
process.umask(0o077);
const dir=path.join(os.homedir(),'.local/share/agent-transcripts/codex-work/data');
fs.mkdirSync(dir,{recursive:true,mode:0o700});
// No login or cookie handling. Use only an already-open durable Work page.
const response = await fetch('http://127.0.0.1:9222/json/list', {signal: AbortSignal.timeout(5000)})
  .catch(error => {
    if (error.cause?.code !== 'ECONNREFUSED') throw error;
    console.log("Chromium offline, retrying on the next timer");
    process.exit(0);
  });
const pages = await response.json();
const tab=pages.find(p=>{
 if(p.type!=='page'||(process.env.WORK_TAB&&p.id!==process.env.WORK_TAB))return false;
 const u=new URL(p.url);
 return u.origin==='https://chatgpt.com'&&/^\/local\/[0-9a-f-]{36}$/.test(u.pathname)&&u.searchParams.get("hostId")==="durable";
});
if (!tab) {
  console.log("No open durable Work tab, retrying on the next timer");
  process.exit(0);
}
const socket=new WebSocket(tab.webSocketDebuggerUrl);
let seq=0,handlers=new Map();
await new Promise((ok,no)=>{socket.onopen=ok;socket.onerror=no})
socket.onmessage=e=>{let msg=JSON.parse(e.data);if(handlers.has(msg.id)){handlers.get(msg.id)(msg);handlers.delete(msg.id)}}
socket.onclose=()=>{if(handlers.size){console.error("Work tab disconnected");process.exit(1)}};
const send=(method,params={})=>new Promise((resolve,reject)=>{
 if(socket.readyState!==1) return reject(Error("Work tab closed"));
 const id=++seq;
 const timer=setTimeout(()=>{handlers.delete(id);reject(Error("browser timeout"))},45000);
 handlers.set(id,result=>{clearTimeout(timer);resolve(result)});
 socket.send(JSON.stringify({method,params,id}))
})
const proto=(await send('Runtime.evaluate',{expression:"WebSocket.prototype"})).result.result.objectId;
const sockets=(await send('Runtime.queryObjects',{prototypeObjectId:proto})).result.objects.objectId;
// Media-heavy turns may exceed a single debugger frame. Keep the response
// in this debugger context and release it as soon as it has been copied.
async function call(fn,...args){
 const r=await send("Runtime.callFunctionOn",{objectId:sockets,functionDeclaration:"async function(...args){return [JSON.stringify(await ("+fn.toString()+").apply(this,args))]}",arguments:args.map(value=>({value})),awaitPromise:true});
 const objectId=r.result?.result?.objectId;
 if(!objectId||r.result.exceptionDetails)throw Error("Work connection unavailable");
 try {
 let data="";
 for(;;){
 const chunk=await send("Runtime.callFunctionOn",{objectId,functionDeclaration:"function(i){return this[0].slice(i,i+524288)}",arguments:[{value:data.length}],returnByValue:true});
 const part=chunk.result?.result?.value;
 if(typeof part!=="string")throw Error('incomplete response');
 data+=part;
 if(part.length<524288)return JSON.parse(data);
 }
 } finally {await send("Runtime.releaseObject",{objectId})}
}
async function read(method,params) {
 const result=await call(function(method,params){
 const open=this.filter(s=>s.readyState===1&&new URL(s.url).origin==='wss://codex-cloud-backend.chatgpt.com');
 if(open.length!==1)return {error:{code:'no connection'}};
 const [s]=open,id=crypto.randomUUID();
 return new Promise(res=>{
 const finish=x=>{clearTimeout(timer);s.removeEventListener("message",onmessage);res(x)};
 const timer=setTimeout(()=>finish({error:{code:'timeout'}}),20000);
 function onmessage(e){if(typeof e.data==="string"&&e.data.includes(id)){const data=JSON.parse(e.data);if(data.id===id) finish(data)}}
 s.addEventListener("message",onmessage);s.send(JSON.stringify({method,id,params}))
 })},method,params);
 if(result.error)throw Error(method+' '+result.error.code+' ');return result.result
}

async function* pagesOf(method,params){
 let cursor;const cursors=new Set();
 do {
  const r=await read(method,{...params,limit:100,cursor});
  if(!Array.isArray(r.data)||!Object.hasOwn(r,'nextCursor'))throw Error('invalid page');
  yield* r.data;
  cursor=r.nextCursor;
  if(cursors.has(cursor))throw Error("repeated cursor");
  cursors.add(cursor)
 }while(cursor!=null)
}

// Cache completed turns. Read live turns newest first until the previous
// completed tail is reached. On completion reconcile the whole turn once.
async function getRows(threadId,turn,prev){
 if(prev?.turn.status==='completed' && turn.status==='completed' && prev.turn.completedAt===turn.completedAt)return prev.rows;
 const old=prev?.rows??[];
 const tail=turn.status==='inProgress'&&old.length>0;
 const anchor=tail?old.findLastIndex(row=>row.completedAtMs!=null):-1;
 const rows=[];
 for await(const row of pagesOf('thread/items/list',{threadId,turnId:turn.id,sortDirection:tail?'desc':'asc'})){
  if(row.turnId!==turn.id||!row.item?.id)throw Error("invalid item");
  if(row.item.type==='reasoning')delete row.item.content;
  rows.push(row);
  if(anchor>=0&&row.item.id===old[anchor].item.id)return old.slice(0,anchor).concat(rows.reverse());
 }
 return tail?rows.reverse():rows;
}
async function capture(t){
 const threadId=t.id;
 if(!/^[a-f0-9-]{36}$/.test(threadId))throw Error('invalid id');
 const dest=path.join(dir,threadId+'.work');
 const stamp=dest+'.stamp';
 const version=String(t.updatedAt);
 const idle=t.status?.type==='idle';
 if (idle && fs.existsSync(stamp) && Date.now()-fs.statSync(stamp).mtimeMs < 86400000) {
   const cached = fs.readFileSync(stamp,'utf8');
   if (cached === version && fs.existsSync(dest)) return 'cached';
   if (cached === 'empty:'+version && !fs.existsSync(dest)) return 'empty';
 }
 const previous=new Map();
 if(fs.existsSync(dest)){
  let current;
  for(const line of fs.readFileSync(dest,'utf8').trimEnd().split('\n')){
   const row=JSON.parse(line);
   if(row.turn){
    current={turn:row.turn,rows:[]};previous.set(row.turn.id,current)
   }else current.rows.push(row)
  }
 }
 const turns=[];
 for await(const {items,itemsView,metadata,...turn} of pagesOf('thread/turns/list',{threadId,sortDirection:'asc'}))turns.push(turn);
 if (!turns.length) {
   if (previous.size) throw Error("previously recorded turns missing");
   if (idle) fs.writeFileSync(stamp,'empty:'+version);
   return 'empty';
 }
 const seen=new Set(turns.map(t=>t.id));
 if(seen.size!==turns.length||[...previous.keys()].some(key=>!seen.has(key)))throw Error('turn coverage regressed');
 const tmp=dest+'.partial';
 const out=fs.openSync(tmp,'w',0o600);
 const write=row=>fs.writeFileSync(out,JSON.stringify(row)+'\n');
 let count=0;
 try {
 for(const turn of turns){
  const prev=previous.get(turn.id);
  const rows=await getRows(threadId,turn,prev);
  const ids=new Set(rows.map(r=>r.item.id));
  if(ids.size!==rows.length||prev?.rows.some(r=>r.completedAtMs!=null&&!ids.has(r.item.id)))throw Error('item coverage regressed');
  write({turn});
  for(const row of rows)write(row);
  count+=rows.length;
 }
 }finally{fs.closeSync(out)}
 if(!count)throw Error("no items");
 fs.renameSync(tmp,dest);
 fs.writeFileSync(stamp,idle&&!turns.some(t=>t.status==='inProgress')?version:'');
 return 'fetched';
}
try{
 const threads=new Map();
 for(const archived of [false,true])for await(const t of pagesOf('thread/list',{archived})){
 if(!t.ephemeral&&t.source?.custom==='codex-cloud-agent')threads.set(t.id,t)
 }
 const stats = {listed:threads.size, fetched:0, cached:0, empty:0, failed:0};
 const queue=[...threads.values()];
 async function worker(){
 while(queue.length){
 const t=queue.shift();
 try {
   stats[await capture(t)]++;
 } catch(e) {
   console.error('capture failed',t.id,e.message.slice(0,80));
   stats.failed++;
   process.exitCode=1;
 }
 }
 }
 await Promise.all([worker(),worker(),worker()]);
 console.log('Work coverage', JSON.stringify(stats));
}finally{socket.close()}
