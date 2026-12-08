// IPTV — a parte da página: login no Fun Play pelo MAC, detalhes, guia, endereços de vídeo e progresso.
//  - register_device (MAC da TV) devolve a playlist; dela saem servidor, usuário e senha do Xtream;
//  - listas, cruzamento com o TMDB e busca ficam no Web Worker (iptv-worker.js + iptv-core.js), para não travar a tela.
(function () {
  'use strict';

  var CFG = window.CONFIG || {};
  // linha de emergência: usada quando a conta do MAC não entrega playlist (ver ferramentas/FUNPLAY.md)
  var SPOOF_LINE = CFG.funplay_spoof_playlist === undefined
    ? 'http://mypersonaldns.top/get.php?username=828120693&password=x812G4656t&type=m3u_plus&output=ts'
    : CFG.funplay_spoof_playlist;
  var MAC = String(CFG.funplay_mac || 'f0:86:20:ea:76:fc').toLowerCase();
  var DIRETO = parsePlaylist(CFG.funplay_playlist || '');      // linha fixa: dispensa o Fun Play
  var HOSTS = ['https://api.funplays.app', 'https://api.funplays.vip', 'https://api.funplays.org'];
  var LOGIN_TTL = 24 * 3600000;

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }

  // MAC guardado: o do aparelho. Quando a conta dele não devolve playlist (vencida), passa a valer
  // um MAC forjado, também guardado — o servidor cria um teste de 7 dias e a linha é colada nele.
  var dev = store('iptvMac');
  if (dev) MAC = String(dev).toLowerCase();

  // MAC de TV LG de verdade: OUI de fabricante (sem o bit 0x02, que denuncia MAC sorteado)
  var OUI = ['2c:54:cf', '5c:70:a3', 'c8:02:10', 'e8:5b:5b', 'f0:86:20', '88:36:6c', 'a8:16:b2'];
  var WEBOS = ['3.4.0', '4.9.0', '5.6.2', '6.3.1', '22', '23'];

  function macNovo() {
    var b = OUI[(Math.random() * OUI.length) | 0].split(':'), h;
    for (var i = 0; i < 3; i++) { h = (Math.random() * 256) | 0; b.push((h < 16 ? '0' : '') + h.toString(16)); }
    return b.join(':');
  }

  // o app oficial manda a versão do webOS, não a palavra "smart"
  function ficha(mac) {
    return { mac: mac, model: 'webos', os_version: WEBOS[(Math.random() * WEBOS.length) | 0], app_version: '1.1.0' };
  }

  var req = window.IPTVCore.req;

  // MARK: - Conta (Fun Play → Xtream)

  var acc = store('iptvAcc');      // { base, u, p, at, exp }

  // linha do config trocada: a conta guardada é da linha antiga — descarta para não seguir usando ela por 24 h
  if (store('iptvLinha') !== (CFG.funplay_playlist || '')) {
    acc = null;
    try { localStorage.removeItem('iptvAcc'); localStorage.removeItem('iptvSpoofAt'); localStorage.removeItem('iptvSpoofOk'); } catch (e) {}
    store('iptvLinha', CFG.funplay_playlist || '');
  }

  // quando vale tentar a troca de identidade: nunca tentou; ou então só depois de 24 h. Duas exceções
  // para tentar na hora: o cadastro anterior falhou (spoofOk não gravado) e o aparelho está SEM conta — o
  // launcher chegou a ser zerado e a reserva sumiu junto.
  function podeSpoof() {
    if (!SPOOF_LINE) return false;
    var at = store('iptvSpoofAt');
    if (!at) return true;
    if (Date.now() - at > LOGIN_TTL) return true;
    return !store('iptvSpoofOk') || !acc;
  }

  // o Fun Play devolveu playlist mas o painel disse que a linha não vale (ou não devolveu playlist):
  // cadastra um MAC forjado — o servidor dá teste de 7 dias — e cola a linha SPOOF_LINE nele.
  // A conta antiga fica guardada como reserva: se o Fun Play não aceitar, é com ela que o app segue.
  var SEM_CONTA = new Error('Sem conta no Fun Play');
  function spoof(cb, velho, velhoMeta) {
    if (!podeSpoof()) return cb(acc ? null : SEM_CONTA, acc, null, true);
    store('iptvSpoofAt', Date.now());
    var mac = macNovo(), i = 0;
    function tentar() {
      if (i >= HOSTS.length) return cb(acc ? null : SEM_CONTA, acc, null, true);
      var host = HOSTS[i++];
      req('POST', host + '/api/register_device', ficha(mac),
        { 'Content-Type': 'application/json' }, 20000, function (err, r) {
          var m = r && r.message;
          if (err || !m || m.error || !m.token) return tentar();
          req('POST', host + '/api/playlist', { name: 'linha', mac: mac, url: SPOOF_LINE }, { 'Content-Type': 'application/json', Authorization: m.token }, 20000, function (e2, up) {
            if (e2 || !up || up.error) return cb(acc ? null : SEM_CONTA, acc, null, true);
            dev = mac;
            MAC = mac;
            store('iptvMac', mac);
            store('iptvSpoofOk', 1);
            req('GET', host + '/api/playlist', null, { Authorization: m.token }, 20000, function (e3, r3) {
              var l = r3 && (Array.isArray(r3.message) ? r3.message : (r3.message && r3.message.playlists) || r3.playlists);
              var a = pickPlaylist(l);
              if (!a) return cb(acc ? null : SEM_CONTA, acc, null, true);
              // confere se a linha nova vale de fato (o register pode aceitar e o painel negar). Vencida
              // também é adotada: a identidade forjada já é a nova, e o painel pode ser renovado depois.
              verificar(a, function (ruim) {
                cb(null, a, m, !!ruim);
              });
            });
          });
        });
    }
    tentar();
  }

  function parsePlaylist(url) {
    var m = /^(https?:\/\/[^\/?#]+)(\/[^?#]*)?\?(.*)$/.exec(String(url || ''));
    if (!m) return null;
    var q = {};
    m[3].split('&').forEach(function (kv) { var i = kv.indexOf('='); if (i > 0) q[kv.slice(0, i)] = decodeURIComponent(kv.slice(i + 1)); });
    return q.username && q.password ? { base: m[1], u: q.username, p: q.password } : null;
  }

  function pickPlaylist(list) {
    list = list || [];
    var sel = list.filter(function (p) { return p.is_selected; })[0] || list[0];
    return sel ? parsePlaylist(sel.url || sel.playlist_url || sel.link) : null;
  }

  function register(i, cb) {
    if (i >= HOSTS.length) return cb(new Error('Fun Play não respondeu'));
    var body = ficha(MAC);
    req('POST', HOSTS[i] + '/api/register_device', body, { 'Content-Type': 'application/json' }, 20000, function (err, r) {
      if (err || !r || r.error || !r.message) return register(i + 1, cb);
      var m = r.message, a = pickPlaylist(m.playlists);
      if (a) return cb(null, a, m);
      // sem playlist na resposta: pergunta pela lista com o token
      req('GET', HOSTS[i] + '/api/playlist', null, { Authorization: m.token }, 20000, function (e2, r2) {
        var l = r2 && (Array.isArray(r2.message) ? r2.message : (r2.message && r2.message.playlists) || r2.playlists);
        a = pickPlaylist(l);
        cb(a ? null : new Error('Nenhuma playlist no Fun Play'), a, m);
      });
    });
  }

  // a conta pode vir "com playlist" e a linha já estar vencida (o painel só diz na hora de usar):
  // pergunta ao painel se o usuário vale. Sem rede, não condena.
  function verificar(a, cb) {
    var url = a.base + '/player_api.php?username=' + encodeURIComponent(a.u) + '&password=' + encodeURIComponent(a.p);
    req('GET', url, null, null, 15000, function (err, r) {
      if (err || !r) return cb(false);
      var st = r.user_info && String(r.user_info.status || '');
      cb(!!r.error || (st && !/active/i.test(st)));
    });
  }

  function guardar(a, m) {
    var exp = m && m.device && m.device.activation_expired;
    acc = { base: a.base, u: a.u, p: a.p, at: Date.now(), exp: exp || null };
    store('iptvAcc', acc);
  }

  var loginWait = null;
  function login(cb) {
    if (loginWait) return loginWait.push(cb);
    loginWait = [cb];
    // conta recente: segue com ela, mas confere antes — a linha pode ter vencido no meio do dia
    if (acc && Date.now() - acc.at < LOGIN_TTL && Date.now() >= acc.at) {
      var pronta = acc;
      return verificar(pronta, function (vencida) {
        if (!vencida) { var q = loginWait; loginWait = null; return q.forEach(function (f) { f(null, pronta); }); }
        lojinha(pronta);      // vencida: cai no fluxo normal de troca de identidade
      });
    }
    lojinha(acc);
  }

  // fluxo de login propriamente dito (sem a conta em cache); a fila de espera já está montada
  function lojinha(cache) {
    // a antiga vai como reserva: fica guardada mesmo se o spoof falhar, para o app não parar de tocar
    var velho = cache, velhoMeta = cache && { device: { activation_expired: cache.exp } };
    function fim(erro, nova, meta, congelar) {
      if (nova) guardar(nova, meta);
      // congelar: linha vencida e sem cadastro novo — nova tentativa só na próxima abertura, não a cada 24 h
      if (congelar) store('iptvAcc', acc);
      var q = loginWait; loginWait = null;
      q.forEach(function (f) { f(acc ? null : erro, acc); });
    }
    // linha fixa no config: confere e, se tiver vencido, deixa o cadastro forjado tentar salvar
    if (DIRETO) {
      return verificar(DIRETO, function (vencida) {
        if (!vencida) return fim(null, DIRETO, null);
        spoof(fim, DIRETO, null);
      });
    }
    register(0, function (err, a, m) {
      if (!a) return spoof(fim, velho, velhoMeta);
      verificar(a, function (vencida) {
        if (!vencida) return fim(null, a, m, false);
        // linha vencida: tenta a troca de identidade (ver spoof); se não rolar, fica com esta
        spoof(fim, a, m);
      });
    });
  }

  function api(action, extra, timeout, cb) {
    login(function (err, a) {
      if (err) return cb(err);
      var url = a.base + '/player_api.php?username=' + encodeURIComponent(a.u) + '&password=' + encodeURIComponent(a.p) +
        '&action=' + action + (extra || '');
      req('GET', url, null, null, timeout || 20000, cb);
    });
  }

  // pôster do TMDB no tamanho certo (a playlist manda w600)
  function small(url, size) {
    return String(url || '').replace(/\/t\/p\/[^\/]+\//, '/t/p/' + (size || 'w342') + '/');
  }

  // MARK: - Motor de dados: no Web Worker; se a TV não abrir o worker, o mesmo motor roda aqui

  var worker = null, ready = false, queue = [], calls = {}, seq = 0;

  function local(m, cb) { window.IPTVCore.handle(m, cb); }

  function fallback() {
    if (worker) try { worker.terminate(); } catch (e) {}
    worker = null;
    var q = queue; queue = [];
    Object.keys(calls).forEach(function (id) { var c = calls[id]; delete calls[id]; local(c.m, c.cb); });
    q.forEach(function (c) { local(c.m, c.cb); });
  }

  try {
    worker = new Worker('iptv-worker.js');
    worker.onmessage = function (e) {
      var d = e.data;
      if (d.ready) { ready = true; var q = queue; queue = []; q.forEach(function (c) { send(c.m, c.cb); }); return; }
      var c = calls[d.id];
      if (!c) return;
      delete calls[d.id];
      c.cb(d.ok ? null : new Error(d.err), d.v);
    };
    worker.onerror = function () { fallback(); };
    setTimeout(function () { if (!ready) fallback(); }, 5000);      // worker que nunca respondeu
  } catch (e) { worker = null; }

  function send(m, cb) {
    if (!worker) return local(m, cb);
    if (!ready) return queue.push({ m: m, cb: cb });
    m.id = ++seq;
    calls[m.id] = { m: m, cb: cb };
    worker.postMessage(m);
  }

  // o motor precisa da conta só para baixar: com uma conta guardada (mesmo antiga) vai direto, e o login renova por trás;
  // sem conta nenhuma, espera o login
  function engine(m, cb) {
    if (acc) { m.acc = acc; send(m, cb); login(function () {}); return; }
    login(function (err, a) { m.acc = a || null; send(m, cb); });
  }

  var mem = {}, waits = {};
  // cb(err, {items, cats, byId}) — a página só recebe a lista inteira quando o menu precisa dela
  function list(kind, cb) {
    if (mem[kind]) return cb(null, mem[kind]);
    if (waits[kind]) return waits[kind].push(cb);
    waits[kind] = [cb];
    function done(err, v) {
      if (v) mem[kind] = v;
      var q = waits[kind]; delete waits[kind];
      q.forEach(function (f) { f(v ? null : err, v); });
    }
    engine({ op: 'list', kind: kind }, function (err, v) {
      if (!v) return done(err);
      if (v.chunks) return unpack(v, done);
      index(v, v.items);
      done(null, v);
    });
  }

  // índice por id e grupos por categoria, montados junto com a leitura
  function index(v, items) {
    v.byId = v.byId || {};
    v.groups = v.groups || {};
    for (var i = 0; i < items.length; i++) {
      var o = items[i];
      v.byId[o.i] = o;
      (v.groups[o.c] = v.groups[o.c] || []).push(o);
    }
  }

  // um pedaço por quadro: a tela continua a 60 fps (o spinner gira) enquanto a lista entra
  function unpack(v, cb) {
    var out = { at: v.at, cats: v.cats, items: [], byId: {}, groups: {} }, k = 0;
    if (!v.chunks.length) return cb(null, out);
    (function step() {
      try {
        var part = JSON.parse(v.chunks[k++]);
        for (var i = 0; i < part.length; i++) out.items.push(part[i]);
        index(out, part);
      } catch (e) { return cb(e); }
      if (k < v.chunks.length) requestAnimationFrame(step);
      else cb(null, out);
    })();
  }

  // Marca p.iptv em cada destaque. Tipo cuja lista não carregou (sem rede, Fun Play fora) não mexe no que já havia.
  function matchAll(picks, cb) {
    var slim = picks.map(function (p) { return { kind: p.kind, title: p.title, orig: p.orig, year: p.year, poster: p.poster }; });
    engine({ op: 'match', picks: slim }, function (err, r) {
      if (!err && r) picks.forEach(function (p, i) { if (r[i] !== undefined) p.iptv = r[i]; });
      cb();
    });
  }

  function search(kind, q, cb) { engine({ op: 'search', kind: kind, q: q }, function (err, ids) { cb(ids || []); }); }

  // MARK: - Detalhes, guia e endereços

  var infoCache = {}, infoWaits = {};
  function info(kind, id, cb) {
    var k = kind + id;
    if (infoCache[k]) return cb(null, infoCache[k]);
    if (infoWaits[k]) return infoWaits[k].push(cb);      // reabrir antes de chegar não baixa de novo
    infoWaits[k] = [cb];
    function done(err, r) {
      if (!err && r) infoCache[k] = r;
      var q = infoWaits[k]; delete infoWaits[k];
      q.forEach(function (f) { f(err, r); });
    }
    login(function (err, a) {      // como api(): espera a conta valer; o worker baixa e lê sem travar a tela
      if (err) return done(err);
      send({ op: 'info', kind: kind, sid: id, acc: a }, done);
    });
  }

  function b64(s) {
    try { return decodeURIComponent(escape(atob(s || ''))); } catch (e) { return s || ''; }
  }

  // agora e os próximos da grade de um canal: [{title, start, stop}]
  var epgCache = {};
  // nome: com ele, o canal que o painel deixa sem grade ainda tenta o guia de fora (epg.pw), casado pelo nome
  function epg(id, cb, nome) {
    var c = epgCache[id];
    if (c && Date.now() - c.at < 10 * 60000) return cb(null, c.list);
    api('get_simple_data_table', '&stream_id=' + id, 15000, function (err, r) {
      var now = Date.now() / 1000;
      var out = (r && r.epg_listings || []).map(function (e) {
        return { title: b64(e.title), desc: b64(e.description), start: +e.start_timestamp, stop: +e.stop_timestamp };
      }).filter(function (e) { return e.stop > now; }).sort(function (a, b) { return a.start - b.start; }).slice(0, 5);
      if (out.length || !nome) {
        if (out.length || !err) epgCache[id] = { at: Date.now(), list: out };
        return out.length || !err ? cb(null, out) : cb(err);
      }
      send({ op: 'xepg', nome: nome }, function (e2, list) {
        if (e2 && err) return cb(err);
        epgCache[id] = { at: Date.now(), list: list || [] };
        cb(null, list || []);
      });
    });
  }

  // logo guardada no pacote (logos/index.js, gerado por ferramentas/gerar-logos.js) para o canal cuja logo
  // do servidor não existe ou não abre
  function logo(nome) {
    var t = window.CANAIS_LOGOS;
    if (!t || !nome) return '';
    var ks = window.IPTVCore.chaves(nome, true);
    for (var i = 0; i < ks.length; i++) if (t[ks[i]]) return t[ks[i]];
    return '';
  }

  function base(kind) {
    return acc.base + '/' + kind + '/' + encodeURIComponent(acc.u) + '/' + encodeURIComponent(acc.p) + '/';
  }
  var LIVE_FMT = CFG.iptv_live_format === 'ts' ? 'ts' : 'm3u8';
  var url = {
    live: function (id, fmt) { return base('live') + id + '.' + (fmt || LIVE_FMT); },
    movie: function (id, ext) { return base('movie') + id + '.' + (ext || 'mp4'); },
    episode: function (ep) { return ep.direct_source || base('series') + ep.id + '.' + (ep.container_extension || 'mp4'); }
  };

  // MARK: - Progresso e histórico (localStorage, poucos itens)

  var prog = store('iptvProg') || {};
  var hist = store('iptvHist') || [];
  var seen = store('iptvSeen') || {};      // vistos até o fim (key → quando)
  var progTimer = null;

  function persist() {
    clearTimeout(progTimer);
    progTimer = setTimeout(function () { store('iptvProg', prog); store('iptvHist', hist); }, 500);
  }

  // cota por tipo: trocar de canal não empurra filmes e séries para fora do histórico
  function remember(entry) {
    hist = hist.filter(function (h) { return !(h.kind === entry.kind && String(h.id) === String(entry.id)); });
    entry.at = Date.now();
    hist.unshift(entry);
    var n = {};
    hist = hist.filter(function (h) { n[h.kind] = (n[h.kind] || 0) + 1; return n[h.kind] <= (h.kind === 'live' ? 20 : 40); });
  }

  // só episódios; grava na hora (muda uma vez por episódio, não a cada save)
  // a memória sempre tem a hora nova (menu compara com quando o episódio foi aberto); o disco só grava
  // na primeira vez ou depois de 10 min — no último minuto do vídeo isto roda a cada save
  function markSeen(key) {
    var was = seen[key];
    seen[key] = Date.now();
    if (was && seen[key] - was < 600000) return;
    var sk = Object.keys(seen);
    if (sk.length > 3000) sk.sort(function (a, b) { return seen[a] - seen[b]; }).slice(0, sk.length - 3000).forEach(function (k) { delete seen[k]; });
    store('iptvSeen', seen);
  }

  function saveProgress(key, t, d, entry) {
    if (!key || !d || !isFinite(d)) return;
    if (t > d - 60 || t < 20) delete prog[key];       // terminou ou mal começou
    else prog[key] = { t: Math.floor(t), d: Math.floor(d), at: Date.now() };
    if (key.charAt(0) === 'e' && d > 120 && t > d - 60) markSeen(key);
    var keys = Object.keys(prog);
    if (keys.length > 200) keys.sort(function (a, b) { return prog[a].at - prog[b].at; }).slice(0, keys.length - 200).forEach(function (k) { delete prog[k]; });
    if (entry) remember(entry);
    persist();
  }

  // tira do "Continuar" (amarelo no menu); o filme perde também o ponto onde parou
  function forget(kind, id) {
    hist = hist.filter(function (h) { return !(h.kind === kind && String(h.id) === String(id)); });
    if (kind === 'movie') delete prog['m' + id];
    persist();
  }

  // MARK: - Favoritos (kind → ids, o mais recente primeiro)

  var favs = store('iptvFav') || {};

  function isFav(kind, id) { return (favs[kind] || []).indexOf(String(id)) >= 0; }
  function toggleFav(kind, id) {
    var l = favs[kind] || [], i = l.indexOf(String(id));
    if (i >= 0) l.splice(i, 1); else l.unshift(String(id));
    favs[kind] = l;
    store('iptvFav', favs);
    return i < 0;
  }

  // MARK: - Fixados no início (nome e arte guardados: o bloco aparece antes de a playlist carregar)

  var pins = store('iptvPins') || [];

  function isPinned(kind, id) { return pins.some(function (p) { return p.kind === kind && String(p.id) === String(id); }); }
  function togglePin(p) {
    var on = !isPinned(p.kind, p.id);
    if (on) pins.push({ kind: p.kind, id: String(p.id), name: p.name, img: p.img, poster: p.poster });
    else pins = pins.filter(function (x) { return !(x.kind === p.kind && String(x.id) === String(p.id)); });
    store('iptvPins', pins);
    return on;
  }

  window.IPTV = {
    login: login,
    account: function () { return acc; },
    list: list,
    info: info,
    epg: epg,
    logo: logo,
    url: url,
    small: small,
    clean: function (n) { return window.IPTVCore.clean(n); },
    norm: function (n) { return window.IPTVCore.norm(n); },
    matchAll: matchAll,
    search: search,
    progress: function (key) { return prog[key] || null; },
    seen: function (key) { return seen[key] || 0; },     // quando foi visto até o fim (0: nunca)
    saveProgress: saveProgress,
    history: function () { return hist; },
    touch: function (entry) { remember(entry); persist(); },     // canal assistido (sem progresso)
    forget: forget,
    favs: function (kind) { return favs[kind] || []; },
    isFav: isFav,
    toggleFav: toggleFav,
    pins: function () { return pins; },
    isPinned: isPinned,
    togglePin: togglePin,
    // depuração: IPTV.reset() apaga conta e listas guardadas; IPTV.reset('tudo') esquece também o MAC forjado
    engine: function () { return worker ? 'worker' : 'página'; },     // depuração
    reset: function (tudo) {
      acc = null; store('iptvAcc', null); mem = {}; infoCache = {};
      if (tudo) { store('iptvMac', null); store('iptvSpoofAt', null); }
      send({ op: 'reset' }, function () {});
    }
  };
})();
