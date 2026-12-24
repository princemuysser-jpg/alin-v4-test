/* Dedicated ALIN Business push worker: only notifies opted-in business users. */
// App-icon badge: counts pushes since the dashboard was last opened.
const BADGE_KEY=()=>new Request(new URL('__alin_badge_count',self.registration.scope).href);
async function readBadge(){
  try{const c=await caches.open('alin-business-badge');const r=await c.match(BADGE_KEY());return r?(Number(await r.text())||0):0;}
  catch(_){return 0;}
}
async function writeBadge(n){
  try{const c=await caches.open('alin-business-badge');await c.put(BADGE_KEY(),new Response(String(n)));}catch(_){}
  try{
    if(n>0&&self.navigator.setAppBadge)await self.navigator.setAppBadge(n);
    else if(n<=0&&self.navigator.clearAppBadge)await self.navigator.clearAppBadge();
  }catch(_){}
}
let badgeQueue=Promise.resolve();
const bumpBadge=()=>badgeQueue=badgeQueue.then(async()=>writeBadge(Math.min((await readBadge())+1,99)));
const clearBadge=()=>badgeQueue=badgeQueue.then(()=>writeBadge(0));
self.addEventListener('message',event=>{
  if(event.data?.type==='alin-business-badge-clear')event.waitUntil(clearBadge());
});
self.addEventListener('push',event=>{
  let data={};
  try{data=event.data?.json()||{}}catch(_){data={body:event.data?.text()||''}}
  const title=String(data.title||'لوحة تحكم منصة الين — طلب جديد').slice(0,160);
  const target=new URL('./',self.registration.scope);
  const raw=String(data.url||'');
  const match=raw.match(/[?&](?:order|order_id)=([^&]+)/);
  if(match)target.searchParams.set('order',decodeURIComponent(match[1]));
  const options={body:String(data.body||data.message||'وصل طلب جديد').slice(0,500),tag:String(data.tag||data.notification_id||'alin-business-order'),renotify:true,requireInteraction:true,
    icon:'./icons/business-icon-192.png',badge:'./icons/business-icon-192.png',vibrate:[350,150,350,150,600],data:{url:target.href}};
  event.waitUntil(Promise.all([
    self.registration.showNotification(title,options),
    clients.matchAll({type:'window',includeUncontrolled:true}).then(windows=>{
      let seen=false;
      windows.forEach(client=>{
        if(client.visibilityState==='visible'){
          seen=true;
          client.postMessage({type:'alin-business-push-received'});
        }
      });
      // Only count orders the admin has not already seen on screen.
      if(!seen)return bumpBadge();
    }),
  ]));
});
self.addEventListener('notificationclick',event=>{
  event.notification.close();
  const url=event.notification.data?.url||new URL('./',self.registration.scope).href;
  event.waitUntil(clients.matchAll({type:'window',includeUncontrolled:true}).then(async windows=>{
    const existing=windows.find(c=>new URL(c.url).pathname.startsWith(new URL(self.registration.scope).pathname));
    if(existing){await existing.focus();await existing.navigate(url);return;}
    return clients.openWindow(url);
  }));
});
