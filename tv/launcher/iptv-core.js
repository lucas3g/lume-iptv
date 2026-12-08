// IPTV — motor de dados da playlist (Xtream Codes). Roda dentro do Web Worker (iptv-worker.js), longe da tela;
// se a TV não abrir o worker, o mesmo código roda na página (iptv.js decide).
//  - baixa as listas, compacta e guarda no IndexedDB por 12 h (filmes ~9 MB, séries ~5 MB);
//  - cruza os destaques do TMDB com a playlist: primeiro pelo arquivo do pôster (a playlist usa os pôsteres do TMDB),
//    depois título + ano, depois começo do nome com o ano exato;
//  - busca por nome sem acento.
(function (G) {
  'use strict';

  var LIST_TTL = 12 * 3600000;

  function req(method, url, body, headers, timeout, cb) {
    var x = new XMLHttpRequest();
    x.open(method, url, true);
    x.timeout = timeout || 20000;
    for (var h in headers || {}) x.setRequestHeader(h, headers[h]);
    x.onload = function () {
      if (x.status < 200 || x.status >= 300) return cb(new Error('HTTP ' + x.status));
      var v;
      try { v = JSON.parse(x.responseText); } catch (e) { return cb(e); }
      cb(null, v);      // fora do try: um erro de quem chamou não pode chamar cb de novo
    };
    x.onerror = x.ontimeout = function () { cb(new Error('sem rede')); };
    x.send(body ? JSON.stringify(body) : null);
  }
  function get(url, timeout, cb) { req('GET', url, null, null, timeout, cb); }

  // MARK: - IndexedDB (chave → valor); sem ele, só memória

  var dbp = null;
  function db(cb) {
    if (dbp) return dbp.push ? dbp.push(cb) : cb(dbp);
    dbp = [cb];
    var done = function (d) { var q = dbp; dbp = d || false; q.forEach(function (f) { f(dbp); }); };
    try {
      var r = indexedDB.open('iptv', 1);
      r.onupgradeneeded = function () { r.result.createObjectStore('kv'); };
      r.onsuccess = function () { done(r.result); };
      r.onerror = function () { done(null); };
    } catch (e) { done(null); }
  }
  function idbGet(k, cb) {
    db(function (d) {
      if (!d) return cb(null);
      try { var r = d.transaction('kv').objectStore('kv').get(k); r.onsuccess = function () { cb(r.result || null); }; r.onerror = function () { cb(null); }; }
      catch (e) { cb(null); }
    });
  }
  function idbPut(k, v) {
    db(function (d) { if (d) try { d.transaction('kv', 'readwrite').objectStore('kv').put(v, k); } catch (e) {} });
  }

  // MARK: - Listas compactadas

  var COMPACT = {
    live: function (o) { return { i: o.stream_id, u: +o.num || 0, n: o.name, p: o.stream_icon || '', c: String(o.category_id), e: o.epg_channel_id || '' }; },
    movie: function (o) { return { i: o.stream_id, n: o.name, p: o.stream_icon || '', c: String(o.category_id), r: o.rating || '', a: +o.added || 0, x: o.container_extension || 'mp4' }; },
    series: function (o) {
      return { i: o.series_id, n: o.name, p: o.cover || '', c: String(o.category_id), r: o.rating || '', a: +o.last_modified || 0,
        y: String(o.releaseDate || o.release_date || '').slice(0, 4), b: (o.backdrop_path && o.backdrop_path[0]) || '' };
    }
  };
  var ACTIONS = { live: ['get_live_streams', 'get_live_categories'], movie: ['get_vod_streams', 'get_vod_categories'], series: ['get_series', 'get_series_categories'] };

  function apiUrl(acc, action) {
    return acc.base + '/player_api.php?username=' + encodeURIComponent(acc.u) + '&password=' + encodeURIComponent(acc.p) + '&action=' + action;
  }

  var mem = {}, waits = {}, index = {};
  // no worker, depois de indexar, a lista inteira sai da memória (a página tem a dela): fica só o índice enxuto
  var LEAN = typeof window === 'undefined';

  // cb(err, {at, items, cats}); o cache vencido ainda serve se a rede falhar
  function list(kind, acc, cb) {
    if (mem[kind]) return cb(null, mem[kind]);
    if (waits[kind]) return waits[kind].push(cb);
    waits[kind] = [cb];
    function done(err, v) {
      if (v) {
        var same = index[kind] && index[kind].at === v.at;
        if (!same) delete index[kind];
        // modo enxuto com índice da mesma versão: quem pediu recebe a lista, mas ela não fica guardada aqui
        if (!(LEAN && same)) mem[kind] = v;
      }
      var q = waits[kind]; delete waits[kind];
      q.forEach(function (f) { f(v ? null : err, v); });
    }
    idbGet('list_' + kind, function (cached) {
      // lista de outro servidor não serve: os ids dos canais/filmes mudam de um painel para outro
      if (cached && acc && cached.src !== acc.base) cached = null;
      if (cached && Date.now() - cached.at < LIST_TTL && Date.now() >= cached.at) return done(null, cached);
      if (!acc) return done(new Error('sem conta'), cached);
      get(apiUrl(acc, ACTIONS[kind][1]), 30000, function (e1, cats) {
        get(apiUrl(acc, ACTIONS[kind][0]), 120000, function (e2, items) {
          if (e2 || !Array.isArray(items)) return done(e2 || new Error('lista vazia'), cached);
          var v;
          // erro aqui dentro (item estranho do painel) responde como erro, em vez de deixar o pedido sem resposta
          try {
            v = {
              at: Date.now(),
              src: acc.base,
              items: items.filter(Boolean).map(COMPACT[kind]),
              cats: (Array.isArray(cats) ? cats : []).filter(Boolean).map(function (c) { return { id: String(c.category_id), name: c.category_name }; })
            };
            // os mais novos primeiro em filmes e séries
            if (kind !== 'live') v.items.sort(function (a, b) { return b.a - a.a; });
          } catch (e) { return done(e, cached); }
          items = null;
          idbPut('list_' + kind, v);
          done(null, v);
        });
      });
    });
  }

  // MARK: - Nomes

  var TAGS = /\b(leg|legendado|dub|dublado|dual|4k|uhd|fhd|hd|sd|hdr|cam|ts|3d|nacional|cinema|ext|extendida|extended)\b/g;
  var ACCENTS = /[̀-ͯ]/g;

  function yearOf(s) {
    var m = /\((19|20)\d\d\)/.exec(s) || /\s((19|20)\d\d)\s*(\b[a-z0-9]{2,3}\b\s*)*$/i.exec(s);
    return m ? m[0].replace(/\D/g, '').slice(0, 4) : '';
  }

  function norm(s) {
    s = String(s || '').toLowerCase();
    if (s.normalize) s = s.normalize('NFD').replace(ACCENTS, '');
    s = s.replace(/['’`]/g, '').replace(/\[[^\]]*\]/g, ' ').replace(/\((19|20)\d\d\)/g, ' ').replace(/&/g, ' e ').replace(TAGS, ' ')
      .replace(/[^a-z0-9]+/g, ' ').trim();
    return s.replace(/\s(19|20)\d\d$/, '').trim();
  }

  // "Duna (2021) LEG" → { t: 'Duna LEG', y: '2021' } para mostrar na grade
  function clean(n) {
    var y = yearOf(n);
    var t = String(n || '').replace(/\((19|20)\d\d\)/, ' ').replace(/\s(19|20)\d\d(?=\s|$)/, ' ').replace(/\s+/g, ' ').trim();
    return { t: t, y: y };
  }

  function posterKey(url) {
    var m = /\/([A-Za-z0-9]{20,})\.(jpg|png|webp)/.exec(String(url || ''));
    return m ? m[1] : '';
  }

  // MARK: - Índice, cruzamento e busca

  // { poster: {arquivo: [itens]}, title: {nome: [itens]}, keys: nomes em ordem, names/ids: nome normalizado e id de cada item }
  // Os itens do índice são enxutos ({i, n, y}): é o que cruzamento e busca usam.
  function indexOf(kind) {
    if (index[kind]) return index[kind];
    var ix = { at: mem[kind].at, poster: {}, title: {}, names: [], ids: [] };
    mem[kind].items.forEach(function (o, k) {
      var lite = { i: o.i, n: o.n, y: o.y };
      var pk = posterKey(o.p);
      if (pk) (ix.poster[pk] = ix.poster[pk] || []).push(lite);
      var t = norm(o.n);
      ix.names[k] = t;
      ix.ids[k] = o.i;
      if (t) (ix.title[t] = ix.title[t] || []).push(lite);
    });
    ix.keys = Object.keys(ix.title).sort();     // para achar começos de nome por busca binária
    if (LEAN) delete mem[kind];      // o próximo pedido da lista lê de novo do IndexedDB, aqui no worker
    return (index[kind] = ix);
  }

  // só o índice (lista do cache/rede, sem guardar a lista inteira no modo enxuto)
  function withIndex(kind, acc, cb) {
    if (index[kind]) return cb(index[kind]);
    list(kind, acc, function (err, v) { cb(v && mem[kind] ? indexOf(kind) : index[kind] || null); });
  }

  function withPrefix(ix, pre) {
    var lo = 0, hi = ix.keys.length, out = [];
    while (lo < hi) { var mid = (lo + hi) >> 1; if (ix.keys[mid] < pre) lo = mid + 1; else hi = mid; }
    for (var i = lo; i < ix.keys.length && ix.keys[i].indexOf(pre) === 0; i++) out = out.concat(ix.title[ix.keys[i]]);
    return out;
  }

  function itemYear(kind, o) { return kind === 'series' && o.y ? o.y : yearOf(o.n); }

  // a melhor versão: ano certo, dublada antes de legendada, comum antes de 4K/cinema
  function best(kind, cands, year) {
    var scored = cands.map(function (o) {
      var y = itemYear(kind, o), s = 0;
      if (year && y) { var d = Math.abs(+y - +year); if (d > 1) return null; s += d ? 1 : 3; }
      if (/\bleg\b|legendado/i.test(o.n)) s -= 2;
      if (/\b4k\b|uhd|\bcine(ma)?\b/i.test(o.n)) s -= 1;
      return { o: o, s: s };
    }).filter(Boolean);
    scored.sort(function (a, b) { return b.s - a.s; });
    return scored[0] ? scored[0].o : null;
  }

  // pick: { kind:'movie'|'tv', title, orig, year, poster } → { kind:'movie'|'series', id, name } | null
  function matchOne(p) {
    var kind = p.kind === 'tv' ? 'series' : 'movie';
    var ix = indexOf(kind);
    var pk = posterKey(p.poster);
    var hit = pk && ix.poster[pk] ? best(kind, ix.poster[pk], p.year) : null;
    var titles = [p.title, p.orig].map(norm).filter(Boolean), i;
    for (i = 0; i < titles.length && !hit; i++) if (ix.title[titles[i]]) hit = best(kind, ix.title[titles[i]], p.year);
    // "Bob Esponja" → "Bob Esponja Calça Quadrada 1999": começo do nome igual, só com o ano exato
    for (i = 0; i < titles.length && !hit && p.year; i++) {
      if (titles[i].length < 6) continue;
      var cands = withPrefix(ix, titles[i] + ' ').filter(function (o) { return itemYear(kind, o) === p.year; });
      hit = best(kind, cands, p.year);
    }
    return hit ? { kind: kind, id: hit.i, name: hit.n } : null;
  }

  // cb(resultados): um por destaque; undefined = a lista daquele tipo não carregou (não mexer no que já havia)
  function match(picks, acc, cb) {
    var left = 2;
    function one() {
      if (--left) return;
      cb(picks.map(function (p) { return index[p.kind === 'tv' ? 'series' : 'movie'] ? matchOne(p) : undefined; }));
    }
    withIndex('movie', acc, one);
    withIndex('series', acc, one);
  }

  // cb(ids) dos itens cujo nome contém a busca (no máximo 300)
  function search(kind, acc, q, cb) {
    withIndex(kind, acc, function (ix) {
      q = norm(q);
      if (!ix || !q) return cb([]);
      var out = [];
      for (var i = 0; i < ix.names.length && out.length < 300; i++) if (ix.names[i].indexOf(q) >= 0) out.push(ix.ids[i]);
      cb(out);
    });
  }

  // MARK: - Detalhes de filme e série
  // Baixados e lidos aqui: a resposta de uma série longa (sinopse, elenco e fotos de centenas de episódios) travava
  // a tela ~0,5 s na TV. Volta só o que a página usa.

  var INFO_KEYS = ['name', 'plot', 'description', 'genre', 'releasedate', 'releaseDate', 'rating', 'backdrop_path', 'cover_big', 'movie_image', 'cover', 'duration'];
  function pick(o, keys) {
    var r = {};
    if (o && typeof o === 'object') keys.forEach(function (k) { if (o[k] != null && o[k] !== '') r[k] = o[k]; });
    return r;
  }
  function slimEp(e) {
    var r = { id: e.id, episode_num: e.episode_num, title: e.title, season: e.season, container_extension: e.container_extension,
      info: pick(e.info, ['movie_image', 'duration_secs', 'duration']) };
    if (e.direct_source) r.direct_source = e.direct_source;
    return r;
  }
  // temporada como lista ou como objeto { "1": ep, ... }; entradas que não são episódio ficam de fora
  function slimEps(list) {
    if (!list || typeof list !== 'object') return [];
    var a = Array.isArray(list) ? list : Object.keys(list).map(function (k) { return list[k]; });
    return a.filter(function (e) { return e && typeof e === 'object'; }).map(slimEp);
  }

  function info(kind, id, acc, cb) {
    var a = kind === 'series' ? ['get_series_info', '&series_id='] : ['get_vod_info', '&vod_id='];
    get(apiUrl(acc, a[0]) + a[1] + encodeURIComponent(id), 30000, function (err, r) {
      if (err || !r) return cb(err || new Error('sem detalhes'));
      var out;
      // resposta fora do formato não pode estourar aqui: no worker, um erro solto derruba o motor inteiro (fallback)
      try {
        out = { info: pick(r.info, INFO_KEYS) };
        if (r.movie_data) out.movie_data = pick(r.movie_data, ['name', 'container_extension']);
        var eps = r.episodes;
        if (Array.isArray(eps)) out.episodes = eps.map(function (l) { return slimEps(l); });
        else if (eps && typeof eps === 'object') { out.episodes = {}; Object.keys(eps).forEach(function (s) { out.episodes[s] = slimEps(eps[s]); }); }
      } catch (e) { return cb(e); }
      cb(null, out);
    });
  }

  // MARK: - Nome de canal → chaves (para casar com o guia de fora e com as logos do pacote)
  // "Globo RBS TV Porto Alegre FHD²" → GLOBO RBS PORTO ALEGRE; as chaves são as palavras coladas, da mais longa
  // para a mais curta. solto (logos): vale qualquer começo do nome. Guia: só a rede nacional de uma afiliada
  // (a grade da Globo serve à RBS; a do SporTV não serve ao SporTV 4).
  var TIRA = /^(FHD|UHD|HD|SD|4K|H265|HEVC|ALT|BKP|FPS|LEG|DUB|BR|BRASIL|BRAZIL|TV|CHANNEL|CANAL|ABERTA)$/;
  var REDES = { GLOBO: 1, SBT: 1, RECORD: 1, BAND: 1, REDETV: 1 };
  var NAO_REDE = /^(NEWS|NOVELAS|HUMOR|TVZYN|SPORTS|PLAY|KIDS)$/;
  // logo pela primeira palavra só para marca conhecida ("Series The Flash" não vira o canal "Series")
  var MARCAS = /^(GLOBO|SBT|RECORD|BAND|REDETV|DISCOVERY|DISNEY|ESPN|SPORTV|HBO|TELECINE|PREMIERE|NBA|NFL|PARAMOUNT|CNN|FOX|TNT|WARNER|UNIVERSAL|NICKELODEON|CARTOON|CARTOONITO|GLOOB|COMBATE|MEGAPIX|AXN|SONY|HISTORY|AMC|TLC|MULTISHOW|GNT|VIVA|NBC|CBS|ABC)$/;
  function canal(n) {
    n = String(n || '');
    try { n = n.normalize('NFD'); } catch (e) {}
    n = n.replace(/[̀-ͯ]/g, '').toUpperCase().replace(/&AMP;/g, '&').replace(/^SAO PAULO\/SP\s+/, '')
      .replace(/\[[^\]]*\]|\([^)]*\)/g, ' ').replace(/INTERNACIONAL/g, 'INTERNATIONAL').replace(/\bREDE ?TV\b/g, 'REDETV').replace(/&/g, '');
    return n.split(/[^A-Z0-9]+/).filter(function (w) { return w && !TIRA.test(w); });
  }
  function chaves(n, solto) {
    var w = canal(n), out = [];
    if (!w.length) return out;
    out.push(w.join(''));
    if (w.length > 1 && w[w.length - 1] === '1') out.push(w.slice(0, -1).join(''));
    if (solto) {
      for (var i = w.length - 1; i >= 1; i--) {
        var k = w.slice(0, i).join('');
        if (k.length >= 3 && (i > 1 || MARCAS.test(w[0]))) out.push(k);
      }
    }
    else if (w.length > 1 && REDES[w[0]] && !NAO_REDE.test(w[1])) out.push(w[0]);
    return out;
  }

  // MARK: - Guia de fora (epg.pw, canais do Brasil): para o canal que o painel deixa sem grade
  var XEPG_URL = 'https://epg.pw/xmltv/epg_BR.xml', XEPG_TTL = 6 * 3600000;
  // o epg.pw grava a hora de Xangai (UTC+8) marcada como +0000: JN às 20:30 sai como 07:30 do dia seguinte
  // (conferido em 06/12/2026; ?timezone= não muda nada). O desvio é medido a cada download: a hora em que o
  // arquivo diz ter sido gerado (<tv date>) menos o Last-Modified real do servidor, em horas cheias. Se um dia
  // eles corrigirem o fuso, a conta dá 0 sozinha. Sem Last-Modified, fica o desvio de hoje.
  var XEPG_DESVIO_PADRAO = 8 * 3600;
  function xepgDesvio(x, lastMod) {
    var gerado = /<tv[^>]*\bdate="([^"]*)"/.exec(x.slice(0, 600)), real = Date.parse(lastMod || '');
    if (!gerado || !xtime(gerado[1]) || isNaN(real)) return XEPG_DESVIO_PADRAO;
    var h = Math.round((xtime(gerado[1]) - real / 1000) / 3600);
    return h >= -12 && h <= 14 ? h * 3600 : XEPG_DESVIO_PADRAO;
  }
  var xepg = null, xepgWait = null, xepgFalhou = 0;
  function xmlTxt(s) { return s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&'); }
  function xtime(s) {      // 20261206000000 +0000 → segundos
    var m = /^(\d{4})(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)\s*([+-])(\d\d)(\d\d)/.exec(s);
    if (!m) return 0;
    return Date.UTC(+m[1], m[2] - 1, +m[3], +m[4], +m[5], +m[6]) / 1000 - (m[8] * 3600 + m[9] * 60) * (m[7] === '+' ? 1 : -1);
  }
  function parseXepg(x, desvio) {
    var nomes = {}, progs = {}, map = {}, m, now = Date.now() / 1000;
    var reC = /<channel id="([^"]*)">[\s\S]*?<display-name[^>]*>([^<]*)</g;
    while ((m = reC.exec(x))) nomes[m[1]] = xmlTxt(m[2]);
    var reP = /<programme ([^>]*)>([\s\S]*?)<\/programme>/g;
    while ((m = reP.exec(x))) {
      var ch = /channel="([^"]*)"/.exec(m[1]), st = /start="([^"]*)"/.exec(m[1]), sp = /stop="([^"]*)"/.exec(m[1]);
      if (!ch || !st || !sp) continue;
      var stop = xtime(sp[1]) - desvio;
      if (stop <= now) continue;
      var ti = /<title[^>]*>([\s\S]*?)<\/title>/.exec(m[2]), de = /<desc[^>]*>([\s\S]*?)<\/desc>/.exec(m[2]);
      (progs[ch[1]] = progs[ch[1]] || []).push({ title: ti ? xmlTxt(ti[1]) : '', desc: de ? xmlTxt(de[1]).slice(0, 400) : '', start: xtime(st[1]) - desvio, stop: stop });
    }
    Object.keys(progs).forEach(function (id) {
      var k = canal(nomes[id]).join('');
      if (k && (!map[k] || map[k].length < progs[id].length)) map[k] = progs[id].sort(function (a, b) { return a.start - b.start; });
    });
    return map;
  }
  function loadXepg(cb) {
    if (xepg && Date.now() - xepg.at < XEPG_TTL) return cb(xepg.map);
    if (xepgWait) return xepgWait.push(cb);
    xepgWait = [cb];
    function done(v) { if (v) xepg = v; var q = xepgWait; xepgWait = null; q.forEach(function (f) { f(xepg ? xepg.map : null); }); }
    idbGet('xepg', function (c) {
      if (c && Date.now() - c.at < XEPG_TTL && Date.now() >= c.at) return done(c);
      if (Date.now() - xepgFalhou < 10 * 60000) return done(c);      // falhou há pouco: não tenta a cada canal
      var x = new XMLHttpRequest();
      x.open('GET', XEPG_URL, true);
      x.timeout = 60000;
      x.onload = function () {
        var v = null;
        if (x.status === 200) {
          try {
            var d = xepgDesvio(x.responseText, x.getResponseHeader('Last-Modified'));
            v = { at: Date.now(), desvio: d, map: parseXepg(x.responseText, d) };
            idbPut('xepg', v);
          } catch (e) { v = null; }
        }
        if (!v) xepgFalhou = Date.now();
        done(v || c);      // sem guia novo, o velho ainda serve (o que já passou sai no filtro)
      };
      x.onerror = x.ontimeout = function () { xepgFalhou = Date.now(); done(c); };
      x.send();
    });
  }
  function xepgFor(nome, cb) {
    loadXepg(function (map) {
      if (!map) return cb(new Error('sem guia'));
      var ks = chaves(nome, false), now = Date.now() / 1000;
      for (var i = 0; i < ks.length; i++) {
        if (map[ks[i]]) return cb(null, map[ks[i]].filter(function (e) { return e.stop > now; }).slice(0, 5));
      }
      cb(null, []);
    });
  }

  function reset() { mem = {}; index = {}; ['live', 'movie', 'series'].forEach(function (k) { idbPut('list_' + k, null); }); }

  // Um pedido do motor: { op, kind, acc, picks, q, sid } → cb(err, v). Igual no worker e na página.
  function handle(m, cb) {
    try {
      if (m.op === 'list') list(m.kind, m.acc, cb);
      else if (m.op === 'match') match(m.picks, m.acc, function (r) { cb(null, r); });
      else if (m.op === 'search') search(m.kind, m.acc, m.q, function (r) { cb(null, r); });
      else if (m.op === 'info') info(m.kind, m.sid, m.acc, cb);      // sid: 'id' é o número do pedido ao worker
      else if (m.op === 'reset') { reset(); cb(null, true); }
      else if (m.op === 'xepg') xepgFor(m.nome, cb);
    } catch (e) { cb(e); }
  }

  G.IPTVCore = { handle: handle, req: req, clean: clean, norm: norm, chaves: chaves };
})(typeof window !== 'undefined' ? window : self);
