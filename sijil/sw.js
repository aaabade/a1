// سجل تماريني — service worker: يعمل التطبيق دون اتصال، والبيانات تُزامن من الصفحة نفسها
const V = 'sijil-v2.0.0';
const SHELL = ['./', './index.html', './manifest.webmanifest', './icon-192.png', './icon-512.png', './apple-touch-icon.png'];
const LIB = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js';

self.addEventListener('install', e => {
  e.waitUntil(caches.open(V).then(async c => {
    await c.addAll(SHELL);
    try { await c.add(new Request(LIB, { mode: 'cors' })); } catch (x) {}
  }));
  self.skipWaiting();
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys()
    .then(ks => Promise.all(ks.filter(k => k !== V).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET') return;
  const u = new URL(r.url);
  if (u.hostname.endsWith('supabase.co')) return; // البيانات لا تُخزن هنا أبدًا
  if (r.mode === 'navigate') {
    // الشبكة أولًا لتصل التحديثات، ثم النسخة المخزنة عند انقطاع الاتصال
    e.respondWith(fetch(r).then(res => {
      if (res.ok) { const c = res.clone(); caches.open(V).then(x => x.put('./index.html', c)); }
      return res;
    }).catch(() => caches.match('./index.html')));
    return;
  }
  e.respondWith(caches.match(r).then(m => m || fetch(r).then(res => {
    const mine = u.origin === location.origin || u.href === LIB || u.hostname.endsWith('gstatic.com') || u.hostname.endsWith('googleapis.com');
    if (res.ok && mine) { const c = res.clone(); caches.open(V).then(x => x.put(r, c)); }
    return res;
  })));
});
