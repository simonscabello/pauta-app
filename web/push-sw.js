// Service worker dos avisos no navegador (Web Push).
//
// Desenha o aviso, confirma presença pelo botão e abre a escala pelo corpo.
//
// Registrado com escopo `push/` (ver `pauta-web.js`): o escopo não controla
// nenhuma página do app, e é isso que garante que ele nunca interfira no
// carregamento. Para receber aviso o escopo não importa.

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { title: event.data ? event.data.text() : '' };
  }
  const title = payload.title || 'Pauta';
  const data = payload.data || {};
  const withAction = payload.actionToken && confirmUrl && self.Notification?.maxActions > 0;
  event.waitUntil(show(title, payload.body, data, withAction ? payload.actionToken : null));
});

// A URL vem do dart-define do app que registrou este worker. Um worker de
// uma versão anterior, sem esse parâmetro, ainda exibe o aviso comum.
const api = new URL(self.location.href).searchParams.get('api');
const confirmUrl = api ? new URL(api + '/notifications/confirm-presence') : null;

function show(title, body, data, token) {
  return self.registration.showNotification(title, {
    body: body || '',
    icon: '../icons/Icon-192.png',
    badge: '../icons/badge-96.png',
    data: token ? { ...data, actionToken: token } : data,
    tag: data.route || undefined,
    ...(token ? { actions: [{ action: 'confirm-presence', title: 'Confirmo' }] } : {}),
  });
}

async function confirm(data, token) {
  let confirmed = false;
  try {
    const response = await fetch(confirmUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token }),
      credentials: 'omit',
      redirect: 'error',
      signal: AbortSignal.timeout(15000),
    });
    confirmed = response.status === 204;
  } catch (_) {
    // Sem rede também deixa a rota disponível no corpo do aviso.
  }
  await show(confirmed ? 'Presença confirmada' : 'Não foi possível confirmar',
    confirmed ? '' : 'Toque para abrir a escala.', data);
  if (confirmed) {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const client of windows) {
      client.postMessage({ type: 'pauta-presence-confirmed', route: data.route });
    }
  }
}

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  // Só metadados de navegação seguem para a aba ou para a URL de abertura.
  const { route, kind, teamId, actionToken } = event.notification.data || {};
  const data = { route, kind, teamId };
  if (event.action === 'confirm-presence' && actionToken && confirmUrl) {
    event.waitUntil(confirm(data, actionToken));
    return;
  }
  const root = new URL('../', self.registration.scope).href;

  event.waitUntil(
    (async () => {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      for (const client of windows) {
        if (!client.url.startsWith(root)) continue;
        // O app aberto troca de equipe e navega sozinho (PushCoordinator).
        await client.focus();
        client.postMessage({ type: 'pauta-push-tap', data });
        return;
      }
      // Nenhuma aba aberta: abre o app já na rota, e o toque vai na consulta
      // para o app trocar a equipe ativa assim que a sessão carregar.
      const url = new URL(root);
      url.searchParams.set('pushTap', JSON.stringify(data));
      url.hash = data.route ? `#${data.route}` : '';
      await self.clients.openWindow(url.href);
    })(),
  );
});
