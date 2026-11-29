/* Mise à jour réseau prioritaire avec accès hors connexion aux pages déjà visitées. */
const CACHE_NAME = "feps-site-runtime-v1";
const OFFLINE_NOTICE = "<style id=\"feps-offline-notice-style\">\n#feps-offline-notice[hidden]{display:none!important}\n#feps-offline-notice{position:fixed;z-index:2147483000;left:50%;bottom:calc(16px + env(safe-area-inset-bottom));transform:translateX(-50%);width:min(540px,calc(100vw - 24px));display:flex;align-items:center;gap:12px;padding:13px 15px;border:1px solid #d17934;border-radius:12px;background:#fff8ec;color:#29241e;box-shadow:0 10px 34px rgba(32,32,30,.2);font:14px/1.45 system-ui,-apple-system,\"Segoe UI\",sans-serif}\n#feps-offline-notice .feps-offline-mark{flex:none;width:27px;height:27px;display:grid;place-items:center;border-radius:50%;background:#e97432;color:#fff;font-weight:800}\n#feps-offline-notice .feps-offline-text{flex:1}\n#feps-offline-notice button{flex:none;width:34px;height:34px;border:0;border-radius:50%;background:transparent;color:#29241e;font-size:24px;line-height:1;cursor:pointer}\n#feps-offline-notice button:hover{background:#f0e7d9}\n@media(max-width:480px){#feps-offline-notice{bottom:calc(10px + env(safe-area-inset-bottom));font-size:13px;padding:11px 12px}}\n</style>\n<aside id=\"feps-offline-notice\" role=\"status\" aria-live=\"polite\" hidden>\n  <span class=\"feps-offline-mark\" aria-hidden=\"true\">!</span>\n  <span class=\"feps-offline-text\"><strong>Hors connexion.</strong> Pas de connexion Internet. Les pages déjà visitées et enregistrées restent accessibles.</span>\n  <button type=\"button\" aria-label=\"Fermer le message\" title=\"Fermer\">×</button>\n</aside>\n<script id=\"feps-offline-notice-script\">\n(function(){\n  var notice=document.getElementById(\"feps-offline-notice\");\n  if(!notice)return;\n  var storageKey=\"feps-offline-warning-shown\";\n  var alreadyWarned=false;\n  var timer=null;\n  try{alreadyWarned=sessionStorage.getItem(storageKey)===\"1\";}catch(e){}\n  function hide(){notice.hidden=true;if(timer){clearTimeout(timer);timer=null;}}\n  function show(){\n    if(alreadyWarned)return;\n    alreadyWarned=true;\n    try{sessionStorage.setItem(storageKey,\"1\");}catch(e){}\n    notice.hidden=false;\n    if(timer)clearTimeout(timer);\n    timer=setTimeout(hide,1000);\n  }\n  function online(){\n    hide();\n    alreadyWarned=false;\n    try{sessionStorage.removeItem(storageKey);}catch(e){}\n  }\n  notice.querySelector(\"button\").addEventListener(\"click\",hide);\n  if(navigator.onLine){try{sessionStorage.removeItem(storageKey);}catch(e){}alreadyWarned=false;}\n  if(!navigator.onLine||window.__FEPS_OFFLINE_CACHED__)show();\n  window.addEventListener(\"offline\",show);\n  window.addEventListener(\"online\",online);\n  if(\"serviceWorker\"in navigator)navigator.serviceWorker.addEventListener(\"message\",function(event){\n    if(event.data&&event.data.type===\"FEPS_OFFLINE_CACHE\")show();\n  });\n})();\n</script>";

self.addEventListener("install", function (event) {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener("activate", function (event) {
  event.waitUntil(self.clients.claim());
});

async function addOfflineNotice(response, showOffline) {
  const type = response.headers.get("content-type") || "";
  if (!type.toLowerCase().includes("text/html")) return response;

  let body = await response.clone().text();
  if (!body.includes('id="feps-offline-notice"')) {
    const closingBody = body.toLowerCase().lastIndexOf("</body>");
    body = closingBody >= 0
      ? body.slice(0, closingBody) + OFFLINE_NOTICE + body.slice(closingBody)
      : body + OFFLINE_NOTICE;
  }
  if (showOffline && !body.includes("__FEPS_OFFLINE_CACHED__")) {
    const flag = "<script>window.__FEPS_OFFLINE_CACHED__=true;</script>";
    const closingHead = body.toLowerCase().lastIndexOf("</head>");
    body = closingHead >= 0
      ? body.slice(0, closingHead) + flag + body.slice(closingHead)
      : flag + body;
  }

  const headers = new Headers(response.headers);
  ["content-length", "content-encoding", "content-md5", "etag", "last-modified"].forEach(function (name) {
    headers.delete(name);
  });
  return new Response(body, {
    status: response.status,
    statusText: response.statusText,
    headers: headers
  });
}

async function notifyOffline(event) {
  try {
    const clients = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    clients.forEach(function (client) {
      client.postMessage({ type: "FEPS_OFFLINE_CACHE" });
    });
  } catch (_) {}
}

async function storeResponse(event, request, response) {
  if (!response || response.status !== 200 || response.type !== "basic") return;
  const job = caches.open(CACHE_NAME).then(function (cache) {
    return cache.put(request, response.clone());
  }).catch(function () {});
  event.waitUntil(job);
}

async function primeUrls(urls) {
  const cache = await caches.open(CACHE_NAME);
  const unique = Array.from(new Set(urls));
  await Promise.all(unique.map(async function (value) {
    try {
      const url = new URL(value, self.location.href);
      if (url.origin !== self.location.origin) return;
      const response = await fetch(url.href, { cache: "no-cache" });
      if (!response.ok || response.status !== 200 || response.type !== "basic") return;
      const prepared = (response.headers.get("content-type") || "").toLowerCase().includes("text/html")
        ? await addOfflineNotice(response, false)
        : response;
      await cache.put(url.href, prepared.clone());
    } catch (_) {}
  }));
}

self.addEventListener("message", function (event) {
  const data = event.data || {};
  if (data.type !== "FEPS_PRIME_CACHE" || !Array.isArray(data.urls)) return;
  event.waitUntil(primeUrls(data.urls));
});

self.addEventListener("fetch", function (event) {
  const request = event.request;
  if (request.method !== "GET") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  event.respondWith((async function () {
    try {
      const network = await fetch(request, {
        cache: request.mode === "navigate" ? "no-store" : "no-cache"
      });
      if (!network.ok && network.status < 500) return network;
      if (!network.ok) throw new Error("Le serveur n’est pas disponible");
      const response = request.mode === "navigate"
        ? await addOfflineNotice(network, false)
        : network;
      await storeResponse(event, request, response);
      return response;
    } catch (_) {
      const cache = await caches.open(CACHE_NAME);
      let cached = await cache.match(request);
      if (!cached) {
        try {
          const browserCache = await fetch(request.url, {
            cache: "only-if-cached",
            mode: "same-origin",
            credentials: "same-origin"
          });
          if (browserCache.ok) {
            cached = request.mode === "navigate"
              ? await addOfflineNotice(browserCache, false)
              : browserCache;
            await cache.put(request, cached.clone());
          }
        } catch (_) {}
      }
      await notifyOffline(event);
      if (!cached) return Response.error();
      return request.mode === "navigate"
        ? await addOfflineNotice(cached, true)
        : cached;
    }
  })());
});
