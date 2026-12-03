// Service worker da casca offline do Pauta (PWA / Flutter Web).
//
// Os dados (escalas, letras e cifras) já ficam no localStorage pelo app;
// este worker guarda os arquivos da casca (HTML, JS, CanvasKit e fontes)
// para o app conseguir abrir sem internet depois do primeiro acesso.
//
// Estratégia: rede primeiro para tudo da mesma origem, caindo no cache só
// quando a rede falha ou passa de 4 s (Wi-Fi lento de igreja). Como
// `main.dart.js` não tem hash no nome, rede primeiro garante que com
// internet o app nunca fique preso numa versão antiga.
//
// Não toca no `push-sw.js` (escopo `push/`) nem na API (outra origem).

const CACHE_NAME = 'pauta-shell-v1';
const NETWORK_TIMEOUT_MS = 4000;

// O Flutter 3.44 carrega `canvaskit/chromium/` no Chrome/Edge (Blink) e
// `canvaskit/` no Safari (iPhone) e Firefox. `Intl.v8BreakIterator` só existe
// no V8/Chromium; `ImageDecoder` não é exposto em ServiceWorkerGlobalScope,
// por isso não entra na checagem. Pré-cachear só a variante deste navegador
// evita baixar ~6 MB sem uso.
function canvasKitAssets() {
  const isChromium =
    typeof Intl !== 'undefined' &&
    typeof Intl.v8BreakIterator !== 'undefined' &&
    typeof Intl.Segmenter !== 'undefined';
  const dir = isChromium ? './canvaskit/chromium/' : './canvaskit/';
  return [`${dir}canvaskit.js`, `${dir}canvaskit.wasm`];
}

// Essenciais para o primeiro quadro subir sem internet.
function coreAssets() {
  return [
    './',
    './index.html',
    './flutter_bootstrap.js',
    './flutter.js',
    './main.dart.js',
    './pauta-web.js',
    './manifest.json',
    './assets/FontManifest.json',
    './assets/AssetManifest.bin.json',
    ...canvasKitAssets(),
  ];
}

// Complementares pedidos na abertura e no modo culto (se algum mudar de nome
// numa atualização do Flutter, não impede a instalação do worker).
const OPTIONAL_ASSETS = [
  './favicon.png',
  './icons/Icon-192.png',
  './version.json',
  './assets/AssetManifest.bin',
  './assets/assets/branding/pauta_symbol_on_dark.png',
  './assets/assets/branding/pauta_symbol_on_light.png',
  './assets/shaders/ink_sparkle.frag',
  './assets/shaders/stretch_effect.frag',
  './assets/packages/wakelock_plus/assets/no_sleep.js',
];

function scopeUrl(relativePath) {
  return new URL(relativePath, self.registration.scope).href;
}

async function precacheUrl(cache, relativePath) {
  const url = scopeUrl(relativePath);
  // `no-cache`: revalida no servidor, para não pré-cachear um arquivo velho
  // que ainda esteja no cache HTTP do navegador.
  const response = await fetch(url, { cache: 'no-cache', credentials: 'same-origin' });
  if (!response.ok) {
    throw new Error(`Falha ao pré-cachear ${relativePath}: HTTP ${response.status}`);
  }
  await cache.put(url, response.clone());
  return response;
}

// Descobre as fontes declaradas no `FontManifest.json` em vez de fixar nomes
// com versão (ex.: Font-Awesome-7) que quebrariam numa atualização de pacote.
async function precacheFonts(cache, fontManifestResponse) {
  if (!fontManifestResponse) return;
  try {
    const families = await fontManifestResponse.json();
    const fontPaths = [];
    for (const family of families) {
      for (const entry of family.fonts || []) {
        if (entry && entry.asset) {
          fontPaths.push(`./assets/${entry.asset}`);
        }
      }
    }
    await Promise.allSettled(fontPaths.map((path) => precacheUrl(cache, path)));
  } catch (_) {
    // Fontes ainda entram no cache conforme forem pedidas no fetch.
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const core = coreAssets();
      const responses = await Promise.all(
        core.map((path) => precacheUrl(cache, path)),
      );
      const fontManifestIndex = core.indexOf('./assets/FontManifest.json');
      await Promise.all([
        precacheFonts(cache, responses[fontManifestIndex]),
        Promise.allSettled(
          OPTIONAL_ASSETS.map((path) => precacheUrl(cache, path)),
        ),
      ]);
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      // Remove só as versões anteriores deste worker e os caches do
      // `flutter_service_worker.js` antigo; outros caches da origem ficam.
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter(
            (key) =>
              key !== CACHE_NAME &&
              (key.startsWith('pauta-shell-') || key.startsWith('flutter-')),
          )
          .map((key) => caches.delete(key)),
      );
      await self.clients.claim();
    })(),
  );
});

