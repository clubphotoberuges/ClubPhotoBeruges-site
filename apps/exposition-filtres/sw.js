const CACHE_NAME = 'pose-filtres-shell-v92-native';
const OWNED_CACHES = ['pose-filtres-shell-'];
const APP_SHELL = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icons/apple-touch-icon.png',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/icon-192-maskable.png',
  './icons/icon-512-maskable.png',
  './images/zone-system-exemple.jpeg'
];

self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE_NAME).then(cache => cache.addAll(APP_SHELL)));
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter(name => OWNED_CACHES.some(prefix => name.startsWith(prefix)) && name !== CACHE_NAME).map(name => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  const type = event.data?.type;
  if (type === 'APPLY_EXPOSURE_UPDATE') {
    event.waitUntil(self.skipWaiting());
    return;
  }
  if (type !== 'CHECK_EXPOSURE_CACHE' && type !== 'REPAIR_EXPOSURE_CACHE') return;
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    if (type === 'REPAIR_EXPOSURE_CACHE') await cache.addAll(APP_SHELL);
    const base = self.registration.scope;
    const ready = (await Promise.all(APP_SHELL.map(path => cache.match(new URL(path, base).href)))).every(Boolean);
    event.ports?.[0]?.postMessage({type:'EXPOSURE_CACHE_STATUS', ready});
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (request.mode === 'navigate') {
    event.respondWith((async () => {
      try { return await fetch(request); }
      catch { return (await caches.match(new URL('./index.html', self.registration.scope).href)) || Response.error(); }
    })());
    return;
  }
  event.respondWith((async () => {
    const cached = await caches.match(request);
    if (cached) return cached;
    try {
      const response = await fetch(request);
      if (response.ok) {
        const cache = await caches.open(CACHE_NAME);
        await cache.put(request, response.clone());
      }
      return response;
    } catch {
      return Response.error();
    }
  })());
});
