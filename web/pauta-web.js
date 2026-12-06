// A ponte entre o app (Dart) e o que só o navegador sabe fazer: os avisos
// (Web Push), baixar um arquivo e, no fim do arquivo, o click do metrônomo. O Dart chama `window.pautaWeb` por
// `dart:js_interop` (lib/core/platform/web_bridge_web.dart).
//
// Em JavaScript, e não em Dart, porque registrar o service worker e esperar
// ele ficar ativo é uma sequência de promessas e eventos que fica curta aqui
// e longa e frágil do outro lado.
(function () {
  const SW_URL = 'push-sw.js';
  const SW_SCOPE = 'push/';

  const pending = [];
  let tapListener = null;

  function supported() {
    return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  }

  function isIos() {
    return /iPhone|iPad|iPod/.test(navigator.userAgent) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  }

  function standalone() {
    return window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  }

  function permission() {
    return 'Notification' in window ? Notification.permission : 'unsupported';
  }

  async function requestPermission() {
    if (!('Notification' in window)) return 'unsupported';
    try {
      return await Notification.requestPermission();
    } catch (_) {
      return Notification.permission;
    }
  }

  function base64UrlToBytes(value) {
    const padded = (value + '='.repeat((4 - (value.length % 4)) % 4))
      .replace(/-/g, '+')
      .replace(/_/g, '/');
    const raw = atob(padded);
    const bytes = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
    return bytes;
  }

  function sameKey(buffer, bytes) {
    if (!buffer) return false;
    const current = new Uint8Array(buffer);
    if (current.length !== bytes.length) return false;
    return current.every((byte, index) => byte === bytes[index]);
  }

  // `getRegistration('push/')` devolve o registro de escopo mais específico que
  // casa com o caminho: com o `app-sw.js` na raiz (`/`), devolveria o worker da
  // casca quando o `push-sw.js` ainda não foi registrado. Conferir o escopo
  // exato garante que os avisos continuem sempre no `push-sw.js`.
  async function existingPushRegistration() {
    const scope = new URL(SW_SCOPE, document.baseURI).href;
    const reg = await navigator.serviceWorker.getRegistration(SW_SCOPE);
    return reg && reg.scope === scope ? reg : null;
  }

  async function registration() {
    let reg = await existingPushRegistration();
    if (!reg) reg = await navigator.serviceWorker.register(SW_URL, { scope: SW_SCOPE });
    if (reg.active) return reg;
    const worker = reg.installing || reg.waiting;
    if (worker) {
      await new Promise((resolve) => {
        if (worker.state === 'activated') return resolve();
        worker.addEventListener('statechange', () => {
          if (worker.state === 'activated') resolve();
        });
      });
    }
    return reg;
  }

  // A assinatura deste navegador, em JSON, ou null sem permissão. Assina na
  // primeira vez e reaproveita depois; se a chave do servidor mudou, troca.
  async function subscribe(publicKey) {
    if (!supported() || Notification.permission !== 'granted' || !publicKey) return null;
    try {
      const reg = await registration();
      const key = base64UrlToBytes(publicKey);
      let sub = await reg.pushManager.getSubscription();
      if (sub && !sameKey(sub.options && sub.options.applicationServerKey, key)) {
        await sub.unsubscribe();
        sub = null;
      }
      if (!sub) {
        sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: key });
      }
      return JSON.stringify(sub);
    } catch (error) {
      console.warn('Pauta: aviso no navegador indisponível', error);
      return null;
    }
  }

  // A assinatura que já existe, sem criar outra -- é o que a saída da conta
  // manda o servidor esquecer.
  async function currentSubscription() {
    if (!supported()) return null;
    try {
      const reg = await existingPushRegistration();
      const sub = reg ? await reg.pushManager.getSubscription() : null;
      return sub ? JSON.stringify(sub) : null;
    } catch (_) {
      return null;
    }
  }

  function deliver(json) {
    if (tapListener) tapListener(json);
    else pending.push(json);
  }

  function onTap(callback) {
    tapListener = callback;
    while (pending.length) callback(pending.shift());
  }

  // O toque que abriu o app (o service worker o põe na consulta). Lido uma
  // vez e tirado do endereço, para um F5 não repetir a navegação.
  function initialTap() {
    const params = new URLSearchParams(window.location.search);
    const value = params.get('pushTap');
    if (!value) return null;
    params.delete('pushTap');
    const query = params.toString();
    window.history.replaceState(
      window.history.state,
      '',
      window.location.pathname + (query ? `?${query}` : '') + window.location.hash,
    );
    return value;
  }

  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', (event) => {
      if (event.data && event.data.type === 'pauta-push-tap') {
        deliver(JSON.stringify(event.data.data || {}));
      }
    });
    navigator.serviceWorker.startMessages();
  }

  function download(name, mime, content) {
    const blob = new Blob([content], { type: mime });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = name;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  window.pautaWeb = {
    pushSupported: supported,
    // iPhone e iPad só recebem aviso com o Pauta adicionado à tela de início.
    pushNeedsInstall: () => isIos() && !standalone() && !supported(),
    pushPermission: permission,
    pushRequestPermission: requestPermission,
    pushSubscribe: subscribe,
    pushCurrentSubscription: currentSubscription,
    pushOnTap: onTap,
    pushInitialTap: initialTap,
    download,
  };
})();

