// Menu IPTV — TV ao vivo, Filmes e Séries da playlist, por cima do launcher.
//  - TV ao vivo: categorias | canais | quadro de pré-visualização com o guia (OK mostra no quadro, OK de novo: tela cheia);
//  - Filmes e Séries: categorias | grade de pôsteres; OK abre o detalhe (temporadas e episódios nas séries);
//  - fundo: a arte do item em foco, borrada UMA vez num canvas minúsculo e ampliada pela GPU (cross-fade entre duas camadas).
// Fluidez na TV (webOS 5 = Chromium 68, sem flex gap):
//  - só as linhas visíveis existem no DOM, e os nós são reaproveitados: andar não recria imagem nem refaz layout;
//  - rolagem, destaque de foco, sombras e anéis animam só transform/opacity (camadas da GPU, nada de repintar);
//  - setas: um passo por quadro; segurar não enfileira passos que a tela ainda não desenhou.
(function () {
  'use strict';

  var K = { LEFT: 37, UP: 38, RIGHT: 39, DOWN: 40, OK: 13, BACK: 461, ESC: 27, BLUE: 406, YELLOW: 405 };
  var $ = function (id) { return document.getElementById(id); };
  var root = $('iptv');
  var VIEWS = ['live', 'movie', 'series'];
  var NAMES = { live: 'canais', movie: 'filmes', series: 'séries' };

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function hm(ts) { var d = new Date(ts * 1000); return pad2(d.getHours()) + ':' + pad2(d.getMinutes()); }
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function clock(s) {
    s = Math.floor(s || 0);
    var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
    return (h ? h + ':' + pad2(m) : m) + ':' + pad2(s % 60);
  }
  function el(tag, cls, html) { var e = document.createElement(tag); if (cls) e.className = cls; if (html) e.innerHTML = html; return e; }
  function tx(e, x, y) { e.style.transform = 'translate3d(' + x + 'px,' + y + 'px,0)'; }
  // item parado dentro de uma trilha: translate 2D, desenhado na camada da trilha. Com translate3d cada categoria,
  // canal e pôster virava uma camada própria da GPU (60–100 camadas com o menu aberto).
  function at(e, x, y) { e.style.transform = 'translate(' + x + 'px,' + y + 'px)'; }

  // muda a posição sem animar (lista nova), e volta a animar no quadro seguinte
  function jump(e, x, y) {
    e.classList.add('nt');
    tx(e, x, y);
    void e.offsetWidth;
    e.classList.remove('nt');
  }

  // replays a CSS entrance animation (classe 'enter')
  function enter(e) { e.classList.remove('enter'); void e.offsetWidth; e.classList.add('enter'); }

  // imagem que só aparece depois de carregada (sem fade: ver o CSS de .iv-po img)
  // As imagens entram numa fila, 3 por quadro: trocar de categoria pedia 30 pôsteres de uma vez, e a TV
  // congelava 300–450 ms decodificando e subindo tudo para a GPU (medido no aparelho, inspetor remoto).
  var imgQ = [], imgFrame = 0, IMG_PER_FRAME = 3;
  function setImg(img, src) {
    if (img._src === src) return;
    img._src = src;
    img._alt = 0;
    img.classList.remove('ld');
    img.removeAttribute('src');        // a foto anterior não aparece no nó reaproveitado
    if (!src) { img.style.display = 'none'; return; }
    img.style.display = '';
    imgQ.push(img);
    if (!imgFrame) imgFrame = requestAnimationFrame(pumpImgs);
  }
  function pumpImgs() {
    imgFrame = 0;
    for (var n = 0; n < IMG_PER_FRAME && imgQ.length;) {
      var img = imgQ.shift();
      if (img._src && img.getAttribute('src') !== img._src) { img.src = img._src; n++; }
    }
    if (imgQ.length) imgFrame = requestAnimationFrame(pumpImgs);
  }
  function imgEl(cls) {
    var i = el('img', cls);
    i.decoding = 'async';
    i.alt = '';
    i.onload = function () { i.classList.add('ld'); };
    // canal ao vivo (_nome): logo do servidor quebrada → tenta a do pacote, uma vez
    i.onerror = function () {
      var a = !i._alt && i._nome && IPTV.logo(i._nome);
      i._alt = 1;
      if (a && a !== i.getAttribute('src')) { i.src = a; return; }
      i.style.display = 'none';
    };
    return i;
  }

  // pré-carrega as próximas imagens (a rolagem já encontra tudo pronto)
  var warm = {}, warmN = 0;
  function prefetch(src) {
    if (!src || warm[src]) return;
    if (++warmN > 400) { warm = {}; warmN = 0; }
    warm[src] = 1;
    var i = new Image();
    i.decoding = 'async';
    i.src = src;
  }

  var open = false, onClose = null;
  var view = 'live', focus = 'cats';
  var data = {};            // kind → { items, cats, byId, groups, catName }
  var recPicks = [];        // destaques do TMDB (os que estão na playlist têm p.iptv)
  var state = {};           // kind → { catIdx, idx, cats, items }
  var tabIdx = 0, searchText = {}, searchRes = {};
  VIEWS.forEach(function (v) { state[v] = { catIdx: 0, idx: 0, cats: [], items: [] }; searchRes[v] = []; });

  // MARK: - Fundo ambiente (blur pré-calculado)

  var AMB_W = 96, AMB_H = 54;     // ampliado 20x pela GPU = 1920x1080
  var ambA = $('ivAmbA'), ambB = $('ivAmbB'), ambFront = ambA, ambSrc = null, ambTimer = null;
  [ambA, ambB].forEach(function (c) { c.width = AMB_W; c.height = AMB_H; });

  function ambient(src, now) {
    clearTimeout(ambTimer);
    // espera o foco parar: segurar a seta não decodifica uma foto por passo
    ambTimer = setTimeout(function () { paintAmbient(src); }, now ? 0 : 260);
  }
  function paintAmbient(src) {
    if (src === ambSrc) return;
    ambSrc = src;
    if (!src) { ambA.classList.remove('on'); ambB.classList.remove('on'); return; }
    var im = new Image();
    im.crossOrigin = null;
    im.onload = function () {
      if (ambSrc !== src) return;
      var back = ambFront === ambA ? ambB : ambA, g = back.getContext('2d');
      var k = Math.max(AMB_W / im.naturalWidth, AMB_H / im.naturalHeight);
      var w = im.naturalWidth * k, h = im.naturalHeight * k;
      g.clearRect(0, 0, AMB_W, AMB_H);
      if ('filter' in g) { g.filter = 'blur(3px) saturate(1.4)'; g.drawImage(im, (AMB_W - w) / 2 - 8, (AMB_H - h) / 2 - 8, w + 16, h + 16); g.filter = 'none'; }
      else g.drawImage(im, (AMB_W - w) / 2, (AMB_H - h) / 2, w, h);
      back.classList.add('on');
      ambFront.classList.remove('on');
      ambFront = back;
    };
    im.src = src;
  }

  // MARK: - Dados

  // "Canais | Esportes" → "Esportes": o prefixo se repete em todo grupo e a aba já diz o tipo
  function catLabel(n) {
    var s = String(n || '').trim();
    return s.replace(/^(canais|filmes|s[ée]ries|vod)\s*[|:\/\-]\s*/i, '').replace(/\s*[|\/\-]+$/, '') || s;
  }

  function prepare(kind, v) {
    var catName = {};
    v.cats.forEach(function (c) { catName[c.id] = catLabel(c.name); });
    data[kind] = { items: v.items, cats: v.cats, byId: v.byId, groups: v.groups, catName: catName };
    if (kind === 'live') numberChannels(data.live);
  }

  // número do canal: o "num" do Xtream; lista guardada antes dele (ou painel sem número) usa a posição em "Todos"
  function numberChannels(d) {
    var byNum = {}, max = 0;
    d.items.forEach(function (o, k) {
      if (!o.u) o.u = k + 1;
      if (!byNum[o.u]) byNum[o.u] = o;
      if (o.u > max) max = o.u;
    });
    d.byNum = byNum;
    d.numLen = Math.min(5, String(max).length);
  }

  function load(kind, cb) {
    if (data[kind]) return cb(true);
    IPTV.list(kind, function (err, v) {
      if (err || !v) return cb(false, err);
      prepare(kind, v);
      cb(true);
    });
  }

  function recItems(kind) {
    var d = data[kind], seen = {};
    return recPicks.filter(function (p) { return p.iptv && p.iptv.kind === kind; }).map(function (p) {
      var o = d.byId[p.iptv.id];
      if (!o || seen[o.i]) return null;
      seen[o.i] = 1;
      return o;
    }).filter(Boolean);
  }

  function contItems(kind) {
    var d = data[kind];
    return IPTV.history().filter(function (h) { return h.kind === kind; }).map(function (h) { return d.byId[h.id]; }).filter(Boolean);
  }

  // canais com lembrete marcado, o programa mais próximo primeiro
  function remItems() {
    var d = data.live;
    return Reminders.channels().map(function (id) { return d.byId[id]; }).filter(Boolean);
  }

  function favItems(kind) {
    var d = data[kind];
    return IPTV.favs(kind).map(function (id) { return d.byId[id]; }).filter(Boolean);
  }

  function buildCats(kind) {
    var d = data[kind], cats = [];
    cats.push({ id: '_search', name: searchText[kind] ? 'Busca: ' + searchText[kind] : 'Buscar…', n: searchRes[kind].length, get: function () { return searchRes[kind]; } });
    var f = favItems(kind);
    if (f.length) cats.push({ id: '_fav', name: 'Favoritos', n: f.length, get: function () { return favItems(kind); } });
    if (kind === 'live') {
      var rm = remItems();
      if (rm.length) cats.push({ id: '_rem', name: 'Lembretes', n: rm.length, get: remItems });
    }
    if (kind !== 'live') {
      var r = recItems(kind);
      if (r.length) cats.push({ id: '_rec', name: 'Recomendados hoje', n: r.length, get: function () { return recItems(kind); } });
    }
    var c = contItems(kind);
    if (c.length) cats.push({ id: '_cont', name: 'Continuar', n: c.length, get: function () { return contItems(kind); } });
    cats.push({ id: '_all', name: 'Todos', n: d.items.length, get: function () { return d.items; } });
    d.cats.forEach(function (c) {
      var g = d.groups[c.id];
      if (g && g.length) cats.push({ id: c.id, name: d.catName[c.id], n: g.length, get: function () { return g; } });
    });
    return cats;
  }

  // MARK: - Cabeçalho e categorias

  var tabEls = Array.prototype.slice.call(root.querySelectorAll('.iv-tab'));

  function paintTabs() {
    tabEls.forEach(function (t, i) {
      t.classList.toggle('on', VIEWS[i] === view);
      t.classList.toggle('focus', open && focus === 'tabs' && i === tabIdx);
    });
    var d = data[view];
    $('ivStat').textContent = d ? d.items.length.toLocaleString('pt-BR') + ' ' + NAMES[view] : '';
  }

  // As categorias são montadas uma vez por lista; andar só move o destaque e a trilha
  var CAT_H = 66, CAT_VISIBLE = 13;
  var catsEl = $('ivCats'), catHi = $('ivCatHi'), catNodes = [], catsFor = null;

  function buildCatNodes() {
    var st = state[view];
    catsFor = st.cats;
    catNodes = [];
    var frag = document.createDocumentFragment();
    st.cats.forEach(function (c, i) {
      var n = el('div', 'iv-cat', '<span><b></b></span>' + (c.n ? '<i>' + c.n.toLocaleString('pt-BR') + '</i>' : ''));
      n.firstChild.firstChild.textContent = c.name;
      at(n, 0, i * CAT_H);
      catNodes.push(n);
      frag.appendChild(n);
    });
    catsEl.innerHTML = '';
    catsEl.appendChild(catHi);
    catsEl.appendChild(frag);
  }

  // nome maior que a coluna: o da categoria selecionada rola devagar (só transform; mede uma vez ao selecionar)
  var mqTimer = null;
  function marqueeSoon(n) {
    clearTimeout(mqTimer);
    mqTimer = setTimeout(function () {
      if (!n.classList.contains('on')) return;
      var sp = n.firstChild, over = sp.firstChild.offsetWidth - sp.clientWidth;
      if (over > 0) { sp.firstChild.style.setProperty('--mq', -(over + 4) + 'px'); n.classList.add('mq'); }
    }, 500);
  }

  var paintedCat = -1;
  function paintCats() {
    var st = state[view];
    if (!data[view]) { catsEl.innerHTML = ''; catsFor = null; return; }
    if (catsFor !== st.cats) { buildCatNodes(); paintedCat = -1; jump(catHi, 0, st.catIdx * CAT_H); }
    if (paintedCat !== st.catIdx) {
      if (catNodes[paintedCat]) catNodes[paintedCat].classList.remove('on', 'mq');
      if (catNodes[st.catIdx]) { catNodes[st.catIdx].classList.add('on'); marqueeSoon(catNodes[st.catIdx]); }
      paintedCat = st.catIdx;
    }
    tx(catHi, 0, st.catIdx * CAT_H);
    catHi.classList.toggle('focus', focus === 'cats');
    root.classList.toggle('f-cats', focus === 'cats');
    var top = clamp(st.catIdx - 5, 0, Math.max(0, st.cats.length - CAT_VISIBLE));
    tx(catsEl, 0, -top * CAT_H);
  }

  function selectCat(i) {
    var st = state[view];
    st.catIdx = clamp(i, 0, st.cats.length - 1);
    st.items = st.cats[st.catIdx] ? st.cats[st.catIdx].get() : [];
    st.idx = 0;
  }

  // MARK: - Janela reaproveitável (lista de canais e grade)

  // Mantém nós só para os índices [from, to) da lista; reaproveita os que saem da janela para os que entram.
  function Win(track, make, fill) {
    this.track = track; this.make = make; this.fill = fill;
    this.items = null; this.nodes = {}; this.spare = [];
  }
  Win.prototype.render = function (items, from, to) {
    var nodes = this.nodes, i;
    if (items !== this.items) {     // lista nova: tudo vira sobra
      for (i in nodes) this.spare.push(nodes[i]);
      this.nodes = nodes = {};
      this.items = items;
    }
    for (i in nodes) if (i < from || i >= to) { this.spare.push(nodes[i]); delete nodes[i]; }
    for (i = from; i < to && i < items.length; i++) {
      if (nodes[i]) continue;
      var n = this.spare.pop();
      if (!n) { n = this.make(); this.track.appendChild(n); }
      n.style.display = '';
      this.fill(n, items[i], i);
      nodes[i] = n;
    }
    for (var s = 0; s < this.spare.length; s++) { this.spare[s].style.display = 'none'; this.spare[s].classList.remove('focus'); }
  };
  Win.prototype.node = function (i) { return this.nodes[i] || null; };
  Win.prototype.clear = function () { this.render([], 0, 0); this.items = null; };
  // repreenche só os nós visíveis (★ mudou), sem trocar a lista nem animar
  Win.prototype.refresh = function () { for (var i in this.nodes) if (this.items && this.items[i]) this.fill(this.nodes[i], this.items[i], +i); };

  // MARK: - TV ao vivo

  var ROW_H = 92, ROWS = 9;
  var previewId = null, epgTimer = null;
  var epgRows = [], epgIdx = 0, epgCh = null;      // "A SEGUIR" do canal em foco (→ entra nela para marcar lembretes)
  var BELL = '<svg width="22" height="22" viewBox="0 0 24 24" fill="currentColor"><path d="M12 22a2.5 2.5 0 0 0 2.4-2h-4.8a2.5 2.5 0 0 0 2.4 2zm7-6V11a7 7 0 0 0-5.5-6.8V3.5a1.5 1.5 0 0 0-3 0v.7A7 7 0 0 0 5 11v5l-2 2v1h18v-1z"/></svg>';
  var listTrack = $('ivListTrack'), listHi = $('ivListHi'), listMsg = $('ivListMsg');

  var liveWin = new Win(listTrack, function () {
    var n = el('div', 'iv-ch', '<span class="iv-num"></span><span class="iv-logo"></span><span class="iv-chn"></span><span class="iv-fav">★</span>');
    n._img = imgEl();
    n.children[1].appendChild(n._img);
    return n;
  }, function (n, o, i) {
    at(n, 0, i * ROW_H);
    n.children[0].textContent = o.u || i + 1;
    n.children[2].textContent = o.n;
    n._img._nome = o.n;
    setImg(n._img, o.p || IPTV.logo(o.n));
    n.classList.toggle('playing', o.i === previewId);
    n.classList.toggle('fav', IPTV.isFav('live', o.i));
  });

  var liveItems = null;
  function paintList() {
    var st = state.live;
    if (!st.items.length) {
      liveWin.clear(); liveItems = null;
      listHi.style.opacity = 0;
      listMsg.textContent = st.cats[st.catIdx] && st.cats[st.catIdx].id === '_search' ? 'Aperte OK em “Buscar…” e digite o nome do canal.' : 'Nenhum canal aqui.';
      $('ivListPos').textContent = '';
      return;
    }
    listMsg.textContent = '';
    listHi.style.opacity = '';
    var fresh = liveItems !== st.items;
    var top = clamp(st.idx - 4, 0, Math.max(0, st.items.length - ROWS));
    liveWin.render(st.items, Math.max(0, top - 2), top + ROWS + 2);
    // o foco da lista é só o destaque que desliza (#ivListHi)
    if (fresh) { liveItems = st.items; jump(listTrack, 0, -top * ROW_H); jump(listHi, 0, st.idx * ROW_H); enter(listTrack); }
    else { tx(listTrack, 0, -top * ROW_H); tx(listHi, 0, st.idx * ROW_H); }
    listHi.classList.toggle('focus', focus === 'main');
    for (var i = top + ROWS + 2; i < top + ROWS + 6 && i < st.items.length; i++) prefetch(st.items[i].p);
    $('ivListPos').textContent = (st.idx + 1) + ' de ' + st.items.length.toLocaleString('pt-BR');
    clearTimeout(epgTimer);
    epgTimer = setTimeout(paintChannelInfo, 300);
  }

  function refreshPlaying() {
    var nodes = liveWin.nodes;
    for (var i in nodes) nodes[i].classList.toggle('playing', liveWin.items[i] && liveWin.items[i].i === previewId);
  }

  // o canal só entra no "Continuar" depois de 10 s nele (passar pelos canais não conta)
  var seenTimer = null;
  function liveOpts(o) {
    var d = data.live;
    return {
      url: IPTV.url.live(o.i), alt: IPTV.url.live(o.i, 'ts'), kind: 'live', title: o.n,
      kicker: (d.catName[o.c] || '').toUpperCase(),
      onPlay: function () { clearTimeout(seenTimer); },
      // o vídeo começou de fato (canal que não abre não entra no "Continuar"); depois de 10 s, conta se andou
      // pelo menos 5 s (engasgos não zeram a contagem, e um canal congelado não entra)
      onStart: function () {
        var me = this, t0 = Player.time();
        clearTimeout(seenTimer);
        seenTimer = setTimeout(function () { if (Player.current() === me && Player.time() - t0 >= 5) IPTV.touch({ kind: 'live', id: o.i }); }, 10000);
      },
      onFav: function () { return toggleFav('live', o.i); }
    };
  }

  function paintChannelInfo() {
    var st = state.live, o = st.items[st.idx];
    if (!o) return;
    if (epgCh !== o) { epgRows = []; epgCh = o; epgIdx = 0; if (focus === 'epg') focus = 'main'; }
    $('ivEpg').classList.remove('focus');
    $('ivPvKick').textContent = (data.live.catName[o.c] || '').toUpperCase();
    $('ivPvTitle').textContent = o.n;
    $('ivPvNow').textContent = '';
    $('ivPvBar').style.transform = 'scaleX(0)';
    $('ivPvTimes').innerHTML = '';
    $('ivEpg').innerHTML = '<div class="iv-epg-k">A SEGUIR</div><div class="iv-epg-r"><span></span>Carregando o guia…</div>';
    paintPvHint(o);
    enter($('ivPvInfo'));
    var id = o.i;
    var nome = o.n;
    IPTV.epg(id, function (err, list) {
      var now = state.live.items[state.live.idx];
      if (!now || now.i !== id) return;
      if (err || !list || !list.length) { $('ivEpg').innerHTML = '<div class="iv-epg-k">A SEGUIR</div><div class="iv-epg-r"><span></span>Sem guia para este canal.</div>'; return; }
      // o guia fica 10 min em cache: o que já acabou nesse meio tempo não conta
      var t = Date.now() / 1000;
      list = list.filter(function (e) { return e.stop > t; });
      if (!list.length) { $('ivEpg').innerHTML = '<div class="iv-epg-k">A SEGUIR</div><div class="iv-epg-r"><span></span>Sem guia para este canal.</div>'; return; }
      var first = list[0];
      if (first.start <= t) {
        $('ivPvNow').textContent = first.title;
        $('ivPvBar').style.transform = 'scaleX(' + clamp((t - first.start) / (first.stop - first.start), 0, 1) + ')';
        $('ivPvTimes').innerHTML = '<span>' + hm(first.start) + '</span><span>' + hm(first.stop) + '</span>';
        list = list.slice(1);
      }
      epgRows = list.slice(0, 3);
      epgIdx = clamp(epgIdx, 0, Math.max(0, epgRows.length - 1));
      paintEpg();
    }, nome);
  }

  function paintEpg() {
    var o = epgCh, on = focus === 'epg';
    $('ivEpg').classList.toggle('focus', on);
    $('ivEpg').innerHTML = '<div class="iv-epg-k">A SEGUIR' + (on ? ' · OK: LEMBRAR' : '') + '</div>' + epgRows.map(function (e, i) {
      var cls = 'iv-epg-r' + (on && i === epgIdx ? ' on' : '') + (Reminders.has(o.i, e.start) ? ' rem' : '');
      return '<div class="' + cls + '"><span>' + hm(e.start) + '</span>' + esc(e.title) + BELL + '</div>';
    }).join('');
    if (o) paintPvHint(o);
  }

  function enterEpg() {
    var o = state.live.items[state.live.idx];
    if (!epgRows.length || epgCh !== o) return;
    focus = 'epg';
    listHi.classList.remove('focus');
    paintEpg();
  }

  function leaveEpg() {
    focus = 'main';
    listHi.classList.add('focus');
    paintEpg();
  }

  function toggleReminder() {
    var e = epgRows[epgIdx], o = epgCh;
    if (!e || !o) return;
    var on = Reminders.toggle(o.i, o.n, e);
    paintEpg();
    if (window.Inicio) Inicio.toast(on ? 'Lembrete às ' + hm(e.start) + ': ' + e.title : 'Lembrete removido', 3000);
    // a categoria "Lembretes" aparece, some ou muda a contagem
    var st = state.live, was = st.items;
    refreshCats();
    paintCats();
    if (st.items === was) return;
    var k = st.items.indexOf(o);
    if (k >= 0) { st.idx = k; return paintList(); }
    // estava em "Lembretes" e era o último deste canal: o canal sai da lista e o foco volta para ela
    focus = st.items.length ? 'main' : 'cats';
    paintAll();
  }

  function paintPvHint(o) {
    if (focus === 'epg') { $('ivPvHint').textContent = '↑ ↓ programa · ← voltar aos canais'; return; }
    $('ivPvHint').textContent = (o.i === previewId ? 'OK de novo: tela cheia' : 'OK: assistir no quadro') +
      ' · azul: ' + (IPTV.isFav('live', o.i) ? 'tirar ★' : '★') + (inCont() ? ' · amarelo: tirar' : epgRows.length && epgCh === o ? ' · →: lembrete' : '');
  }

  function inCont() { var st = state[view], c = st.cats[st.catIdx]; return !!c && c.id === '_cont'; }

  // amarelo na categoria "Continuar": o item em foco sai da lista
  function removeCont() {
    var st = state[view], o = st.items[st.idx];
    if (!inCont() || !o) return;
    IPTV.forget(view, o.i);
    var idx = st.idx;
    refreshCats();
    if (!inCont()) focus = 'cats';                          // era o último: a categoria sumiu
    else st.idx = clamp(idx, 0, st.items.length - 1);
    paintAll();
    if (window.Inicio) Inicio.toast('Saiu do Continuar: ' + o.n, 2500);
  }

  function playLive() {
    var st = state.live, o = st.items[st.idx];
    if (!o) return;
    if (o.i === previewId && Player.current()) return Player.full();
    previewId = o.i;
    var opts = liveOpts(o);
    opts.zap = { list: st.items, idx: st.idx, make: liveOpts };
    opts.backTo = 'preview';
    // trocou de canal na tela cheia (↑ ↓): a lista acompanha ao voltar
    opts.onBack = function (cur) {
      // segue o canal (não a posição): favoritar na tela cheia pode ter trocado a lista por outra
      var z = cur.zap && cur.zap.list[cur.zap.idx], k = z ? st.items.indexOf(z) : -1;
      if (z) previewId = z.i;
      if (k >= 0) st.idx = k;
      refreshPlaying();
      paintList();
    };
    Player.preview(opts);
    refreshPlaying();
    paintPvHint(o);
  }

  // MARK: - Grade de filmes e séries

  var COLS = 6, CELL_W = 228, CELL_H = 403;
  var POSTER = 'w185';      // exibido em 200×300: o w342 tinha 3,4× mais pixels para decodificar
  var gridTrack = $('ivGridTrack'), gridMsg = $('ivGridMsg');

  var gridWin = new Win(gridTrack, function () {
    var n = el('div', 'iv-card', '<div class="iv-po"><b class="iv-pt"></b><span class="iv-rate"></span><span class="iv-prog"><i></i></span><span class="iv-fav">★</span></div>' +
      '<div class="iv-t"></div><div class="iv-y"></div>');
    n._img = imgEl();
    n.firstChild.insertBefore(n._img, n.firstChild.children[1]);
    return n;
  }, function (n, o, i) {
    var c = IPTV.clean(o.n), y = view === 'series' && o.y ? o.y : c.y;
    var r = parseFloat(o.r), prog = view === 'movie' ? IPTV.progress('m' + o.i) : null;
    at(n, (i % COLS) * CELL_W, Math.floor(i / COLS) * CELL_H);
    var po = n.firstChild;
    po.children[0].textContent = c.t;        // o nome fica atrás do pôster: só aparece sem imagem
    setImg(n._img, o.p ? IPTV.small(o.p, POSTER) : '');
    var rate = po.children[2];
    rate.style.display = r ? '' : 'none';
    rate.textContent = r ? '★ ' + r.toFixed(1) : '';
    var pg = po.children[3];
    pg.style.display = prog ? '' : 'none';
    if (prog) pg.firstChild.style.transform = 'scaleX(' + (prog.t / prog.d) + ')';
    n.children[1].textContent = c.t;
    n.children[2].textContent = y || '';
    n.classList.toggle('focus', focus === 'main' && i === state[view].idx);
    n.classList.toggle('fav', IPTV.isFav(view, o.i));
  });

  var gridItems = null, paintedCell = -1;
  function paintGrid() {
    var st = state[view], cat = st.cats[st.catIdx];
    $('ivGridLabel').textContent = cat ? (cat.id === '_rec' ? 'RECOMENDADOS HOJE · TMDB × SUA PLAYLIST' : cat.name.toUpperCase()) +
      (st.items.length ? ' · ' + st.items.length.toLocaleString('pt-BR') : '') + (cat.id === '_cont' ? ' · AMARELO: TIRAR DAQUI' : '') : '';
    if (!st.items.length) {
      gridWin.clear(); gridItems = null;
      gridMsg.textContent = cat && cat.id === '_search' ? 'Aperte OK em “Buscar…” e digite o nome.' : 'Nada aqui ainda.';
      ambient(null);
      return;
    }
    gridMsg.textContent = '';
    var fresh = gridItems !== st.items;     // lista nova: o Win já recicla todos os nós
    var row = Math.floor(st.idx / COLS), top = Math.max(0, row - 1);
    gridWin.render(st.items, Math.max(0, top - 1) * COLS, (top + 4) * COLS);
    if (fresh) { gridItems = st.items; paintedCell = -1; jump(gridTrack, 0, -top * CELL_H); enter(gridTrack); }
    else tx(gridTrack, 0, -top * CELL_H);
    if (paintedCell !== st.idx) { var old = gridWin.node(paintedCell); if (old) old.classList.remove('focus'); paintedCell = st.idx; }
    var cur = gridWin.node(st.idx);
    if (cur) cur.classList.toggle('focus', focus === 'main');
    for (var i = (top + 4) * COLS; i < (top + 5) * COLS && i < st.items.length; i++) if (st.items[i].p) prefetch(IPTV.small(st.items[i].p, POSTER));
    var o = st.items[st.idx];
    ambient(o && o.p ? IPTV.small(o.p, 'w92') : null);
  }

  // MARK: - Detalhe

  var detail = null;      // { kind, id, item, info, row, btn, season, ep, seasons, eps }
  var lastEp = store('iptvLastEp') || {};
  var epsTrack = $('ivDEpsIn');
  var EP_W = 408;

  function openDetail(kind, id) {
    var o = data[kind] && data[kind].byId[id];
    detail = { kind: kind, id: id, item: o, info: null, row: 0, btn: 0, season: 0, ep: 0, seasons: [], eps: {} };
    backSrc = null;      // reabrir o mesmo título refaz o fundo (o menu pode ter limpado o ambiente)
    root.classList.add('detail');
    focus = 'detail';
    enter($('ivDetail'));
    paintDetail();
    IPTV.info(kind, id, function (err, r) {
      if (!detail || detail.id !== id) return;
      if (err || !r) { $('ivDMeta').textContent = 'Não consegui carregar os detalhes.'; return; }
      detail.info = r;
      if (kind === 'series') {
        var eps = r.episodes || {};
        if (Array.isArray(eps)) { var m = {}; eps.forEach(function (l, i) { if (l && l.length) m[l[0].season || i + 1] = l; }); eps = m; }
        detail.eps = eps;
        detail.seasons = Object.keys(eps).sort(function (a, b) { return a - b; });
        focusResume();
      }
      paintDetail();
    });
  }

  function epList() { return detail && detail.seasons.length ? detail.eps[detail.seasons[detail.season]] || [] : []; }

  // episódio seguinte (pula temporadas vazias); null no fim da série
  function nextEp(seasons, eps, si, ei) {
    if (ei + 1 < (eps[seasons[si]] || []).length) return [si, ei + 1];
    for (var s = si + 1; s < seasons.length; s++) if ((eps[seasons[s]] || []).length) return [s, 0];
    return null;
  }

  // visto até o fim depois da última vez que foi aberto (rever e sair no começo não conta como visto)
  function finished(e, since) {
    var at = IPTV.seen('e' + e.id);
    return !IPTV.progress('e' + e.id) && at && at >= (since || 0);
  }

  // onde a série continua: o último episódio aberto, ou o seguinte se ele foi visto até o fim
  function resumeAt() {
    var d = detail, last = lastEp[d.id];
    if (!last) return null;
    var si = d.seasons.indexOf(String(last.s));
    var ei = (d.eps[last.s] || []).map(function (e) { return String(e.id); }).indexOf(String(last.id));
    if (si < 0 || ei < 0) return null;
    var e = d.eps[last.s][ei], next = false;
    if (finished(e, last.at)) {      // segue para o primeiro depois dele que não foi visto
      do {
        var n = nextEp(d.seasons, d.eps, si, ei);
        if (!n) return null;
        si = n[0]; ei = n[1]; e = d.eps[d.seasons[si]][ei];
      } while (finished(e));
      next = true;
    }
    var pr = IPTV.progress('e' + e.id);
    return { si: si, ei: ei, t: pr ? pr.t : 0, next: next && !pr };
  }

  function focusResume() {
    var r = resumeAt();
    if (r) { detail.season = r.si; detail.ep = r.ei; }
  }

  function detailButtons() {
    var d = detail, b = [];
    if (d.kind === 'movie') {
      var p = IPTV.progress('m' + d.id);
      if (p) { b.push({ t: 'Continuar de ' + clock(p.t), act: function () { playMovie(p.t); } }); b.push({ t: 'Do início', act: function () { playMovie(0); } }); }
      else b.push({ t: 'Assistir', act: function () { playMovie(0); } });
    } else if (d.seasons.length) {
      var r = resumeAt(), e = r && (d.eps[d.seasons[r.si]] || [])[r.ei];
      if (e) {
        b.push({ t: (r.next ? 'Próximo' : 'Continuar') + ' T' + d.seasons[r.si] + ' · E' + (e.episode_num || r.ei + 1) + (r.t ? ' · ' + clock(r.t) : ''), act: function () { playEpisode(r.si, r.ei, r.t); } });
        b.push({ t: 'Do início', act: function () { playEpisode(0, 0, 0); } });
      } else b.push({ t: 'Assistir T' + d.seasons[0] + ' · E1', act: function () { playEpisode(0, 0, 0); } });
    }
    if (b.length) b.push({ t: IPTV.isFav(d.kind, d.id) ? '★ Nos favoritos' : '+ Favoritos', act: function () { toggleFav(d.kind, d.id); paintDetail(); } });
    if (b.length && d.kind === 'series') b.push({ t: IPTV.isPinned(d.kind, d.id) ? '✓ Fixada no início' : 'Fixar no início', act: function () {
      IPTV.togglePin({ kind: d.kind, id: d.id, name: d.title, img: d.art, poster: d.poster });
      paintDetail();
    } });
    return b;
  }

  var backSrc = null;
  function paintDetail() {
    var d = detail;
    if (!d) return;
    var inf = (d.info && d.info.info) || {}, o = d.item || {};
    var c = IPTV.clean((d.info && d.info.movie_data && d.info.movie_data.name) || inf.name || o.n || '');
    var bd = (inf.backdrop_path && inf.backdrop_path[0]) || o.b || inf.cover_big || inf.movie_image || inf.cover || o.p;
    var src = bd ? IPTV.small(bd, 'w1280') : '';
    if (src !== backSrc) {     // a foto grande entra com fade depois de decodificada
      backSrc = src;
      var img = $('ivDBackImg');
      img.classList.remove('ld');
      if (src) { img.onload = function () { if (backSrc === src) img.classList.add('ld'); }; img.src = src; }
      ambient(bd ? IPTV.small(bd, 'w300') : null, true);
    }
    d.title = c.t;
    d.art = bd || '';
    d.poster = o.p || inf.cover || '';
    $('ivDKick').textContent = (d.kind === 'movie' ? 'FILME' : 'SÉRIE') + ' · NA SUA PLAYLIST';
    $('ivDTitle').textContent = c.t;
    var meta = [];
    var year = c.y || String(inf.releasedate || inf.releaseDate || '').slice(0, 4) || o.y;
    if (year) meta.push(year);
    if (inf.genre) meta.push(inf.genre);
    if (inf.duration && d.kind === 'movie') meta.push(String(inf.duration).replace(/^00:/, '').replace(/^0(\d):(\d\d):\d\d$/, '$1 h $2 min'));
    if (parseFloat(inf.rating || o.r)) meta.push('★ ' + parseFloat(inf.rating || o.r).toFixed(1));
    if (d.seasons.length) meta.push(d.seasons.length === 1 ? '1 temporada' : d.seasons.length + ' temporadas');
    $('ivDMeta').textContent = d.info ? meta.join(' · ') : 'Carregando…';
    $('ivDPlot').textContent = inf.plot || inf.description || '';
    var btns = detailButtons();
    d.btns = btns;
    d.btn = Math.min(d.btn, Math.max(0, btns.length - 1));
    $('ivDBtns').innerHTML = btns.map(function (b, i) {
      return '<div class="iv-btn' + (i === 0 ? ' primary' : '') + (d.row === 0 && i === d.btn ? ' focus' : '') + '">' + (i === 0 ? '<svg width="24" height="24" viewBox="0 0 24 24"><path d="M7 4l13 8-13 8z" fill="currentColor"/></svg>' : '') + esc(b.t) + '</div>';
    }).join('');
    var isSeries = d.kind === 'series';
    $('ivDSeasons').style.display = isSeries ? '' : 'none';
    $('ivDEps').style.display = isSeries ? '' : 'none';
    if (!isSeries) return;
    paintSeasons();
    paintEps();
  }

  // temporadas: montadas uma vez por série; a trilha desliza para a escolhida ficar à vista
  var seasonsTrack = $('ivDSeasonsIn'), seasonNodes = [], seasonsFor = null, seasonsAt = -1;
  var seasonLefts = null, seasonRoom = 0, seasonFull = 0;
  // medida feita antes da fonte carregar sai errada: mede de novo na próxima troca
  if (document.fonts && document.fonts.addEventListener) document.fonts.addEventListener('loadingdone', function () { seasonLefts = null; seasonsAt = -1; });
  function paintSeasons() {
    var d = detail;
    if (seasonsFor !== d.seasons) {
      seasonsFor = d.seasons;
      seasonsTrack.innerHTML = d.seasons.map(function (s) { return '<div class="iv-season">Temporada ' + esc(s) + '</div>'; }).join('');
      seasonNodes = [].slice.call(seasonsTrack.children);
      jump(seasonsTrack, 0, 0);
      seasonsAt = -1;
      seasonLefts = null;
    }
    seasonNodes.forEach(function (n, i) {
      n.classList.toggle('on', i === d.season);
      n.classList.toggle('focus', d.row === 1 && i === d.season);
    });
    var n = seasonNodes[d.season];
    if (!n || seasonsAt === d.season) return;     // só mede o layout quando a temporada muda
    seasonsAt = d.season;
    // medido uma vez por série: ler o layout a cada troca custava ~30 ms na TV
    if (!seasonLefts) {
      seasonLefts = seasonNodes.map(function (x) { return x.offsetLeft; });
      seasonRoom = $('ivDSeasons').offsetWidth;
      seasonFull = seasonsTrack.scrollWidth;
    }
    tx(seasonsTrack, -clamp(seasonLefts[d.season] - 160, 0, Math.max(0, seasonFull - seasonRoom + 40)), 0);
  }

  // episódios: cada temporada tem a sua trilha, montada uma vez por série (a aberta na hora, as outras aos poucos
  // depois). Trocar de temporada só esconde uma trilha e mostra outra pronta, com as fotos já baixadas.
  var seasonEps = {}, epsSeries = null, shownSeason = null, buildTimer = 0;

  function paintEps() {
    var d = detail, key = d.seasons[d.season];
    if (key == null) {      // detalhes ainda chegando: some a trilha anterior (reabrir a mesma série reaproveita tudo)
      if (seasonEps[shownSeason]) seasonEps[shownSeason].box.style.display = 'none';
      shownSeason = null;
      return;
    }
    if (epsSeries !== d.eps) {
      epsSeries = d.eps;
      seasonEps = {};
      shownSeason = null;
      epLoads = [];
      epLoading = 0; epGen++;      // fotos ainda baixando da série anterior não ocupam mais vaga
      clearTimeout(buildTimer);
      epsTrack.innerHTML = '';
      enter(epsTrack);
    }
    var t = seasonEps[key] || buildSeason(key, true);
    var x = -epsX(d.ep, t.nodes.length);
    if (shownSeason !== key) {
      if (seasonEps[shownSeason]) seasonEps[shownSeason].box.style.display = 'none';
      t.box.style.display = '';     // estava escondida: aparece já no lugar, sem animar (jump forçava layout)
      shownSeason = key;
      t.x = x;
      // as fotos desta temporada passam na frente da fila (montada aos poucos, ela estava no fim)
      var mine = [], rest = [];
      epLoads.forEach(function (q) { (q[2] === t ? mine : rest).push(q); });
      epLoads = mine.concat(rest);
      clearTimeout(buildTimer);
      buildTimer = setTimeout(buildNext, 120);
      pumpEpLoads();
    }
    showNear(t, d.ep);
    var want = d.row === 2 ? t.nodes[d.ep] : null;     // só o anterior e o novo: a temporada pode ter centenas
    if (t.fn !== want) {
      if (t.fn) t.fn.classList.remove('focus');
      if (want) want.classList.add('focus');
      t.fn = want;
    }
    // salto longe (retomar depois do player): sem animar, senão a trilha passa por episódios escondidos
    if (Math.abs(x - t.x) > 4 * EP_W) jump(t.box, x, 0);
    else tx(t.box, x, 0);
    t.x = x;
  }

  // só os episódios perto da tela ficam na página: temporada de 293 episódios virava uma trilha de 120 mil px,
  // e a TV refazia as camadas dela a cada quadro (o fundo anima devagar)
  function showNear(t, ep) {
    var first = epsX(ep, t.nodes.length) / EP_W;
    var lo = Math.max(0, first - 3), hi = Math.min(t.nodes.length, first + 9);
    if (lo === t.lo && hi === t.hi) return;
    for (var i = t.lo; i < t.hi; i++) if (i < lo || i >= hi) t.nodes[i].style.display = 'none';
    for (i = lo; i < hi; i++) if (i < t.lo || i >= t.hi) t.nodes[i].style.display = '';
    t.lo = lo; t.hi = hi;
  }

  function epsX(ep, n) { return clamp(ep - 1, 0, Math.max(0, n - 4)) * EP_W; }

  function buildSeason(key, now) {
    var eps = detail.eps[key] || [];
    var t = { box: el('div', 'iv-eps-s'), nodes: [], eps: eps, lo: 0, hi: 0, x: 0, fn: null };
    var imgs = [];
    eps.forEach(function (e, i) {
      var ei = e.info || {};
      var title = String(e.title || '').replace(/^.*?S\d+E\d+\s*[-–]?\s*/i, '') || 'Episódio ' + (e.episode_num || i + 1);
      var n = el('div', 'iv-ep', '<div class="iv-eth"><span class="iv-prog"><i></i></span><span class="iv-seen">✓ Assistido</span></div>' +
        '<div class="iv-t"></div><div class="iv-y"></div>');
      var img = imgEl();
      n.firstChild.insertBefore(img, n.firstChild.firstChild);
      imgs.push([img, ei.movie_image ? IPTV.small(ei.movie_image, 'w500') : '', t]);
      n.children[1].textContent = 'E' + (e.episode_num || i + 1) + ' · ' + title;
      n.children[2].textContent = ei.duration_secs ? Math.round(ei.duration_secs / 60) + ' min' : ei.duration || '';
      at(n, i * EP_W, 0);
      n.style.display = 'none';      // showNear mostra os de perto
      epState(n, e);
      t.nodes.push(n);
      t.box.appendChild(n);
    });
    t.box.style.display = 'none';
    epsTrack.appendChild(t.box);
    seasonEps[key] = t;
    // a temporada aberta passa na frente da fila, a partir do episódio em foco
    if (now) { var from = Math.max(0, detail.ep - 1); epLoads = imgs.slice(from).concat(imgs.slice(0, from), epLoads); }
    else epLoads = epLoads.concat(imgs);
    pumpEpLoads();
    return t;
  }

  // monta a próxima temporada ainda não montada, das mais perto da aberta para as mais longe
  function buildNext() {
    var d = detail;
    if (!d || d.eps !== epsSeries || Player.mode() === 'full') return;     // durante o vídeo, afterPlay retoma
    for (var k = 1; k < d.seasons.length; k++) {
      var s = [d.seasons[d.season + k], d.seasons[d.season - k]];
      for (var j = 0; j < 2; j++) if (s[j] != null && !seasonEps[s[j]]) { buildSeason(s[j], false); buildTimer = setTimeout(buildNext, 60); return; }
    }
  }

  // fotos dos episódios: no máximo 6 baixando ao mesmo tempo; trilha escondida não decodifica nada
  // (fora da série ou com o vídeo na tela a fila espera: não disputa a rede com o começo do stream)
  var epLoads = [], epLoading = 0, epGen = 0;
  function pumpEpLoads() {
    while (detail && Player.mode() !== 'full' && epLoading < 6 && epLoads.length) {
      var q = epLoads.shift();
      if (!q[1]) { q[0].style.display = 'none'; continue; }
      epLoading++;
      loadEpImg(q[0], q[1]);
    }
  }
  function loadEpImg(img, src) {
    var gen = epGen, done = false;
    // um servidor que não responde não prende a vaga para sempre
    var timer = setTimeout(function () { free(); }, 15000);
    function free() {
      if (done) return;
      done = true;
      clearTimeout(timer);
      if (gen !== epGen) return;     // a série mudou e zerou a contagem
      epLoading--;
      pumpEpLoads();
    }
    img.onload = function () { img.classList.add('ld'); free(); };
    img.onerror = function () { img.style.display = 'none'; free(); };
    img.src = src;
  }

  function epState(n, e) {
    var pr = IPTV.progress('e' + e.id), seen = !pr && !!IPTV.seen('e' + e.id);
    n.classList.toggle('prog', !!pr);
    n.classList.toggle('seen', seen);
    if (pr) n.querySelector('.iv-prog i').style.transform = 'scaleX(' + (pr.t / pr.d) + ')';
  }

  function closeDetail() {
    detail = null;
    root.classList.remove('detail');
    focus = 'main';
    if (!data[view]) return Menu.close();
    paintAll();
  }

  // MARK: - Reproduzir filme e episódio

  function afterPlay() {
    if (!detail) return;
    Object.keys(seasonEps).forEach(function (k) {     // progresso novo nos episódios, sem remontar
      seasonEps[k].nodes.forEach(function (n, i) { epState(n, seasonEps[k].eps[i]); });
    });
    if (detail.kind === 'series') focusResume();
    paintDetail();
    if (detail.eps === epsSeries) {      // fila e montagem pausadas durante o vídeo
      pumpEpLoads();
      clearTimeout(buildTimer);
      buildTimer = setTimeout(buildNext, 120);
    }
  }

  // etiqueta da versão a partir das tags do nome (4K, FHD, DUB, Cinema…); sem tag, o que estiver entre [ ]; senão "Padrão"
  function verLabel(n) {
    var s = String(n || '').toUpperCase().replace(/[._]/g, ' ');
    var m = s.match(/\b(4K|UHD|FHD|FULL ?HD|HDR|HD|SD|H ?265|HEVC|X265|H ?264|DUBLADO|DUB|LEGENDADO|LEG|DUAL|NACIONAL|CINEMA|CINE|TELECINE|TELESYNC|CAM)\b/g);
    if (m) return m.join(' ');
    var b = s.match(/\[([^\]]+)\]/);
    return b ? b[1].replace(/\s+/g, ' ').trim() : 'Padrão';
  }

  function playMovie(start) {
    var d = detail, o = d.item || {}, md = (d.info && d.info.movie_data) || {};
    var c = IPTV.clean(o.n || md.name || '');
    var key = 'm' + d.id;
    Player.play({
      url: IPTV.url.movie(d.id, md.container_extension || o.x), kind: 'movie', title: c.t, kicker: 'FILME' + (c.y ? ' · ' + c.y : ''),
      key: key, entry: { kind: 'movie', id: d.id }, start: start, onClose: afterPlay
    });
    attachVersions(key, o, c.t);
  }

  // a TV mantém só ~35 s de buffer e não enche com pausado: contra travamento, o jeito é uma cópia mais leve.
  // Procura no catálogo outras entradas do mesmo filme (mesmo nome sem tags) e liga a troca por ↑ ↓ no player.
  function attachVersions(key, o, title) {
    IPTV.list('movie', function (err, v) {
      if (err || !v || !v.items || !Player.current() || Player.current().key !== key) return;
      var target = IPTV.norm(o.n), tgtYear = IPTV.clean(o.n).y, vers = [], idx = 0;
      v.items.forEach(function (it) {
        if (IPTV.norm(it.n) !== target) return;
        var iy = IPTV.clean(it.n).y;                       // mesmo nome mas ano diferente = outro filme (remake)
        if (tgtYear && iy && iy !== tgtYear) return;
        if (String(it.i) === String(o.i)) idx = vers.length;
        vers.push(it);
      });
      if (vers.length < 2) return;
      var zap = {
        list: vers, idx: idx,
        make: function (it) {
          return {
            url: IPTV.url.movie(it.i, it.x), kind: 'movie', title: title,
            kicker: 'FILME · ' + verLabel(it.n), verLabel: verLabel(it.n),
            key: 'm' + it.i, entry: { kind: 'movie', id: it.i }, start: Player.time()
          };
        }
      };
      Player.setZap(key, zap, '↑ ↓ trocam a qualidade (' + vers.length + ' versões)');
    });
  }

  function episodeOpts(sid, name, seasons, eps, si, ei, start) {
    var list = eps[seasons[si]] || [], e = list[ei];
    if (!e) return null;
    var n = e.episode_num || ei + 1;
    var title = String(e.title || '').replace(/^.*?S\d+E\d+\s*[-–]?\s*/i, '') || 'Episódio ' + n;
    return {
      url: IPTV.url.episode(e), kind: 'episode', title: 'E' + n + ' · ' + title,
      kicker: name.toUpperCase() + ' · T' + seasons[si] + ' E' + n,
      key: 'e' + e.id, entry: { kind: 'series', id: sid }, start: start,
      onPlay: function () { lastEp[sid] = { s: seasons[si], id: e.id, at: Date.now() }; store('iptvLastEp', lastEp); },
      next: function () {
        var n = nextEp(seasons, eps, si, ei);
        return n ? episodeOpts(sid, name, seasons, eps, n[0], n[1], 0) : null;
      }
    };
  }

  function playEpisode(si, ei, start) {
    var d = detail;
    var name = IPTV.clean((d.info && d.info.info && d.info.info.name) || (d.item && d.item.n) || '').t;
    var o = episodeOpts(d.id, name, d.seasons, d.eps, si, ei, start);
    if (!o) return;
    o.onClose = afterPlay;
    Player.play(o);
  }

  // MARK: - Favoritos

  // Só refaz as categorias quando "Favoritos" aparece, some ou é a categoria aberta; senão muda o número e as ★ visíveis.
  function toggleFav(kind, id) {
    var on = IPTV.toggleFav(kind, id);
    if (kind !== view || !data[kind]) return on;
    var st = state[view], cur = st.cats[st.catIdx], n = favItems(kind).length, fi = -1;
    for (var k = 0; k < st.cats.length; k++) if (st.cats[k].id === '_fav') fi = k;
    if ((cur && cur.id === '_fav') || (fi < 0) !== !n) { refreshCats(); if (!detail) paintAll(); }
    else if (fi >= 0) {
      st.cats[fi].n = n;
      var c = catNodes[fi];
      if (catsFor === st.cats && c && c.lastChild.tagName === 'I') c.lastChild.textContent = n.toLocaleString('pt-BR');
    }
    (view === 'live' ? liveWin : gridWin).refresh();
    if (view === 'live' && !detail && st.items[st.idx]) paintPvHint(st.items[st.idx]);
    return on;
  }

  // MARK: - Pintura geral

  function showView() {
    root.classList.toggle('v-live', view === 'live');
    root.classList.toggle('v-grid', view !== 'live');
  }

  function paintAll() {
    showView();
    paintTabs();
    paintCats();
    paintBody();
  }

  // Andar pelas categorias só move o destaque; a lista ou a grade (até 30 pôsteres para baixar e decodificar)
  // é montada quando a seta para. Segurar a seta não refaz a grade a cada passo.
  var bodyTimer = null;
  function paintBody() {
    clearTimeout(bodyTimer);
    bodyTimer = null;
    if (!data[view]) return;
    if (view === 'live') { paintList(); ambient(null); } else paintGrid();
  }
  function paintBodySoon() {
    clearTimeout(bodyTimer);
    bodyTimer = setTimeout(paintBody, 200);
  }

  function setView(v) {
    if (v !== 'live' && Player.mode() === 'preview') { Player.stop(); previewId = null; }
    root.classList.remove('loading');       // a aba que estava carregando pode ter ficado para trás
    view = v;
    tabIdx = VIEWS.indexOf(v);
    showView();
    paintTabs();
    if (data[v]) { refreshCats(); return paintAll(); }
    catsEl.innerHTML = ''; catsFor = null;
    liveWin.clear(); liveItems = null; gridWin.clear(); gridItems = null;
    listMsg.textContent = gridMsg.textContent = 'Carregando ' + NAMES[v] + ' da playlist…';
    $('ivGridLabel').textContent = '';
    root.classList.add('loading');
    load(v, function (ok, err) {
      if (view !== v || !open) return;
      root.classList.remove('loading');
      if (!ok) {
        listMsg.textContent = gridMsg.textContent = 'Não consegui carregar a playlist' + (err ? ' (' + err.message + ')' : '') + '. Volte e tente de novo.';
        return;
      }
      refreshCats();
      paintAll();
    });
  }

  // recalcula as categorias mantendo a selecionada (o histórico e os destaques mudam)
  function refreshCats() {
    var st = state[view], prev = st.cats[st.catIdx], idx = st.idx, was = st.items[idx];
    st.cats = buildCats(view);
    var i = -1;
    if (prev) for (var k = 0; k < st.cats.length; k++) if (st.cats[k].id === prev.id) i = k;
    if (i < 0) {    // primeira vez: favoritos (ao vivo) ou destaques (filmes/séries), senão "Todos"
      for (var j = 0; j < st.cats.length; j++) if (st.cats[j].id === (view === 'live' ? '_fav' : '_rec')) { i = j; break; }
      if (i < 0) for (j = 0; j < st.cats.length; j++) if (st.cats[j].id === '_all') i = j;
    }
    selectCat(i);
    if (prev && st.cats[i].id === prev.id) {
      // "Continuar" e "Favoritos" mudam de ordem: o foco segue o mesmo item, não a mesma posição
      var w = was ? st.items.indexOf(was) : -1;
      st.idx = w >= 0 ? w : clamp(idx, 0, Math.max(0, st.items.length - 1));
    }
  }

  // MARK: - Busca (teclado da TV; a procura roda no worker)

  var input = $('ivSearch');
  function startSearch() {
    focus = 'search';
    root.classList.add('searching');
    input.value = searchText[view] || '';
    input.focus();
  }
  function endSearch(run) {
    if (focus !== 'search') return;
    root.classList.remove('searching');
    focus = 'cats';
    input.blur();
    if (!run) return paintAll();
    var v = view, q = input.value.trim();
    searchText[v] = q;
    if (!q) { searchRes[v] = []; refreshCats(); selectCat(0); return paintAll(); }
    gridMsg.textContent = listMsg.textContent = 'Procurando…';
    IPTV.search(v, q, function (ids) {
      if (!open || view !== v) return;
      var d = data[v];
      searchRes[v] = ids.map(function (id) { return d.byId[id]; }).filter(Boolean);
      refreshCats();
      selectCat(0);
      if (state[v].items.length && focus === 'cats') focus = 'main';
      paintAll();
    });
  }
  input.addEventListener('keydown', function (e) {
    if (e.keyCode === K.OK) { e.preventDefault(); e.stopPropagation(); endSearch(true); }
    else if (e.keyCode === K.BACK || e.keyCode === K.ESC) { e.preventDefault(); e.stopPropagation(); endSearch(false); }
  });
  input.addEventListener('blur', function () { if (focus === 'search') endSearch(true); });

  // MARK: - Número do canal (0–9 no controle)

  // Na aba TV ao vivo e na tela cheia de um canal: os dígitos aparecem num quadro no canto; 2 s sem tecla, OK ou o
  // último dígito possível sintonizam. Voltar desiste. O canal sai da categoria aberta, senão de "Todos".
  var NUM_WAIT = 2000;
  var numBox = $('chNum'), numDigits = $('chNumD'), numName = $('chNumName'), numBar = $('chNumBar');
  var numImg = imgEl();
  $('chNumLogo').appendChild(numImg);
  var numBuf = '', numTimer = null, numHideTimer = null;

  function canTune() {
    if (!open || detail || focus === 'search' || !data.live) return false;
    if (Player.mode() === 'full') return !!Player.current() && Player.current().kind === 'live';
    return view === 'live';
  }

  function paintNum(miss) {
    var d = data.live, len = Math.max(d.numLen, numBuf.length), html = '';
    for (var i = 0; i < len; i++) html += i < numBuf.length ? '<b' + (i === numBuf.length - 1 && !miss ? ' class="pop"' : '') + '>' + numBuf[i] + '</b>' : '<i></i>';
    numDigits.innerHTML = html;
    var o = miss ? null : d.byNum[+numBuf];
    numBox.classList.toggle('miss', !!miss);
    numBox.classList.toggle('hit', !!o);
    numName.textContent = miss ? 'Canal ' + (+numBuf) + ' não existe' : o ? o.n : 'Digite o número do canal';
    // canal sem logo: nem o quadrinho cinza aparece
    // (logo do servidor quebrada ou ausente: a do pacote, como na lista)
    var src = o ? o.p || IPTV.logo(o.n) : '';
    $('chNumLogo').style.display = src ? '' : 'none';
    if (src && numImg._nome !== o.n) {
      numImg._nome = o.n; numImg._alt = 0;
      numImg.classList.remove('ld'); numImg.style.display = ''; numImg.src = src;
    }
    numBox.classList.add('on');
  }

  // a barra esvazia no tempo que falta para sintonizar (só transform)
  function restartNumBar() {
    numBar.classList.add('nt');
    numBar.style.transform = 'scaleX(1)';
    void numBar.offsetWidth;
    numBar.classList.remove('nt');
    numBar.style.transform = 'scaleX(0)';
  }

  function numPush(dg) {
    if (numBuf.length >= 5) numBuf = '';
    if (numBuf === '0') numBuf = '';
    numBuf += dg;
    clearTimeout(numHideTimer);
    clearTimeout(numTimer);
    paintNum(false);
    if (numBuf.length >= data.live.numLen && data.live.byNum[+numBuf]) { numBar.style.transform = 'scaleX(0)'; numTimer = setTimeout(numCommit, 350); return; }
    restartNumBar();
    numTimer = setTimeout(numCommit, NUM_WAIT);
  }

  function numHide() {
    clearTimeout(numTimer);
    clearTimeout(numHideTimer);
    numBuf = '';
    numBox.classList.remove('on');
  }

  function numCommit() {
    clearTimeout(numTimer);
    if (!numBuf) return;
    var o = canTune() ? data.live.byNum[+numBuf] : null;
    if (!o) {
      paintNum(true);
      numBar.style.transform = 'scaleX(0)';
      var shown = numBuf;
      numHideTimer = setTimeout(function () { if (numBuf === shown) numHide(); }, 1500);
      return;
    }
    numHide();
    tune(o);
  }

  function tune(o) {
    var full = Player.mode() === 'full', cur = Player.current(), st = state.live;
    if (full && cur && cur.zap && cur.zap.list[cur.zap.idx] === o) return;      // já está nele
    var k = st.items.indexOf(o);
    if (k < 0) {
      for (var j = 0; j < st.cats.length; j++) if (st.cats[j].id === '_all') selectCat(j);
      k = st.items.indexOf(o);
    }
    if (k < 0) return;
    st.idx = k;
    focus = 'main';
    if (full) previewId = null;       // na tela cheia, ↑ ↓ podem ter trocado o canal: carrega sempre
    paintAll();
    if (!full && o.i === previewId && Player.current()) return;      // já está no quadro: não abre a tela cheia
    playLive();
    if (full) Player.full();
  }

  // tecla de número (ou OK/Voltar com número sendo digitado); false = não é com o número
  function numKey(code, repeat) {
    var dg = code >= 48 && code <= 57 ? code - 48 : code >= 96 && code <= 105 ? code - 96 : -1;
    if (dg < 0 && !numBuf) return false;
    if (!canTune()) { if (numBuf) numHide(); return false; }
    if (dg >= 0) { if (!repeat) numPush(dg); return true; }
    if (code === K.OK) { if (!repeat) numCommit(); return true; }
    if (code === K.BACK || code === K.ESC) { numHide(); return true; }
    numHide();
    return false;      // outra tecla: desiste do número e a tecla segue normal
  }

  // MARK: - Teclas

  var tabsFrom = 'cats';       // de onde se subiu para as abas (↓ volta para lá)

  function keyBrowse(code, repeat) {
    var st = state[view], n = st.items.length;
    if (focus === 'tabs') {
      if (code === K.LEFT || code === K.RIGHT) { tabIdx = clamp(tabIdx + (code === K.RIGHT ? 1 : -1), 0, 2); if (VIEWS[tabIdx] !== view) setView(VIEWS[tabIdx]); else paintTabs(); }
      else if (code === K.DOWN || code === K.OK) { if (data[view]) { focus = tabsFrom === 'main' && st.items.length ? 'main' : 'cats'; paintAll(); } }
      return;
    }
    if (!data[view]) return;
    if (focus === 'epg') {
      if (code === K.UP || code === K.DOWN) { epgIdx = clamp(epgIdx + (code === K.DOWN ? 1 : -1), 0, epgRows.length - 1); paintEpg(); }
      else if (code === K.LEFT) leaveEpg();
      else if (code === K.OK) toggleReminder();
      return;
    }
    if (focus === 'cats') {
      if (code === K.UP) { if (st.catIdx === 0) { if (repeat) return; tabsFrom = 'cats'; focus = 'tabs'; tabIdx = VIEWS.indexOf(view); paintTabs(); paintCats(); return; } selectCat(st.catIdx - 1); paintCats(); paintBodySoon(); }
      else if (code === K.DOWN) { if (st.catIdx < st.cats.length - 1) { selectCat(st.catIdx + 1); paintCats(); paintBodySoon(); } }
      else if (code === K.OK && st.cats[st.catIdx].id === '_search') startSearch();
      else if ((code === K.RIGHT || code === K.OK) && n) { focus = 'main'; paintAll(); }
      return;
    }
    // focus === 'main'
    if (view === 'live') {
      if (code === K.UP && st.idx === 0) { if (!repeat) { tabsFrom = 'main'; focus = 'tabs'; tabIdx = VIEWS.indexOf(view); paintAll(); } }
      else if (code === K.UP || code === K.DOWN) { var r = clamp(st.idx + (code === K.DOWN ? 1 : -1), 0, n - 1); if (r !== st.idx) { st.idx = r; paintList(); } }
      else if (code === K.LEFT) { focus = 'cats'; paintAll(); }
      else if (code === K.RIGHT) enterEpg();
      else if (code === K.OK) playLive();
      else if (code === K.BLUE && st.items[st.idx]) toggleFav('live', st.items[st.idx].i);
      else if (code === K.YELLOW) removeCont();
      return;
    }
    var col = st.idx % COLS, was = st.idx;
    if (code === K.LEFT) { if (col === 0) { focus = 'cats'; paintAll(); return; } st.idx--; }
    else if (code === K.RIGHT) { if (col === COLS - 1 || st.idx + 1 >= n) return; st.idx++; }
    else if (code === K.UP) { if (st.idx < COLS) { if (!repeat) { tabsFrom = 'main'; focus = 'tabs'; tabIdx = VIEWS.indexOf(view); paintAll(); } return; } st.idx -= COLS; }
    else if (code === K.DOWN) { if (st.idx + COLS >= n) { if (Math.floor(st.idx / COLS) === Math.floor((n - 1) / COLS)) return; st.idx = n - 1; } else st.idx += COLS; }
    else if (code === K.OK) { var o = st.items[st.idx]; if (o) openDetail(view, o.i); return; }
    else if (code === K.BLUE) { if (st.items[st.idx]) toggleFav(view, st.items[st.idx].i); return; }
    else if (code === K.YELLOW) return removeCont();
    if (st.idx !== was) paintGrid();
  }

  function keyDetail(code) {
    var d = detail;
    var rows = d.kind === 'series' && d.seasons.length ? 3 : 1;
    if (code === K.UP) d.row = Math.max(0, d.row - 1);
    else if (code === K.DOWN) d.row = Math.min(rows - 1, d.row + 1);
    else if (code === K.LEFT || code === K.RIGHT) {
      var dx = code === K.RIGHT ? 1 : -1;
      if (d.row === 0) d.btn = clamp(d.btn + dx, 0, d.btns.length - 1);
      else if (d.row === 1) { var s = clamp(d.season + dx, 0, d.seasons.length - 1); if (s !== d.season) { d.season = s; d.ep = 0; } }
      else d.ep = clamp(d.ep + dx, 0, epList().length - 1);
    } else if (code === K.OK) {
      if (d.row === 0 && d.btns[d.btn]) return d.btns[d.btn].act();
      if (d.row === 1) { d.row = 2; }
      else if (d.row === 2) { var pr = IPTV.progress('e' + (epList()[d.ep] || {}).id); return playEpisode(d.season, d.ep, pr ? pr.t : 0); }
    } else if (code === K.BLUE) toggleFav(d.kind, d.id);
    paintDetail();
  }

  function act(code, repeat) { if (detail) keyDetail(code); else keyBrowse(code, repeat); }

  // Setas: um passo por quadro. Toques soltos sempre andam; a repetição da tecla segurada só entra com a fila vazia
  // (a TV repete mais rápido do que desenha, e a seleção continuaria andando depois de soltar).
  var moves = [], moveFrame = 0;
  function drain() {
    moveFrame = 0;
    var m = moves.shift();
    if (m && open) act(m[0], m[1]);
    if (moves.length) moveFrame = requestAnimationFrame(drain);
  }
  function flush() { while (moves.length) { var m = moves.shift(); act(m[0], m[1]); } if (moveFrame) { cancelAnimationFrame(moveFrame); moveFrame = 0; } }

  function key(code, repeat) {
    if (!open) return false;
    if (focus === 'search') return false;       // o teclado da TV cuida
    if (repeat && (code === K.OK || code === K.BACK || code === K.ESC || code === K.BLUE || code === K.YELLOW)) return true;   // segurar não encadeia ações
    if (code >= 37 && code <= 40) {
      if (repeat ? moves.length > 0 : moves.length >= 4) return true;
      moves.push([code, repeat]);
      if (!moveFrame) moveFrame = requestAnimationFrame(drain);
      return true;
    }
    flush();
    if (code === K.BACK || code === K.ESC) {
      if (detail) { if (detailOnly) Menu.close(); else closeDetail(); return true; }
      if (focus === 'epg') { leaveEpg(); return true; }
      if (focus === 'main') { focus = 'cats'; paintAll(); return true; }
      Menu.close();
      return true;
    }
    act(code);
    return true;
  }

  // MARK: - API

  var detailOnly = false;     // aberto direto no detalhe (cartão do início): Voltar fecha o menu
  var showTimer = null;

  window.Menu = {
    // opts: { view, detail: {kind, id}, onClose }
    open: function (opts) {
      opts = opts || {};
      open = true;
      onClose = opts.onClose || null;
      if (imgQ.length && !imgFrame) imgFrame = requestAnimationFrame(pumpImgs);
      clearTimeout(showTimer);
      root.className = 'on';
      void root.offsetWidth;
      root.classList.add('in');           // entra com fade e um leve zoom
      // depois da entrada, o launcher por baixo sai da composição (a GPU só desenha o menu)
      showTimer = setTimeout(function () { if (open) document.body.classList.add('iptv-open'); }, 320);
      detail = null;
      detailOnly = false;
      focus = 'cats';
      moves = [];
      if (opts.detail) {
        view = opts.detail.kind;
        tabIdx = VIEWS.indexOf(view);
        detailOnly = true;
        var want = opts.detail;
        load(view, function (ok) {
          if (!open || !detail || detail.kind !== want.kind || detail.id !== want.id) return;
          if (!ok) return;
          refreshCats();
          detail.item = data[want.kind].byId[want.id];
          paintDetail();
        });
        showView();
        paintTabs();
        openDetail(opts.detail.kind, opts.detail.id);
        return;
      }
      setView(opts.view || view);
    },
    close: function () {
      if (!open) return;
      if (Player.mode()) Player.stop();
      previewId = null;
      if (focus === 'search') endSearch(false);
      numHide();
      open = false;
      detail = null;
      moves = [];
      clearTimeout(showTimer);
      clearTimeout(ambTimer);
      clearTimeout(epgTimer);
      clearTimeout(bodyTimer); bodyTimer = null;
      clearTimeout(mqTimer);
      clearTimeout(seenTimer);
      // a fila de imagens pausa (sem disputar a TV com a animação do início) e continua ao reabrir
      if (imgFrame) { cancelAnimationFrame(imgFrame); imgFrame = 0; }
      if (moveFrame) { cancelAnimationFrame(moveFrame); moveFrame = 0; }
      document.body.classList.remove('iptv-open');
      root.classList.remove('in');        // sai com fade; some de vez quando a transição acaba
      showTimer = setTimeout(function () { if (!open) { root.className = ''; ambSrc = null; ambA.classList.remove('on'); ambB.classList.remove('on'); } }, 260);
      var cb = onClose; onClose = null;
      if (cb) cb();
    },
    isOpen: function () { return open; },
    // abre um canal ao vivo em tela cheia (clique no lembrete); espera a lista se ela ainda estiver carregando
    watch: function (id) {
      if (!open) return;
      if (detail) { detail = null; root.classList.remove('detail'); }
      if (view !== 'live') setView('live');
      var tries = 0;
      (function go() {
        if (!open) return;
        var o = data.live && data.live.byId[id];
        if (!o) { if (!data.live && ++tries < 120) setTimeout(go, 500); return; }
        if (focus === 'cats' || focus === 'tabs' || focus === 'epg') focus = 'main';
        tune(o);
        Player.full();
      })();
    },
    key: key,
    numKey: numKey,
    setRecs: function (picks) { recPicks = picks || []; }
  };
})();