// No Safari (iPhone), devolver uma resposta marcada como `redirected` para uma
// navegação dentro do service worker falha o carregamento.
function cleanRedirect(response) {
  if (!response || !response.redirected) return response;
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers: response.headers,
  });
}

// Rede primeiro com timeout de 4 s. Com cópia local, aos 4 s entrega a cópia
// e deixa o download terminar em segundo plano (a próxima abertura pega a
// versão nova); e só troca a cópia quando o corpo chegou inteiro, para uma
// queda no meio do download não deixar a página sem nada. Sem cópia, espera
// a rede.
async function networkFirst(request, cacheKey, fallbackKey, onCacheDone) {
  const cache = await caches.open(CACHE_NAME);
  const key = cacheKey || request.url;
  const cached =
    (await cache.match(key)) ||
    (fallbackKey ? await cache.match(fallbackKey) : undefined);

  // `cache: 'no-cache'` revalida com o servidor (ETag / Last-Modified):
  // devolve 304 quando nada mudou e o arquivo novo assim que houver deploy.
  const network = fetch(request.url, {
    cache: 'no-cache',
    credentials: 'same-origin',
  }).then(async (response) => {
    if (
      response.status === 200 &&
      response.type === 'basic' &&
      !response.redirected
    ) {
      const stored = cache.put(key, response.clone());
      // Com cópia local, o sucesso é o corpo inteiro gravado.
      if (cached) await stored;
      else stored.catch(() => {});
    }
    return response;
  });
  network.catch(() => {}).finally(onCacheDone);

  const finish = (response) =>
    request.mode === 'navigate' ? cleanRedirect(response) : response;
  if (!cached) return finish(await network);

  const timeout = new Promise((resolve) =>
    setTimeout(() => resolve(null), NETWORK_TIMEOUT_MS),
  );
  let response;
  try {
    response = await Promise.race([network, timeout]);
  } catch (_) {
    return cached;
  }
  if (!response || response.status >= 500) return cached;
  return finish(response);
}

self.addEventListener('fetch', (event) => {
  const { request } = event;

  // Só GET entra no fluxo de cache (nunca POST/PUT/PATCH/DELETE).
  if (request.method !== 'GET') return;

  const url = new URL(request.url);

  // Nunca cacheia outra origem (a API fica em domínio separado).
  if (url.origin !== self.location.origin) return;

  // Deixa o escopo de Web Push intocado.
  const pushPrefix = new URL('./push/', self.registration.scope).pathname;
  if (url.pathname.startsWith(pushPrefix)) return;

  // Deixa o próprio navegador verificar atualizações dos service workers.
  if (
    url.pathname.endsWith('/app-sw.js') ||
    url.pathname.endsWith('/push-sw.js')
  ) {
    return;
  }

  let onCacheDone;
  const cacheDone = new Promise((resolve) => {
    onCacheDone = resolve;
  });
  event.waitUntil(cacheDone);

  if (request.mode === 'navigate') {
    const scopePath = new URL('./', self.registration.scope).pathname;
    const isRootEntry =
      url.pathname === scopePath || url.pathname === `${scopePath}index.html`;
    const indexUrl = scopeUrl('./index.html');
    // A casca (`/` ou `/index.html`, mesmo com `?pushTap=...`) grava sempre sob
    // `index.html`; páginas estáticas (`/privacidade`, `/termos`) guardam sob a
    // própria URL para não sobrescreverem a casca do app.
    const cacheKey = isRootEntry ? indexUrl : url.href;
    event.respondWith(networkFirst(request, cacheKey, indexUrl, onCacheDone));
    return;
  }

  event.respondWith(networkFirst(request, null, null, onCacheDone));
});
