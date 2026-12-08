// Player embutido — um único <video> (a TV só tem um decodificador bom) usado de dois jeitos:
//  - 'preview': no quadro da TV ao vivo, dentro do menu IPTV;
//  - 'full': tela cheia com controles que somem sozinhos.
// Filmes/séries (HLS e mp4) tocam direto no pipeline do webOS. O ao vivo em .m3u8 vai pelo hls.js:
// o painel entrega a playlist por um /auth/ de uso único e o pipeline nativo recarrega por ele
// (404, o canal trava a cada ~40 s). Se o ao vivo em .m3u8 falhar, tenta o .ts.
(function () {
  'use strict';

  var K = { LEFT: 37, UP: 38, RIGHT: 39, DOWN: 40, OK: 13, BACK: 461, ESC: 27, RED: 403, GREEN: 404, YELLOW: 405, BLUE: 406,
    PLAY: 415, PAUSE: 19, STOP: 413, FF: 417, REW: 412 };
  var $ = function (id) { return document.getElementById(id); };
  var box = $('player'), vid = $('vid');
  var cur = null, mode = '', triedAlt = false, retries = 0, retryTimer = null;
  var hideTimer = null, saveAt = 0, nextTimer = null, nextLeft = 0, nextOpts = null;
  var seekTarget = null, seekTimer = null, seekSteps = 0;
  var seekAsked = null;       // último ponto pedido ao vídeo (o HLS pode parar no quadro-chave: não pede de novo o mesmo ponto)
  var scrubPlay = false;      // navegando na barra: o vídeo pausa e mostra o quadro de cada ponto; tocava antes?
  var declined = false;       // Voltar no aviso de próximo episódio: não oferece de novo neste vídeo
  var started = false;        // 'playing' do vídeo atual já avisado (os seguintes são só retomadas depois de engasgo)
  var hls = null;             // hls.js do canal ao vivo tocando agora

  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function clock(s) {
    s = Math.max(0, Math.floor(s || 0));
    var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
    return (h ? h + ':' + pad2(m) : m) + ':' + pad2(s % 60);
  }

  function setMode(m) {
    mode = m;
    if (!m) box.className = '';
    else { box.classList.remove('preview', 'full'); box.classList.add('on', m); }
    if (m === 'full') { paintClock(); showOverlay(); }
  }

  function paintClock() {
    var d = new Date();
    $('plClock').textContent = pad2(d.getHours()) + ':' + pad2(d.getMinutes());
    $('plSleep').innerHTML = window.Sleep ? Sleep.badge(22) : '';
  }
  document.addEventListener('sleepchange', function () { if (mode === 'full') paintClock(); });

  function showOverlay(ms) {
    box.classList.add('ov');
    paintBuf();      // a faixa de buffer pode ter crescido com o overlay escondido; ao reaparecer já mostra o valor novo
    clearTimeout(hideTimer);
    if (!vid.paused || (cur && cur.kind === 'live')) hideTimer = setTimeout(function () { box.classList.remove('ov'); }, ms || 4000);
  }

  function message(text) {
    $('plMsg').textContent = text || '';
    box.classList.toggle('err', !!text);
  }

  function paintInfo() {
    $('plKick').textContent = cur.kicker || '';
    $('plTitle').textContent = cur.title || '';
    box.classList.toggle('live', cur.kind === 'live');
    $('plHint').textContent = cur.kind === 'live'
      ? '↑ ↓ trocar de canal · 0–9 número do canal · azul: favoritar · vermelho: dormir · Voltar sair'
      : '← → 10 s (segure para pular mais) · OK pausar · verde: áudio · amarelo: legenda · vermelho: dormir';
    paintTime();
  }

  function paintTime() {
    if (!cur || cur.kind === 'live') return;
    var d = vid.duration, t = seekTarget != null ? seekTarget : vid.currentTime;
    var f = d && isFinite(d) ? Math.min(1, t / d) : 0;
    $('plFill').style.transform = 'scaleX(' + f + ')';
    $('plKnob').style.transform = 'translate3d(' + Math.round(f * 1760) + 'px,0,0)';
    $('plCur').textContent = clock(t);
    if (seekTarget != null) {     // o balão encosta na ponta da barra em vez de passar dela
      $('plBub').textContent = clock(t);
      $('plBub').style.transform = 'translateX(' + Math.round(-f * 100) + '%)';
    }
    $('plDur').textContent = d && isFinite(d) ? '−' + clock(d - t) : '';
    box.classList.toggle('paused', vid.paused);
    paintBuf();
  }

  // resolução que o stream entrega de verdade (o nome do canal nem sempre bate: "FHD" às vezes é 720p)
  function paintRes() {
    var h = vid.videoHeight;
    $('plRes').textContent = !h ? '' : h >= 2000 ? '4K' : h >= 1000 ? '1080p' : h >= 700 ? '720p' : 'SD ' + h + 'p';
  }

  // faixa azul atrás da barra: o trecho já baixado, a partir do ponto atual. Atualiza pelo evento 'progress'
  // (dispara enquanto a rede traz dados). Nesta TV o pipeline nativo trava o buffer em ~35 s e não cresce pausado.
  function paintBuf() {
    if (!cur || cur.kind === 'live') { $('plBufT').textContent = ''; return; }
    var d = vid.duration, t = seekTarget != null ? seekTarget : vid.currentTime, end = 0;
    if (d && isFinite(d)) {
      try {
        var b = vid.buffered, i;
        for (i = 0; i < b.length; i++) if (b.start(i) <= t + 0.5 && b.end(i) >= t && b.end(i) > end) end = b.end(i);
      } catch (e) {}
    }
    $('plBuf').style.transform = 'scaleX(' + (d && isFinite(d) ? Math.min(1, end / d) : 0) + ')';
    $('plBufT').textContent = vid.paused && end - t > 1 ? 'buffer +' + clock(end - t) : '';
  }

  // MARK: - Fonte do vídeo

  // recarrega a playlist sempre pelo endereço do canal, nunca pelo /auth/ para onde ele redireciona
  function pinnedLoader(url) {
    var Base = Hls.DefaultConfig.loader;
    return function (cfg) {
      var l = new Base(cfg), go = l.load.bind(l);
      l.load = function (ctx, conf, cbs) { ctx.url = url; go(ctx, conf, cbs); };
      return l;
    };
  }

  function dropHls() {
    if (hls) { hls.destroy(); hls = null; }
  }

  function setSrc(url) {
    dropHls();
    if (cur.kind === 'live' && /\.m3u8(\?|$)/.test(url) && window.Hls && Hls.isSupported()) {
      hls = new Hls({ maxBufferLength: 30, pLoader: pinnedLoader(url) });
      var healed = false;
      hls.on(Hls.Events.ERROR, function (e, d) {
        if (!d.fatal) return;
        if (d.type === Hls.ErrorTypes.MEDIA_ERROR && !healed) { healed = true; hls.recoverMediaError(); return; }
        dropHls();
        fail();
      });
      hls.loadSource(url);
      hls.attachMedia(vid);
    } else {
      vid.src = url;
      vid.load();
    }
    var p = vid.play();
    if (p && p.catch) p.catch(function () {});
  }

  function load(opts) {
    if (window.Sleep && opts.kind === 'live') Sleep.playerStopped();     // "fim do vídeo" não vale para ao vivo
    save(true);       // o que estava tocando (ex.: OK no aviso do próximo episódio antes do fim)
    cancelNext();
    message('');
    cur = opts;
    if (opts.onPlay) opts.onPlay();
    triedAlt = false;
    retries = 0;
    clearTimeout(retryTimer);
    declined = false;
    started = false;
    saveAt = 0;
    clearTimeout(seekTimer);
    seekTarget = seekAsked = null;
    box.classList.remove('scrub');
    box.classList.add('wait');
    $('plBuf').style.transform = 'scaleX(0)';
    $('plBufT').textContent = '';
    setSrc(opts.url);
    paintRes();
    paintInfo();
  }

  function save(force) {
    if (!cur || cur.kind === 'live' || !cur.key) return;
    var now = Date.now();
    if (!force && (seekTarget != null || now - saveAt < 10000)) return;     // navegando na barra: o ponto é só prévia
    saveAt = now;
    IPTV.saveProgress(cur.key, vid.currentTime, vid.duration, cur.entry);
  }

  function stop() {
    if (window.Sleep) Sleep.playerStopped();
    save(true);
    cancelNext();
    clearTimeout(hideTimer);
    clearTimeout(seekTimer);
    clearTimeout(retryTimer);
    dropHls();
    vid.pause();
    vid.removeAttribute('src');
    try { vid.load(); } catch (e) {}
    var done = cur && cur.onClose;
    cur = null;
    setMode('');
    if (done) done();
  }

  // MARK: - Eventos do vídeo

  vid.addEventListener('loadedmetadata', function () {
    paintRes();
    if (cur && cur.start && cur.start < vid.duration - 30) vid.currentTime = cur.start;
  });
  vid.addEventListener('playing', function () { box.classList.remove('wait'); message(''); retries = 0; if (mode === 'full') showOverlay(); if (cur && cur.onStart && !started) { started = true; cur.onStart(); } });
  vid.addEventListener('resize', paintRes);
  // 'progress' dispara enquanto a rede traz dados (inclusive pausado): é o que faria a faixa de buffer crescer
  vid.addEventListener('progress', function () { if (box.classList.contains('ov')) paintBuf(); });
  vid.addEventListener('seeked', function () {
    if (vid.paused) box.classList.remove('wait');     // prévia parada: o 'playing' que tiraria o giro não vem
    if (seekTarget != null && seekTarget !== seekAsked) vid.currentTime = seekAsked = seekTarget;
  });
  vid.addEventListener('waiting', function () { box.classList.add('wait'); });
  vid.addEventListener('pause', function () { paintTime(); if (mode === 'full') showOverlay(); });
  vid.addEventListener('timeupdate', function () {
    if (!cur) return;
    if (box.classList.contains('ov')) paintTime();
    save(false);
    // perto do fim de um episódio: oferece o próximo
    if (cur.next && !nextOpts && !declined && seekTarget == null && !(window.Sleep && Sleep.atEnd()) && vid.duration - vid.currentTime < 25 && vid.duration > 120) offerNext();
  });
  vid.addEventListener('ended', function () {
    if (!cur) return;
    save(true);
    // timer "fim do vídeo": aviso de desligar no lugar do próximo episódio
    if (window.Sleep && Sleep.atEnd()) { cancelNext(); return Sleep.videoEnded(); }
    if (cur.kind === 'live') return reconnect();        // ao vivo não acaba: a playlist engasgou, reconecta sem sair da tela
    if (cur.next && !declined) { if (!nextOpts) offerNext(); if (nextOpts) return playNext(); }
    if (mode === 'full') stop();
  });
  vid.addEventListener('error', function () { if (!hls) fail(); });     // com hls.js, o erro chega pelo próprio hls

  function fail() {
    if (!cur) return;
    // o .ts o painel corta a cada ~40 s: só serve para canal que nem abriu; se já tocava, reconecta no .m3u8
    if (cur.alt && !triedAlt && !(started && cur.kind === 'live')) {
      triedAlt = true;
      setSrc(cur.alt);
      return;
    }
    if (reconnect()) return;
    box.classList.remove('wait');
    message(cur.kind === 'live' ? 'Este canal não abriu agora. Tente outro.' : 'Não foi possível abrir este vídeo.');
  }

  // o painel cai e volta sozinho: tenta de novo, esperando cada vez mais, antes de desistir
  // (o 'playing' zera a conta, então cada queda isolada ganha suas 3 tentativas)
  function reconnect() {
    if (retries >= 3) return false;
    retries++;
    var volta = cur.kind === 'live' ? cur.url : (cur.alt || cur.url);      // canal: recomeça no formato bom
    var at = cur.kind === 'live' ? 0 : vid.currentTime;
    message('Canal instável — tentando de novo (' + retries + '/3)…');
    box.classList.remove('err');
    box.classList.add('wait');
    clearTimeout(retryTimer);
    retryTimer = setTimeout(function () {
      if (!cur) return;
      triedAlt = false;
      if (at) cur.start = at;                            // vídeo: o 'loadedmetadata' volta ao ponto
      setSrc(volta + (volta.indexOf('?') < 0 ? '?' : '&') + 'r=' + Date.now());
    }, 1200 * retries);
    return true;
  }

  // MARK: - Próximo episódio

  function offerNext() {
    nextOpts = cur.next();
    if (!nextOpts) return;
    if (!nextOpts.onClose) nextOpts.onClose = cur.onClose;
    $('plNextT').textContent = nextOpts.title;
    nextLeft = 0;
    box.classList.add('next');
  }

  // acabou: contagem de 10 s (OK pula, Voltar cancela)
  function playNext() {
    if (!nextOpts) return;
    nextLeft = 10;
    tickNext();
  }

  function tickNext() {
    clearTimeout(nextTimer);
    $('plNextK').textContent = nextLeft > 0 ? 'PRÓXIMO EM ' + nextLeft + ' s · OK AGORA' : 'PRÓXIMO · OK PARA ASSISTIR';
    if (nextLeft <= 0) return;
    nextTimer = setTimeout(function () { nextLeft--; if (nextLeft <= 0) load(nextOpts); else tickNext(); }, 1000);
  }

  function cancelNext() {
    clearTimeout(nextTimer);
    nextOpts = null;
    box.classList.remove('next');
  }

  // MARK: - Teclas (só em tela cheia)

  // a TV só decodifica um vídeo e não copia o quadro para canvas: a prévia é o próprio vídeo, pausado no ponto escolhido
  function seek(dir, repeat) {
    if (!isFinite(vid.duration)) return;
    seekSteps = repeat ? seekSteps + 1 : 0;
    var step = seekSteps > 20 ? 120 : seekSteps > 8 ? 60 : seekSteps > 3 ? 30 : 10;
    if (seekTarget == null) {
      scrubPlay = !vid.paused;
      vid.pause();
      box.classList.add('scrub');
    }
    var from = seekTarget != null ? seekTarget : vid.currentTime;
    seekTarget = Math.max(0, Math.min(vid.duration - 2, from + dir * step));
    if (!vid.seeking) vid.currentTime = seekAsked = seekTarget;     // senão o 'seeked' leva ao ponto mais novo
    if (nextOpts && !vid.ended) cancelNext();           // o aviso do próximo volta, se for o caso, quando tocar de novo perto do fim
    showOverlay();
    paintTime();
    clearTimeout(seekTimer);
    seekTimer = setTimeout(endScrub, 700);
  }

  function endScrub() {
    clearTimeout(seekTimer);
    if (seekTarget == null) return;
    if (seekTarget !== seekAsked) vid.currentTime = seekTarget;
    seekTarget = seekAsked = null;
    box.classList.remove('scrub');
    if (scrubPlay) { var p = vid.play(); if (p && p.catch) p.catch(function () {}); }
    showOverlay();
    paintTime();
  }

  function togglePause() {
    if (vid.paused) { var p = vid.play(); if (p && p.catch) p.catch(function () {}); }
    else vid.pause();
    showOverlay();
  }

  function cycleTrack(list, label) {
    if (!list || !list.length) return flash(label + ': só uma opção');
    var on = -1, i;
    for (i = 0; i < list.length; i++) if (list[i].enabled || list[i].mode === 'showing') on = i;
    var nxt = label === 'Legenda' ? (on + 2) % (list.length + 1) - 1 : (on + 1) % list.length;   // legenda tem "desligada"
    for (i = 0; i < list.length; i++) {
      if ('enabled' in list[i]) list[i].enabled = i === nxt;
      else list[i].mode = i === nxt ? 'showing' : 'disabled';
    }
    var t = nxt < 0 ? null : list[nxt];
    flash(label + ': ' + (t ? (t.label || t.language || 'faixa ' + (nxt + 1)) : 'desligada'));
  }

  var flashTimer = null;
  function flash(text) {
    var f = $('plFlash');
    f.textContent = text;
    f.className = 'pl-flash on';
    clearTimeout(flashTimer);
    flashTimer = setTimeout(function () { f.className = 'pl-flash'; }, 2000);
  }

  function zap(d) {
    var z = cur.zap;
    if (!z || !z.list.length) return;
    z.idx = (z.idx + d + z.list.length) % z.list.length;
    var o = z.make(z.list[z.idx]);
    o.zap = z;
    o.onClose = cur.onClose;
    o.onBack = cur.onBack;
    o.backTo = cur.backTo;
    load(o);
    if (o.verLabel) flash('Qualidade: ' + o.verLabel + ' (' + (z.idx + 1) + '/' + z.list.length + ')');     // filme: versão escolhida
    showOverlay(2500);
  }

  function key(code, repeat) {
    if (mode !== 'full') return false;
    var live = cur && cur.kind === 'live';
    if (box.classList.contains('err') && code !== K.UP && code !== K.DOWN) { if (code === K.BACK || code === K.ESC || code === K.OK) stop(); return true; }
    switch (code) {
    case K.BACK: case K.ESC: case K.STOP:
      if (nextOpts && !vid.ended) { cancelNext(); declined = true; return true; }
      // ao vivo aberto do quadro de pré-visualização: volta para o quadro, ainda tocando
      if (cur.backTo === 'preview') { setMode('preview'); if (cur.onBack) cur.onBack(cur); return true; }
      stop(); return true;
    case K.OK:
      if (repeat) return true;
      if (nextOpts) { load(nextOpts); return true; }
      if (live) showOverlay(); else if (seekTarget != null) { scrubPlay = true; endScrub(); } else togglePause();
      return true;
    case K.PLAY: case K.PAUSE:
      if (seekTarget != null) { scrubPlay = code === K.PLAY; endScrub(); }     // navegando: decide se segue tocando ao soltar
      else if (vid.paused === (code === K.PLAY)) togglePause();
      return true;
    case K.LEFT: case K.REW: if (!live) seek(code === K.REW ? -3 : -1, repeat); else showOverlay(); return true;
    case K.RIGHT: case K.FF: if (!live) seek(code === K.FF ? 3 : 1, repeat); else showOverlay(); return true;
    case K.UP: if (live || (cur && cur.zap)) zap(-1); else showOverlay(); return true;    // filme com várias versões: ↑ ↓ trocam a qualidade
    case K.DOWN: if (live || (cur && cur.zap)) zap(1); else showOverlay(); return true;
    case K.GREEN: cycleTrack(vid.audioTracks, 'Áudio'); return true;
    case K.YELLOW: cycleTrack(vid.textTracks, 'Legenda'); return true;
    case K.BLUE: if (repeat) return true; if (cur.onFav) { flash(cur.onFav() ? '★ Nos favoritos' : 'Saiu dos favoritos'); showOverlay(); } return true;
    }
    showOverlay();
    return true;
  }

  // relógio do topo
  setInterval(function () { if (mode === 'full') paintClock(); }, 5000);

  window.Player = {
    // opts: { url, alt, title, kicker, kind:'live'|'movie'|'episode', key, entry, start, zap:{list, idx, make}, next(), onPlay(), onStart(), onFav(), onClose }
    play: function (opts) { load(opts); setMode('full'); },
    preview: function (opts) { load(opts); setMode('preview'); },
    full: function () { if (cur) setMode('full'); },
    current: function () { return cur; },
    // filme: liga a troca de versões por ↑ ↓ depois que a lista de cópias chega (só se ainda for o mesmo filme)
    setZap: function (key, z, hint) { if (cur && cur.key === key && !cur.zap) { cur.zap = z; if (hint) flash(hint); } },
    stop: stop,
    mode: function () { return mode; },
    playing: function () { return !!cur && !vid.paused; },
    time: function () { return vid.currentTime || 0; },
    key: key
  };
})();
