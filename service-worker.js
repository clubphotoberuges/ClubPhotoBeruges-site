/* Le site est servi en réseau, sans réponse périmée issue d'un cache local. */
const OFFLINE_HTML = '<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="theme-color" content="#f3f0e8"><title>Connexion nécessaire</title><body style="margin:0;background:#f3f0e8;color:#20201e;font:16px/1.6 system-ui,sans-serif"><main style="max-width:620px;margin:15vh auto;padding:24px"><h1>Connexion nécessaire</h1><p>Pour afficher la dernière version publiée du site, connectez-vous à Internet puis relancez l’application.</p><button onclick="location.reload()" style="padding:12px 18px">Réessayer</button></main></body></html>';

self.addEventListener("install", function (event) {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener("activate", function (event) {
  event.waitUntil(self.clients.claim());
});

self.addEventListener("fetch", function (event) {
  const request = event.request;
  if (request.method !== "GET") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  /* Chaque ouverture demande directement la page à GitHub Pages en HTTPS.
     Les ressources du site revalident aussi leur version auprès du serveur. */
  const cacheMode = request.mode === "navigate" ? "no-store" : "no-cache";
  event.respondWith(
    fetch(request, { cache: cacheMode }).catch(function () {
      if (request.mode !== "navigate") throw new Error("Réseau indisponible");
      return new Response(OFFLINE_HTML, {
        status: 503,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "no-store"
        }
      });
    })
  );
});