// O click do metrônomo no navegador e no iPhone
// (lib/core/metronome/metronome_engine_web.dart). O mesmo som do motor do
// Android (Sequencer.kt), agendado no relógio do áudio 120 ms à frente: o
// timer só acorda o agendador, e uma tela pesada não faz o click tremer.
(function () {
  const AC = window.AudioContext || window.webkitAudioContext;
  const LOOKAHEAD = 0.12;
  const WAKE_MS = 25;

  let ctx = null;
  let voices = null; // acento, tempo, subdivisão
  let cfg = { bpm: 120, beats: 4, subdivision: 1 };
  let timer = null;
  let next = 0;
  let tick = 0;
  let onBeat = null;
  let onInterrupted = null;
  // Cada play/stop vira uma geração: o play que ainda esperava o som ligar e
  // as batidas atrasadas de antes desistem quando a geração mudou.
  let generation = 0;
  const scheduled = new Set();

  // Bloco de madeira, como o `woodblock` do Sequencer.kt: fundamental +
  // parcial inarmônico, 60 ms, ataque e fim suaves para não estalar.
  function woodblock(freq) {
    const sr = ctx.sampleRate;
    const n = Math.floor(sr * 0.06);
    const buffer = ctx.createBuffer(1, n, sr);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < n; i++) {
      const t = i / sr;
      const attack = Math.min(1, i / (sr * 0.0005));
      const release = Math.min(1, (n - i) / (sr * 0.002));
      const wave = (Math.sin(2 * Math.PI * freq * t) + 0.45 * Math.sin(2 * Math.PI * freq * 2.72 * t)) / 1.45;
      data[i] = wave * Math.exp(-t / 0.011) * attack * release;
    }
    return buffer;
  }

  function context() {
    // O iPhone fecha o áudio de uma página parada há muito tempo.
    if (!ctx || ctx.state === 'closed') {
      ctx = new AC();
      voices = [woodblock(1700), woodblock(1250), woodblock(900)];
      // Ligação no iPhone, outra aba tomando o som: para e avisa a tela.
      ctx.onstatechange = () => {
        if (timer && ctx.state !== 'running') interrupt();
      };
    }
    return ctx;
  }

  function audioSession(type) {
    // Safari 17+: 'playback' toca mesmo com a chave de silencioso ligada.
    try {
      if (navigator.audioSession) navigator.audioSession.type = type;
    } catch (_) {}
  }

  // Precisa vir do toque: o Safari só libera o som dentro do gesto.
  function prime() {
    if (!AC) return;
    try {
      const c = context();
      audioSession('playback');
      const silence = c.createBufferSource();
      silence.buffer = c.createBuffer(1, 1, c.sampleRate);
      silence.connect(c.destination);
      silence.start();
      if (c.state !== 'running') c.resume().catch(() => {});
    } catch (_) {}
  }

  function configure(bpm, beats, subdivision) {
    cfg = { bpm, beats, subdivision };
  }

  function sound(time, voice, gain) {
    const source = ctx.createBufferSource();
    source.buffer = voices[voice];
    const volume = ctx.createGain();
    volume.gain.value = gain;
    source.connect(volume).connect(ctx.destination);
    source.onended = () => scheduled.delete(source);
    scheduled.add(source);
    source.start(time);
  }

  function schedule() {
    const subs = Math.max(1, cfg.subdivision);
    // Voltou de um engasgo grande: recomeça logo em vez de despejar atrasados.
    if (next < ctx.currentTime - 0.05) next = ctx.currentTime + 0.05;
    while (next < ctx.currentTime + LOOKAHEAD) {
      if (tick >= cfg.beats * subs) tick = 0;
      const beat = Math.floor(tick / subs);
      const onBeatStart = tick % subs === 0;
      if (onBeatStart) {
        sound(next, beat === 0 ? 0 : 1, beat === 0 ? 1 : 0.8);
        const current = generation;
        // A tela acende quando o som sai, não quando foi agendado.
        const latency = ctx.outputLatency || ctx.baseLatency || 0;
        const delay = (next - ctx.currentTime + latency) * 1000;
        setTimeout(() => {
          if (current === generation && onBeat) onBeat(beat);
        }, Math.max(0, delay));
      } else {
        sound(next, 2, 0.4);
      }
      tick++;
      next += 60 / (Math.min(Math.max(cfg.bpm, 20), 400) * subs);
    }
  }

  async function play(beatCallback, interruptedCallback) {
    if (!AC) return false;
    const current = ++generation;
    let c;
    try {
      c = context();
      prime();
      // Fora de um toque o Safari deixa o `resume` pendente para sempre.
      await Promise.race([c.resume(), new Promise((r) => setTimeout(r, 1000))]);
    } catch (_) {}
    // Pediram para parar (ou outro play começou) enquanto o som ligava.
    if (current !== generation) return false;
    if (!c || c.state !== 'running' || document.hidden) {
      stop();
      return false;
    }
    halt();
    audioSession('playback');
    onBeat = beatCallback;
    onInterrupted = interruptedCallback;
    tick = 0;
    next = c.currentTime + 0.05;
    schedule();
    timer = setInterval(schedule, WAKE_MS);
    document.addEventListener('visibilitychange', onHidden);
    return true;
  }

  // Cala o que estava agendado, sem suspender o áudio: o `play` usa isto, e
  // suspender ali faria o `onstatechange` parar o click que está começando.
  function halt() {
    if (timer) clearInterval(timer);
    timer = null;
    onBeat = null;
    onInterrupted = null;
    document.removeEventListener('visibilitychange', onHidden);
    scheduled.forEach((source) => {
      try {
        source.stop();
      } catch (_) {}
    });
    scheduled.clear();
  }

  // Suspenso, o áudio não segura a sessão de som do aparelho.
  function stop() {
    generation++;
    halt();
    audioSession('auto');
    if (ctx && ctx.state === 'running') ctx.suspend().catch(() => {});
  }

  function interrupt() {
    const callback = onInterrupted;
    stop();
    if (callback) callback();
  }

  // Aba escondida, tela bloqueada: o navegador atrasa os timers e o click
  // sairia torto. Para, como no Android, e não volta sozinho.
  function onHidden() {
    if (document.hidden) interrupt();
  }

  window.pautaMetronome = {
    supported: () => !!AC,
    prime,
    configure,
    play,
    stop,
  };
})();
