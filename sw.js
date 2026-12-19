const C="kickkecil-v34";
const F=["./","index.html","manifest.webmanifest","icon-180.png","icon-192.png","icon-512.png","icon-maskable-512.png"];
const CACHE_HOSTS=[self.location.host,"cdn.jsdelivr.net","fonts.googleapis.com","fonts.gstatic.com"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(C).then(c=>c.addAll(F)));self.skipWaiting()});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
self.addEventListener("fetch",e=>{
  const u=new URL(e.request.url);
  if(e.request.method!=="GET"||!CACHE_HOSTS.includes(u.host))return;
  e.respondWith((u.host===self.location.host?fetch(new Request(e.request.url,{cache:"no-cache",credentials:"same-origin"})):fetch(e.request)).then(r=>{if(r.ok){const cp=r.clone();caches.open(C).then(c=>c.put(e.request,cp))}return r})
    .catch(()=>caches.match(e.request,{ignoreSearch:u.host===self.location.host}).then(r=>r||(u.host===self.location.host?caches.match("index.html"):Response.error()))));
});
/* emergency push */
self.addEventListener("push",e=>{
  let d={};try{d=e.data?e.data.json():{}}catch(_){d={body:e.data&&e.data.text()}}
  e.waitUntil(self.registration.showNotification(d.title||"KickKecil",{
    body:d.body||"",tag:d.tag||"kickkecil",renotify:true,requireInteraction:true,
    vibrate:[600,250,600,250,900],icon:"icon-192.png",badge:"icon-192.png",data:{url:d.url||"./"}
  }));
});
self.addEventListener("notificationclick",e=>{
  e.notification.close();
  const tg=e.notification.tag||"",pre=tg.startsWith("alert-")?tg.replace(/-\d+$/,""):"";
  if(pre)self.registration.getNotifications().then(ns=>ns.forEach(n=>{if((n.tag||"").startsWith(pre))n.close()})).catch(()=>{});
  const url=new URL((e.notification.data&&e.notification.data.url)||"./",self.location.origin).href;
  e.waitUntil(clients.matchAll({type:"window",includeUncontrolled:true}).then(cs=>{
    for(const c of cs){if(c.url.startsWith(self.registration.scope)&&"focus" in c){if("navigate" in c)c.navigate(url).catch(()=>{});return c.focus()}}
    return clients.openWindow(url);
  }));
});
