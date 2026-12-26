const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');
const { join } = require('node:path');

const source = readFileSync(join(__dirname, '../web/push-sw.js'), 'utf8');
const route = { route: '/agenda/abc', kind: 'PRESENCE_REMINDER', teamId: 'equipe' };
const payload = { title: 'Você confirma presença?', data: route, actionToken: 'credencial-de-teste' };

function worker({ maxActions = 2, online = true, open = false } = {}) {
  const listeners = {};
  const shown = [];
  const requests = [];
  const windows = [];
  const messages = [];
  let focused = false;
  const client = {
    url: 'https://app.example/',
    focus: () => { focused = true; },
    postMessage: (value) => messages.push(value),
  };
  const self = {
    location: new URL('https://app.example/push-sw.js?api=https://api.example/api/v1'),
    Notification: { maxActions },
    addEventListener: (name, callback) => { listeners[name] = callback; },
    registration: {
      scope: 'https://app.example/push/',
      showNotification: (title, options) => shown.push({ title, ...options }),
    },
    clients: {
      matchAll: async () => open ? [client] : [],
      openWindow: async (url) => windows.push(url),
    },
  };
  runInNewContext(source, { self, URL, AbortSignal, fetch: async (url, options) => {
    requests.push({ url: url.href, options });
    if (!online) throw Error('offline');
    return { status: 204 };
  } });
  const send = (type, event) => new Promise((resolve) => {
    listeners[type]({ ...event, waitUntil: resolve });
  });
  const push = () => send('push', { data: { json: () => payload } });
  const click = (action = '') => send('notificationclick', {
    action, notification: { data: shown.at(-1).data, close() {} },
  });
  return { shown, requests, windows, messages, push, click, focused: () => focused };
}

test('Confirmo envia só o token ao endereço do build e atualiza a aba sem focar', async () => {
  const w = worker({ open: true });
  await w.push();
  const [button] = w.shown[0].actions;
  assert.equal(button.title, 'Confirmo');
  await w.click(button.action);
  const [{ url, options }] = w.requests;
  assert.equal(url, 'https://api.example/api/v1/notifications/confirm-presence');
  assert.equal(options.credentials, 'omit');
  assert.equal(options.redirect, 'error');
  assert.deepEqual(JSON.parse(options.body), { token: payload.actionToken });
  assert.equal(w.shown.at(-1).title, 'Presença confirmada');
  assert.equal(w.shown.at(-1).data.actionToken, undefined);
  assert.equal(w.messages[0].type, 'pauta-presence-confirmed');
  assert.equal(w.messages[0].route, route.route);
  assert.equal(w.focused(), false);
  assert.equal(w.windows.length, 0);
});

test('sem rede o corpo do aviso ainda abre a escala', async () => {
  const w = worker({ online: false });
  await w.push();
  await w.click('confirm-presence');
  assert.equal(w.shown.at(-1).title, 'Não foi possível confirmar');
  assert.equal(w.windows.length, 0);
  await w.click();
  const url = new URL(w.windows[0]);
  assert.deepEqual(JSON.parse(url.searchParams.get('pushTap')), route);
  assert.equal(url.hash, '#/agenda/abc');
});

test('o toque no corpo do aviso original nunca leva a credencial à URL', async () => {
  const w = worker();
  await w.push();
  await w.click();
  assert.deepEqual(JSON.parse(new URL(w.windows[0]).searchParams.get('pushTap')), route);
  assert.equal(w.requests.length, 0);
});

test('sem suporte a botões mantém o aviso e a rota', async () => {
  const w = worker({ maxActions: 0 });
  await w.push();
  assert.equal(w.shown[0].actions, undefined);
  assert.equal(w.shown[0].data.actionToken, undefined);
  await w.click();
  assert.equal(new URL(w.windows[0]).hash, '#/agenda/abc');
});
