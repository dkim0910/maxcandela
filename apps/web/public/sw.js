// Removes a service worker this site never had.
//
// Before GitHub Pages, maxcandela.com was a GoDaddy Website Builder page,
// and that page registered a Workbox worker at /sw.js. Browsers that
// visited it kept the worker: it served this site's images from its own
// cache ("images-fonts"), so after the 2026-12-14 deploy the home page
// still showed a menu capture from 2026-11-21. Found in Daniel's Chrome.
//
// While /sw.js was a 404 the browser's update check failed and the old
// worker stayed. Serving this file replaces it on the next visit: it
// deletes every cache the old worker made and unregisters itself. A
// browser with no registration never requests /sw.js, and nothing on this
// site registers a worker, so it does nothing for anyone else.
self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const name of await caches.keys()) await caches.delete(name);
      await self.registration.unregister();
    })(),
  );
});
