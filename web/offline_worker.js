'use strict';

// Keeps a copy of the app so that it opens without a connection. Readings from
// Elexon are not copied here, because the app saves the last one itself.
const cacheName = 'app';

const canCopy = (url) => new URL(url).host === self.location.host;

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('message', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    await Promise.allSettled(
      event.data.filter(canCopy).map((url) => cache.add(url)),
    );
  })());
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method === 'GET' && canCopy(request.url)) {
    event.respondWith(latestOrCopy(request));
  }
});

async function latestOrCopy(request) {
  const cache = await caches.open(cacheName);
  try {
    const response = await fetch(request);
    if (response.ok) await cache.put(request, response.clone());
    return response;
  } catch (error) {
    const copy = await cache.match(request, { ignoreVary: true });
    if (copy) return copy;
    throw error;
  }
}
