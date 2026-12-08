// Timer para dormir — botão vermelho em qualquer tela do Início (prateleira, menu IPTV, player).
//  - o 1º toque mostra quanto falta; os seguintes, em até 3 s, trocam: 15 → 30 → 45 → 60 → 90 → 120 min
//    → fim do vídeo (só com filme ou episódio tocando) → desligado;
//  - 60 s antes, um aviso com contagem: OK dá mais 15 min, Voltar cancela; no fim a TV desliga (SSAP local);
//  - a hora fica agendada na TV (activitymanager): o aviso aparece mesmo com outro app na frente, porque o Início é
//    aberto 60 s antes. Com o Início na frente, um setTimeout faz o mesmo (o que chegar primeiro vale).
(function () {
  'use strict';

  var K = { OK: 13, BACK: 461, ESC: 27, RED: 403 };
  var OPTS = [15, 30, 45, 60, 90, 120];
  var WARN_S = 60, EXTRA_MIN = 15;
  var $ = function (id) { return document.getElementById(id); };

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }
  function toast(t) { if (window.Inicio) Inicio.toast(t, 3000); }

  var at = 0;              // hora de desligar (ms); 0 = sem hora marcada
  var atEnd = false;       // desligar quando o vídeo acabar
  var act = null;          // id do agendamento na TV
  var sel = -1;            // opção escolhida por último (índice em options())
  var lastPress = 0, localTimer = null;
  var warnOn = false, warnTimer = null;
  var giveBack = false;    // o agendamento trouxe o Início por cima de outro app: OK/Voltar devolvem a tela
  var box = $('sleepWarn');

  function options() {
    var o = OPTS.slice(), c = window.Player && Player.mode() && Player.current();
    if (c && c.kind !== 'live') o.push('end');
    return o;
  }

  function minsLeft() { return Math.max(1, Math.ceil((at - Date.now()) / 60000)); }
  function label() {
    if (at) return 'A TV desliga em ' + minsLeft() + ' min';
    if (atEnd) return 'A TV desliga no fim do vídeo';
    return 'Timer para dormir desligado';
  }

  function changed() {
    store('sleep', at ? { at: at, act: act, sel: sel } : null);
    var ev = document.createEvent('Event');
    ev.initEvent('sleepchange', false, false);
    document.dispatchEvent(ev);
  }

  function clearSchedule() {
    TVCtl.cancel(act);
    act = null;
    clearTimeout(localTimer);
  }

  function arm() {
    clearTimeout(localTimer);
    if (at) localTimer = setTimeout(warn, Math.max(0, at - WARN_S * 1000 - Date.now()));
  }

  function setMinutes(min) {
    clearSchedule();
    atEnd = false;
    at = Date.now() + min * 60000;
    var mine = at;
    // a resposta pode chegar depois de o timer mudar ou desligar: aí o agendamento já é lixo
    TVCtl.scheduleLaunch('sono', at - WARN_S * 1000, { sono: at }, function (id) { if (at === mine) { act = id; changed(); } else TVCtl.cancel(id); });
    TVCtl.warmup();
    arm();
    changed();
  }

  function setEnd() {
    clearSchedule();
    at = 0;
    atEnd = true;
    TVCtl.warmup();
    changed();
  }

  function off() {
    clearSchedule();
    at = 0;
    atEnd = false;
    hideWarn();
    changed();
  }

  function press() {
    var now = Date.now(), fresh = now - lastPress > 3000;
    lastPress = now;
    if (fresh && (at || atEnd)) return toast(label() + ' · vermelho de novo para mudar');
    var o = options();
    sel = fresh ? 0 : sel + 1;
    if (sel >= o.length) { sel = -1; off(); return toast('Timer para dormir desligado'); }
    if (o[sel] === 'end') setEnd(); else setMinutes(o[sel]);
    toast(label());
  }

  // MARK: - Aviso e desligamento

  function secsLeft() { return Math.max(0, Math.ceil((at - Date.now()) / 1000)); }

  function warn() {
    if (warnOn || !at) return;
    if (at - Date.now() > (WARN_S + 5) * 1000) return arm();     // agendamento antigo ou adiado: ainda não é hora
    warnOn = true;
    box.classList.add('on');
    tickWarn();
  }

  function tickWarn() {
    clearTimeout(warnTimer);
    if (!warnOn) return;
    var s = secsLeft();
    $('sleepWarnT').textContent = 'A TV vai desligar em ' + s + ' s';
    $('sleepWarnBar').style.transform = 'scaleX(' + Math.min(1, s / WARN_S) + ')';
    if (s <= 0) return shutdown();
    warnTimer = setTimeout(tickWarn, 1000 - (Date.now() % 1000) + 20);
  }

  function hideWarn() {
    warnOn = false;
    clearTimeout(warnTimer);
    box.classList.remove('on');
  }

  function shutdown() {
    hideWarn();
    giveBack = false;
    at = 0;
    atEnd = false;
    sel = -1;
    clearSchedule();
    changed();
    if (window.Player && Player.mode()) Player.stop();      // grava onde parou
    TVCtl.turnOff(function (err) { if (err) toast('Não consegui desligar a TV (' + err.message + ')'); });
  }

  // MARK: - Estado salvo (o app pode ter sido fechado e aberto de novo pelo agendamento)

  var saved = store('sleep');
  if (saved && saved.at > Date.now()) { at = saved.at; act = saved.act; sel = saved.sel; arm(); }
  else if (saved) store('sleep', null);

  window.Sleep = {
    // tecla em qualquer tela; true = era com o timer
    key: function (code, repeat) {
      if (warnOn) {
        if (repeat) return true;
        var msg = null;
        if (code === K.OK) { setMinutes(EXTRA_MIN); hideWarn(); msg = 'Mais ' + EXTRA_MIN + ' minutos até desligar'; }
        else if (code === K.BACK || code === K.ESC) { off(); msg = 'Timer para dormir cancelado'; }
        if (msg && giveBack) { giveBack = false; TVCtl.toast(msg); TVCtl.deactivate(); }
        else if (msg) toast(msg);
        return true;      // durante o aviso, nenhuma outra tecla passa
      }
      if (code !== K.RED) return false;
      if (!repeat) press();
      return true;
    },
    // o Início foi aberto pelo agendamento (params.sono = hora marcada); background = estava atrás de outro app.
    // false = agendamento velho (timer mudou ou desligou): quem chamou não traz o Início para a frente
    fromSchedule: function (t, background) {
      if (!at || Math.abs(at - t) >= 2000) return false;
      TVCtl.cancel(act);
      act = null;
      giveBack = background;
      warn();
      return true;
    },
    atEnd: function () { return atEnd; },
    // o vídeo acabou com "fim do vídeo" marcado: o mesmo aviso de 60 s, sem próximo episódio
    videoEnded: function () { atEnd = false; at = Date.now() + WARN_S * 1000; changed(); warn(); },
    // saiu do player: "fim do vídeo" não vale mais
    playerStopped: function () { if (atEnd) { atEnd = false; sel = -1; changed(); toast('Timer para dormir desligado'); } },
    // lua + tempo para o relógio do player e o topo do início ('' = desligado; a fonte não tem ☾)
    badge: function (size) {
      var t = at ? minsLeft() + ' min' : atEnd ? 'fim do vídeo' : '';
      return t && '<svg width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="currentColor" style="vertical-align:-' + Math.round(size / 6) +
        'px;margin-right:6px"><path d="M20.5 14.6A8.5 8.5 0 0 1 9.4 3.5a8.5 8.5 0 1 0 11.1 11.1z"/></svg>' + t;
    }
  };
})();
