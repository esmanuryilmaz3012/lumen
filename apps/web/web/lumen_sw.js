// Lumen service worker: hub kapalıyken ve internet yokken uygulamanın
// açılması için (ADR-030). Yalnızca aynı kökenden gelen uygulama dosyalarını
// önbelleğe alır; API yanıtları (öğrenci verisi) asla önbelleğe girmez.
//
// Dosya listesi ve sürüm hub'ın ürettiği lumen-precache.json'dadır. Sayfa her
// açıldığında liste denetlenir; sürüm değiştiyse yeni dosyalar yeni bir
// önbelleğe indirilir, sonra eskisi silinir.
'use strict';

const PREFIX = 'lumen-app-';
const MANIFEST = 'lumen-precache.json';

async function fetchManifest() {
  const res = await fetch(MANIFEST, { cache: 'no-store' });
  if (!res.ok) throw new Error('precache listesi alınamadı: ' + res.status);
  return res.json();
}

async function currentCacheName() {
  const names = await caches.keys();
  return names.find((n) => n.startsWith(PREFIX));
}

// Yeni sürümü tamamen indirir; yarım kalırsa eski önbellek korunur.
async function install(manifest) {
  const name = PREFIX + manifest.version;
  const existing = await currentCacheName();
  if (existing === name) return;
  const cache = await caches.open(name);
  try {
    await cache.addAll(
      manifest.files.map((f) => new Request(f, { cache: 'no-store' })),
    );
  } catch (e) {
    await caches.delete(name);
    throw e;
  }
  for (const n of await caches.keys()) {
    if (n.startsWith(PREFIX) && n !== name) await caches.delete(n);
  }
}

async function refresh() {
  try {
    await install(await fetchManifest());
  } catch (e) {
    // Hub kapalı: eldeki önbellekle devam.
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    fetchManifest()
      .then(install)
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

function isApi(url) {
  return url.pathname.startsWith('/api/') || url.pathname === '/health';
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  const url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;
  if (isApi(url) || url.pathname.endsWith('/' + MANIFEST)) return;

  if (req.mode === 'navigate') {
    // Sayfa: önce ağ (güncel sürüm), olmazsa önbellekteki index.html.
    event.waitUntil(refresh());
    event.respondWith(
      fetch(req).catch(async () => {
        const name = await currentCacheName();
        const cache = name && (await caches.open(name));
        return (
          (cache && (await cache.match('index.html'))) ||
          new Response('Lumen çevrimdışı: uygulama henüz önbellekte değil.', {
            status: 503,
            headers: { 'content-type': 'text/plain; charset=utf-8' },
          })
        );
      }),
    );
    return;
  }

  // Uygulama dosyaları: önce önbellek, yoksa ağ.
  event.respondWith(
    (async () => {
      const name = await currentCacheName();
      if (name) {
        const hit = await (await caches.open(name)).match(req, {
          ignoreSearch: true,
        });
        if (hit) return hit;
      }
      return fetch(req);
    })(),
  );
});
