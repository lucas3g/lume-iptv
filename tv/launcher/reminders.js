// Lembretes do guia — no quadro da TV ao vivo, → entra na lista "A SEGUIR" e OK marca o programa.
//  - cada lembrete agenda na TV dois toques no Início: 5 min antes e na hora. Em segundo plano ele só mostra o aviso
//    do sistema (por cima de qualquer app; o clique abre o Início direto no canal); na frente, mostra o aviso próprio
//    (OK assiste, Voltar fecha). Se a TV tinha fechado o Início para liberar memória, ele abre com o aviso próprio.
(function () {
  'use strict';

  var K = { OK: 13, BACK: 461, ESC: 27 };
  var BEFORE_MS = 5 * 60000, BANNER_MS = 20000;
  var $ = function (id) { return document.getElementById(id); };

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }
  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function hm(ts) { var d = new Date(ts * 1000); return pad2(d.getHours()) + ':' + pad2(d.getMinutes()); }

  // { k, ch, chn, title, start, stop (segundos, como no guia), acts: { antes, agora } (ids dos agendamentos) }
  var list = store('lembretes') || [];
  var onWatch = null;

  function key(ch, start) { return ch + '-' + start; }
  function save() { store('lembretes', list); }

  // programa que já acabou sai da lista
  function prune() {
    var now = Date.now() / 1000, n = list.length;
    list = list.filter(function (r) { return (r.stop || r.start + 3600) > now; });
    if (list.length !== n) save();
  }

  function has(ch, start) { var k = key(ch, start); return list.some(function (r) { return r.k === k; }); }

  function add(ch, chn, e) {
    var r = { k: key(ch, e.start), ch: String(ch), chn: chn, title: e.title, start: e.start, stop: e.stop, acts: {} };
    var startMs = e.start * 1000;
    list.push(r);
    save();
    // desmarcado antes de a TV responder: o id que chega depois é cancelado na hora
    var keep = function (phase) { return function (id) { if (!id) return; if (list.indexOf(r) < 0) return TVCtl.cancel(id); r.acts[phase] = id; save(); }; };
    if (startMs - BEFORE_MS > Date.now() + 10000) TVCtl.scheduleLaunch('lembrete.' + r.k + '.antes', startMs - BEFORE_MS, { aviso: r.k, fase: 'antes' }, keep('antes'));
    TVCtl.scheduleLaunch('lembrete.' + r.k, startMs, { aviso: r.k, fase: 'agora' }, keep('agora'));
  }

  // o agendamento tocou (params.aviso, params.fase); background = o Início não está à vista
  function fire(k, phase, background) {
    var r = null;
    for (var i = 0; i < list.length; i++) if (list[i].k === k) r = list[i];
    if (!r) return;
    var soon = Date.now() < r.start * 1000 - 30000;
    TVCtl.cancel(r.acts[phase || (soon ? 'antes' : 'agora')]);
    if (background) {
      TVCtl.toast(soon ? 'Em 5 min: ' + r.title + ' · ' + r.chn : 'Começou: ' + r.title + ' · ' + r.chn + ' — clique para assistir', { lembrete: r.ch });
    } else if (soon) {
      if (window.Inicio) Inicio.toast('Em 5 min: ' + r.title + ' · ' + r.chn, 5000);
    } else if (!shown[k]) { shown[k] = 1; banner(r); }
  }

  function remove(ch, start) {
    var k = key(ch, start);
    list = list.filter(function (r) {
      if (r.k !== k) return true;
      for (var p in r.acts) TVCtl.cancel(r.acts[p]);
      return false;
    });
    save();
  }

  // MARK: - Aviso dentro do Início (o toast do sistema não recebe o OK do controle)

  var box = $('remBanner'), shown = {}, cur = null, hideTimer = null;

  function check() {
    if (document.hidden || cur) return;
    var now = Date.now() / 1000;
    for (var i = 0; i < list.length; i++) {
      var r = list[i];
      if (!shown[r.k] && now >= r.start && now < r.start + 120) { shown[r.k] = 1; banner(r); return; }
    }
  }

  function banner(r) {
    cur = r;
    $('remBannerK').textContent = 'COMEÇOU AGORA · ' + hm(r.start) + ' · ' + r.chn.toUpperCase();
    $('remBannerT').textContent = r.title;
    box.classList.add('on');
    clearTimeout(hideTimer);
    hideTimer = setTimeout(hide, BANNER_MS);
  }

  function hide() { cur = null; clearTimeout(hideTimer); box.classList.remove('on'); }

  prune();
  setInterval(function () { prune(); check(); }, 10000);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) setTimeout(check, 1500); });

  window.Reminders = {
    has: has,
    fire: fire,
    // liga/desliga o lembrete deste programa; true = ficou marcado
    toggle: function (ch, chn, e) {
      if (has(ch, e.start)) { remove(ch, e.start); return false; }
      add(ch, chn, e);
      return true;
    },
    // canais com lembrete pendente, o mais próximo primeiro
    channels: function () {
      var seen = {};
      return list.slice().sort(function (a, b) { return a.start - b.start; })
        .filter(function (r) { if (seen[r.ch]) return false; seen[r.ch] = 1; return true; })
        .map(function (r) { return r.ch; });
    },
    key: function (code, repeat) {
      if (!cur) return false;
      if (repeat) return true;
      if (code === K.OK) { var ch = cur.ch; hide(); if (onWatch) onWatch(ch); return true; }
      if (code === K.BACK || code === K.ESC) { hide(); return true; }
      return false;     // as outras teclas seguem normais; o aviso some sozinho
    },
    onWatch: function (fn) { onWatch = fn; },
    // foi assistir o canal (clique no aviso do sistema): os lembretes dele que já começaram não avisam de novo
    seen: function (ch) {
      var now = Date.now() / 1000;
      list.forEach(function (r) { if (r.ch === String(ch) && r.start <= now + 60) shown[r.k] = 1; });
      if (cur && cur.ch === String(ch)) hide();
    }
  };
})();
