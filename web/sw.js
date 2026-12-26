const CACHE = "go9", PATIENCE = 2000;
const FILES = ["./", "index.html", "app.js", "i18n.js", "worker.js", "../core/engine.js", "manifest.webmanifest", "icons/icon-180.png", "icons/icon-192.png", "icons/icon-512.png"];
const keep = async (request, response) => {
  if (response.ok) await (await caches.open(CACHE)).put(request, response.clone());
  return response;
};
const answer = async request => {
  const cached = await caches.match(request, { ignoreSearch: true });
  const fresh = fetch(request).then(response => keep(request, response));
  if (!cached) return fresh;
  const late = new Promise(resolve => setTimeout(resolve, PATIENCE, cached));
  return Promise.race([fresh.then(response => response.ok ? response : cached, () => cached), late]);
};
self.addEventListener("install", e => e.waitUntil(caches.open(CACHE).then(cache => cache.addAll(FILES)).then(() => self.skipWaiting())));
self.addEventListener("activate", e => e.waitUntil(self.clients.claim()));
self.addEventListener("fetch", e => {
  if (e.request.method === "GET" && new URL(e.request.url).origin === self.location.origin) e.respondWith(answer(e.request));
});
