/* Retrait du Service Worker général du site Club Photo.
 * Ce fichier reste disponible à son ancienne adresse pour permettre aux
 * navigateurs qui l'avaient installé de le désactiver automatiquement.
 * Ne jamais toucher aux caches ou aux inscriptions des PWA indépendantes.
 */
self.addEventListener('install', event => {
  event.waitUntil(self.skipWaiting());
});
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    try {
      const names = await caches.keys();
      await Promise.allSettled(names.filter(name => name.startsWith('feps-site-runtime-')).map(name => caches.delete(name)));
    } finally {
      await self.registration.unregister();
    }
  })());
});
// Aucun gestionnaire fetch : les requêtes suivent le cache HTTP normal.
