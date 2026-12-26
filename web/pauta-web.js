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

  async function registration(apiUrl) {
    const url = new URL(SW_URL, document.baseURI);
    if (apiUrl) url.searchParams.set('api', apiUrl);
    const reg = await navigator.serviceWorker.register(url.href, { scope: SW_SCOPE });
    // Numa atualização ainda pode haver um worker ativo com a URL antiga.
    // Só declarar suporte depois de ativar o worker configurado por este build.
    const worker = [reg.installing, reg.waiting, reg.active]
      .find((candidate) => candidate && candidate.scriptURL === url.href);
    if (!worker) throw new Error('Worker de notificações indisponível.');
    if (worker.state !== 'activated') {
      await new Promise((resolve, reject) => {
        const changed = () => {
          if (worker.state === 'activated') resolve();
          else if (worker.state === 'redundant') reject(new Error('Falha ao ativar os avisos.'));
          else return;
          worker.removeEventListener('statechange', changed);
        };
        worker.addEventListener('statechange', changed);
        changed();
      });
    }
    return reg;
  }

  // A assinatura deste navegador, em JSON, ou null sem permissão. Assina na
  // primeira vez e reaproveita depois; se a chave do servidor mudou, troca.
  async function subscribe(publicKey, apiUrl) {
    if (!supported() || Notification.permission !== 'granted' || !publicKey) return null;
    try {
      const reg = await registration(apiUrl);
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
      } else if (event.data && event.data.type === 'pauta-presence-confirmed') {
        deliver(JSON.stringify({ confirmedRoute: event.data.route }));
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
// (lib/core/metronome/metronome_engine_web.dart). A mesma conta do motor do
// Android (Sequencer.kt) — timbres, acento/mudo por tempo, contagem de entrada
// e volumes —, agendada no relógio do áudio 120 ms à frente: o timer só acorda
// o agendador, e uma tela pesada não faz o click tremer.
(function () {
  const AC = window.AudioContext || window.webkitAudioContext;
  const LOOKAHEAD = 0.12;
  const WAKE_MS = 25;

  let ctx = null;
  let voices = null; // por timbre: acento, tempo, subdivisão
  let cfg = {
    bpm: 120, beats: 4, subdivision: 1, accents: [], countIn: 0,
    sound: 0, mainVol: 0.8, accentVol: 1,
  };
  let timer = null;
  let next = 0;
  let tick = 0;
  let fresh = true;
  let countLeft = 0;
  let onBeat = null;
  let onInterrupted = null;
  // Cada play/stop vira uma geração: o play que ainda esperava o som ligar e
  // as batidas atrasadas de antes desistem quando a geração mudou.
  let generation = 0;
  const scheduled = new Set();
  // Cada tempo agendado e ainda não tocado, com o estado de antes dele: a
  // pausa volta ao primeiro que não soou, em vez de pular os já agendados.
  let queue = [];

  // Como o `tone` do Sequencer.kt: 0,5 ms de ataque e 2 ms de fim, sem estalo.
  function tone(ms, decay, wave) {
    const sr = ctx.sampleRate;
    const n = Math.floor((sr * ms) / 1000);
    const buffer = ctx.createBuffer(1, n, sr);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < n; i++) {
      const t = i / sr;
      const attack = Math.min(1, i / (sr * 0.0005));
      const release = Math.min(1, (n - i) / (sr * 0.002));
      data[i] = wave(t) * Math.exp(-t / decay) * attack * release;
    }
    return buffer;
  }

  const TAU = 2 * Math.PI;
  const woodblock = (f) =>
    tone(60, 0.011, (t) => (Math.sin(TAU * f * t) + 0.45 * Math.sin(TAU * f * 2.72 * t)) / 1.45);
  const sine = (f, decay) => tone(50, decay, (t) => Math.sin(TAU * f * t));
  const cowbell = (p) =>
    tone(180, 0.045, (t) => (Math.sign(Math.sin(TAU * 540 * p * t)) + Math.sign(Math.sin(TAU * 800 * p * t))) * 0.3);

  function context() {
    // O iPhone fecha o áudio de uma página parada há muito tempo.
    if (!ctx || ctx.state === 'closed') {
      ctx = new AC();
      // Madeira, Digital, Cowbell, Clave (Metronome.soundNames no Dart).
      voices = [
        [woodblock(1700), woodblock(1250), woodblock(900)],
        [sine(1760, 0.016), sine(1320, 0.016), sine(880, 0.016)],
        [cowbell(1), cowbell(0.8), cowbell(0.62)],
        [sine(2500, 0.007), sine(2000, 0.007), sine(1500, 0.007)],
      ];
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

  // Vale na hora, tocando ou não: o próximo click já sai com o ajuste novo.
  // Os padrões cobrem um `main.dart.js` antigo no cache, que manda só os três
  // primeiros.
  function configure(bpm, beats, subdivision, accents, countIn, sound, mainVol, accentVol) {
    const num = (v, fallback) => (typeof v === 'number' && !Number.isNaN(v) ? v : fallback);
    cfg = {
      bpm: num(bpm, 120),
      beats: Math.max(1, num(beats, 4)),
      subdivision: Math.max(1, num(subdivision, 1)),
      accents: Array.from(accents || []),
      countIn: Math.max(0, num(countIn, 0)),
      sound: num(sound, 0),
      mainVol: num(mainVol, 0.8),
      accentVol: num(accentVol, 1),
    };
  }

  function sound(time, buffer, gain) {
    if (gain <= 0) return;
    const source = ctx.createBufferSource();
    source.buffer = buffer;
    const volume = ctx.createGain();
    volume.gain.value = gain;
    source.connect(volume).connect(ctx.destination);
    source.onended = () => scheduled.delete(source);
    scheduled.add(source);
    source.start(time);
  }

  function schedule() {
    // Voltou de um engasgo grande: recomeça logo em vez de despejar atrasados.
    if (next < ctx.currentTime - 0.05) next = ctx.currentTime + 0.05;
    while (queue.length && queue[0].time < ctx.currentTime) queue.shift();
    while (next < ctx.currentTime + LOOKAHEAD) {
      queue.push({ time: next, tick, countLeft, fresh });
      const subs = Math.max(1, cfg.subdivision);
      if (fresh) {
        fresh = false;
        countLeft = Math.max(0, cfg.countIn) * cfg.beats;
      }
      if (tick >= cfg.beats * subs) tick = 0;
      const beat = Math.floor(tick / subs);
      const first = beat === 0 ? 1 : 0;
      // Na contagem todo tempo soa, mesmo os configurados como mudos.
      const state = countLeft > 0 ? first : (cfg.accents[beat] ?? first);
      const voice = voices[Math.min(Math.max(cfg.sound, 0), voices.length - 1)];
      if (tick % subs !== 0) {
        sound(next, voice[2], state === 2 ? 0 : cfg.mainVol * 0.5);
      } else {
        if (state === 1) sound(next, voice[0], cfg.accentVol);
        else if (state !== 2) sound(next, voice[1], cfg.mainVol);
        const current = generation;
        const count = countLeft;
        // A tela acende quando o som sai, não quando foi agendado.
        const latency = ctx.outputLatency || ctx.baseLatency || 0;
        const delay = (next - ctx.currentTime + latency) * 1000;
        setTimeout(() => {
          if (current === generation && onBeat) onBeat(beat, count);
        }, Math.max(0, delay));
        if (countLeft > 0) countLeft--;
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
      stop(false);
      return false;
    }
    halt();
    audioSession('playback');
    onBeat = beatCallback;
    onInterrupted = interruptedCallback;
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

  // `reset` volta ao primeiro tempo (e à contagem); sem ele é a pausa.
  // Suspenso, o áudio não segura a sessão de som do aparelho.
  function stop(reset) {
    generation++;
    if (reset === false && ctx) {
      const first = queue.find((e) => e.time >= ctx.currentTime);
      if (first) ({ tick, countLeft, fresh } = first);
    }
    queue = [];
    halt();
    if (reset !== false) {
      tick = 0;
      fresh = true;
    }
    audioSession('auto');
    if (ctx && ctx.state === 'running') ctx.suspend().catch(() => {});
  }

  function interrupt() {
    const callback = onInterrupted;
    stop(true);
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
