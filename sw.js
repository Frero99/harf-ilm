/* Harf Ilm service worker: makes the app, the Quran text and saved recitations work offline. */
const SHELL='harfora-shell-v10', DATA='harfora-data', AUD='harfora-audio';
const SHELL_FILES=['./','./index.html','./manifest.webmanifest','./icon-192.png','./icon-512.png','./apple-touch-icon.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(SHELL).then(c=>c.addAll(SHELL_FILES)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith('harfora-shell')&&k!==SHELL).map(k=>caches.delete(k)))).then(()=>caches.open('harfora-data')).then(c=>c.keys().then(rs=>Promise.all(rs.filter(r=>/api\.quran\.com/.test(r.url)).map(r=>c.delete(r))))).then(()=>self.clients.claim()))});

async function ranged(req,res){ // Safari needs 206 range responses for audio
  const range=req.headers.get('range'); if(!range||!res||res.status!==200) return res;
  const buf=await res.arrayBuffer(); const m=/bytes=(\d*)-(\d*)/.exec(range); if(!m) return new Response(buf,{status:200,headers:res.headers});
  const size=buf.byteLength; let start=m[1]?+m[1]:0, end=m[2]?+m[2]:size-1; if(!m[1]&&m[2]){start=size-+m[2];end=size-1}
  end=Math.min(end,size-1);
  return new Response(buf.slice(start,end+1),{status:206,headers:{'Content-Type':res.headers.get('Content-Type')||'audio/mpeg','Content-Range':`bytes ${start}-${end}/${size}`,'Content-Length':String(end-start+1),'Accept-Ranges':'bytes'}});
}
const u0=x=>new URL(x);
async function audio(req){
  const c=await caches.open(AUD); const url=req.url;
  let hit=await c.match(url);
  if(!hit&&u0(url).hostname!=='everyayah.com'&&u0(url).hostname!=='archive.org'&&req.headers.get('range')) return fetch(req); // stream big surah files; "Save" in the app stores them
  if(!hit){ try{ const res=await fetch(url,{mode:'cors'}); if(res.ok){ await c.put(url,res.clone()); hit=res } else return res }catch(e){ return fetch(req) } }
  return ranged(req,hit.clone());
}
/* Quran Foundation content (tafsīr) may be kept for at most 7 days: keep a dated copy, use it only while it is fresh */
const QFC='harfora-qf',WEEK=6.5*864e5;
async function qfWeek(req){const c=await caches.open(QFC);const hit=await c.match(req.url);const at=hit?+hit.headers.get('x-saved-at')||0:0;
 if(hit&&Date.now()-at<WEEK){return hit}
 try{const res=await fetch(req);if(res.ok){const b=await res.clone().blob();const h=new Headers(res.headers);h.set('x-saved-at',String(Date.now()));c.put(req.url,new Response(b,{status:200,headers:h}))}return res}
 catch(e){if(hit)await c.delete(req.url);throw e}}
async function cacheFirst(req,name){const c=await caches.open(name);const hit=await c.match(req.url);if(hit)return hit;const res=await fetch(req);if(res.ok)c.put(req.url,res.clone());return res}
async function networkFirst(req,name){const c=await caches.open(name);try{const res=await fetch(req);if(res.ok)c.put(req.url,res.clone());return res}catch(e){const hit=await c.match(req.url,{ignoreSearch:false});if(hit)return hit;throw e}}
self.addEventListener('fetch',e=>{
  const req=e.request; if(req.method!=='GET') return; const u=new URL(req.url);
  if(u.hostname==='everyayah.com'||u.hostname==='cdn.mp3quran.net'||(u.hostname==='www.hisnmuslim.com'&&u.pathname.startsWith('/audio/'))||(u.hostname==='archive.org'&&/\/download\/(azan-alafasy|adhan\.notifications|MakkahFajrAdhan|AzanMagribDomeOfRock)/.test(u.pathname))){e.respondWith(audio(req));return}
  if(u.hostname==='www.hisnmuslim.com'&&u.pathname.startsWith('/api/')){e.respondWith(cacheFirst(req,DATA));return}
  if(u.hostname==='www.mp3quran.net'&&u.pathname.includes('ayat_timing')){e.respondWith(cacheFirst(req,DATA));return}
  if(u.hostname==='api.quran.com'&&u.pathname.includes('/tafsirs/')){e.respondWith(qfWeek(req));return}
  if(u.origin===location.origin&&/\/(data\/(quran\/|mutashabihat|tafsir\/|tajweed\/|timings\/)|models\/|vendor\/)/.test(u.pathname)){e.respondWith(cacheFirst(req,DATA));return}
  if(/fonts\.(googleapis|gstatic)\.com$/.test(u.hostname)){e.respondWith(cacheFirst(req,DATA));return}
  if(u.hostname==='api.quran.com'){e.respondWith(qfWeek(req));return}
  if(u.origin===location.origin){e.respondWith(networkFirst(req,SHELL).catch(()=>caches.match('./index.html')));return}
});
