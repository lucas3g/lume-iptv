// Serviços da própria TV usados pelo timer para dormir e pelos lembretes:
//  - scheduleLaunch(): com.webos.service.activitymanager (grupo "activities") abre o Início numa hora marcada, mesmo
//    com ele fechado ou outro app na frente. A hora vai em horário LOCAL com local:true (em UTC ela é lida como local
//    e dispara 3 h depois — medido no aparelho). Um createToast agendado só dispara com o Início na frente, por isso
//    o agendamento sempre abre o app, e o app decide (appinfo handlesRelaunch: reaberto, ele não vem para a frente
//    sozinho; activate() traz). O agendamento continua registrado depois de tocar: quem recebe cancela.
//  - toast(): aviso do sistema com o ícone do Início, por cima de qualquer app; onclick abre o app com params.
//  - ssap(): a mesma API de rede local do tv.js, por ws://127.0.0.1:3000. Desligar a TV pelo Luna é negado ao app
//    (tv.management é privado), mas o SSAP local aceita: o registro vindo da própria TV não pede confirmação.
(function () {
  'use strict';

  var SELF = 'com.lucas.inicio';

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }

  var keep = [];      // a ponte some com o coletor de lixo antes da resposta se ninguém guardar
  function luna(uri, params, cb) {
    try {
      var bridge = new PalmServiceBridge();
      keep.push(bridge);
      bridge.onservicecallback = function (msg) {
        var i = keep.indexOf(bridge);
        if (i >= 0) keep.splice(i, 1);
        if (cb) { var r; try { r = JSON.parse(msg); } catch (e) { r = { returnValue: false }; } cb(r); }
      };
      bridge.call(uri, JSON.stringify(params || {}));
    } catch (e) { if (cb) cb({ returnValue: false, errorText: String(e) }); }
  }

  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function localStamp(ms) {
    var d = new Date(ms);
    return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds());
  }

  // nome único: agendar de novo com o mesmo nome substitui o anterior
  function schedule(name, at, method, params, cb) {
    luna('luna://com.webos.service.activitymanager/create', {
      start: true, replace: true,
      activity: {
        name: SELF + '.' + name, description: name, type: { foreground: true },
        schedule: { start: localStamp(Math.max(at, Date.now() + 3000)), local: true },
        callback: { method: method, params: params }
      }
    }, function (r) { if (cb) cb(r.returnValue ? r.activityId : null); });
  }

  // abre o Início na hora marcada com estes params (chegam em webOSRelaunch ou em PalmSystem.launchParams)
  function scheduleLaunch(name, at, params, cb) {
    schedule(name, at, 'luna://com.webos.applicationManager/launch', { id: SELF, params: params }, cb);
  }

  function toast(message, params) {
    luna('luna://com.webos.notification/createToast', { message: message, sourceId: SELF, onclick: { appId: SELF, params: params } });
  }

  function cancel(id) {
    if (id) luna('luna://com.webos.service.activitymanager/cancel', { activityId: id });
  }

  // MARK: - SSAP local

  // manifesto assinado do app de controle da LG (o mesmo do lgtv2, que o tv.js usa)
  var PAIRING = {"forcePairing":false,"pairingType":"PROMPT","manifest":{"manifestVersion":1,"appVersion":"1.1","signed":{"created":"20140509","appId":"com.lge.test","vendorId":"com.lge","localizedAppNames":{"":"LG Remote App","ko-KR":"리모컨 앱","zxx-XX":"ЛГ Rэмotэ AПП"},"localizedVendorNames":{"":"LG Electronics"},"permissions":["TEST_SECURE","CONTROL_INPUT_TEXT","CONTROL_MOUSE_AND_KEYBOARD","READ_INSTALLED_APPS","READ_LGE_SDX","READ_NOTIFICATIONS","SEARCH","WRITE_SETTINGS","WRITE_NOTIFICATION_ALERT","CONTROL_POWER","READ_CURRENT_CHANNEL","READ_RUNNING_APPS","READ_UPDATE_INFO","UPDATE_FROM_REMOTE_APP","READ_LGE_TV_INPUT_EVENTS","READ_TV_CURRENT_TIME"],"serial":"2f930e2d2cfe083771f68e4fe7bb07"},"permissions":["LAUNCH","LAUNCH_WEBAPP","APP_TO_APP","CLOSE","TEST_OPEN","TEST_PROTECTED","CONTROL_AUDIO","CONTROL_DISPLAY","CONTROL_INPUT_JOYSTICK","CONTROL_INPUT_MEDIA_RECORDING","CONTROL_INPUT_MEDIA_PLAYBACK","CONTROL_INPUT_TV","CONTROL_POWER","READ_APP_STATUS","READ_CURRENT_CHANNEL","READ_INPUT_DEVICE_LIST","READ_NETWORK_STATE","READ_RUNNING_APPS","READ_TV_CHANNEL_LIST","WRITE_NOTIFICATION_TOAST","READ_POWER_STATE","READ_COUNTRY_INFO","READ_SETTINGS","CONTROL_TV_SCREEN","CONTROL_TV_STANBY","CONTROL_FAVORITE_GROUP","CONTROL_USER_INFO","CHECK_BLUETOOTH_DEVICE","CONTROL_BLUETOOTH","CONTROL_TIMER_INFO","STB_INTERNAL_CONNECTION","CONTROL_RECORDING","READ_RECORDING_STATE","WRITE_RECORDING_LIST","READ_RECORDING_LIST","READ_RECORDING_SCHEDULE","WRITE_RECORDING_SCHEDULE","READ_STORAGE_DEVICE_LIST","READ_TV_PROGRAM_INFO","CONTROL_BOX_CHANNEL","READ_TV_ACR_AUTH_TOKEN","READ_TV_CONTENT_STATE","READ_TV_CURRENT_TIME","ADD_LAUNCHER_CHANNEL","SET_CHANNEL_SKIP","RELEASE_CHANNEL_SKIP","CONTROL_CHANNEL_BLOCK","DELETE_SELECT_CHANNEL","CONTROL_CHANNEL_GROUP","SCAN_TV_CHANNELS","CONTROL_TV_POWER","CONTROL_WOL"],"signatures":[{"signatureVersion":1,"signature":"eyJhbGdvcml0aG0iOiJSU0EtU0hBMjU2Iiwia2V5SWQiOiJ0ZXN0LXNpZ25pbmctY2VydCIsInNpZ25hdHVyZVZlcnNpb24iOjF9.hrVRgjCwXVvE2OOSpDZ58hR+59aFNwYDyjQgKk3auukd7pcegmE2CzPCa0bJ0ZsRAcKkCTJrWo5iDzNhMBWRyaMOv5zWSrthlf7G128qvIlpMT0YNY+n/FaOHE73uLrS/g7swl3/qH/BGFG2Hu4RlL48eb3lLKqTt2xKHdCs6Cd4RMfJPYnzgvI4BNrFUKsjkcu+WD4OO2A27Pq1n50cMchmcaXadJhGrOqH5YmHdOCj5NSHzJYrsW0HPlpuAx/ECMeIZYDh6RMqaFM2DXzdKX9NmmyqzJ3o/0lkk/N97gfVRLW5hA29yeAwaCViZNCP8iC9aO0q9fQojoa7NQnAtw=="}]}};

  var sock = null, sockOpen = false, regd = false, queue = [], waiting = {}, seq = 0;

  function connect() {
    if (sock) return;
    try { sock = new WebSocket('ws://127.0.0.1:3000'); } catch (e) { return fail('sem SSAP'); }
    sock.onopen = function () {
      sockOpen = true;
      var p = JSON.parse(JSON.stringify(PAIRING)), key = store('ssapKey');
      if (key) p['client-key'] = key;
      sock.send(JSON.stringify({ type: 'register', id: 'reg', payload: p }));
    };
    sock.onmessage = function (e) {
      var m; try { m = JSON.parse(e.data); } catch (x) { return; }
      if (m.id === 'reg') {
        if (m.type === 'registered') { if (m.payload['client-key']) store('ssapKey', m.payload['client-key']); regd = true; flushQueue(); }
        else if (m.type === 'error') { store('ssapKey', null); fail(m.error || 'registro recusado'); }
        return;
      }
      var cb = waiting[m.id];
      if (cb) { delete waiting[m.id]; cb(m.type === 'response' && m.payload && m.payload.returnValue !== false ? null : new Error(m.error || 'falhou'), m.payload); }
    };
    sock.onerror = sock.onclose = function () { fail('conexão SSAP caiu'); };
  }

  function fail(why) {
    var q = queue; queue = [];
    if (sock) { sock.onclose = sock.onerror = null; try { sock.close(); } catch (e) {} }
    sock = null; sockOpen = false; regd = false;
    q.forEach(function (r) { r.cb(new Error(why)); });
    for (var id in waiting) { waiting[id](new Error(why)); }
    waiting = {};
  }

  function flushQueue() {
    var q = queue; queue = [];
    q.forEach(function (r) {
      var id = 'q' + (++seq);
      waiting[id] = r.cb;
      sock.send(JSON.stringify({ type: 'request', id: id, uri: r.uri, payload: r.payload || {} }));
    });
  }

  // sem resposta em 10 s (registro pendente, TV calada), o pedido falha em vez de esperar para sempre
  function ssap(uri, payload, cb) {
    var done = false, timer = null;
    var once = function (err, res) { if (done) return; done = true; clearTimeout(timer); if (cb) cb(err, res); };
    timer = setTimeout(function () {
      queue = queue.filter(function (r) { return r.cb !== once; });
      for (var id in waiting) if (waiting[id] === once) delete waiting[id];
      if (!regd) fail('a TV não respondeu ao pareamento');
      once(new Error('a TV não respondeu'));
    }, 10000);
    queue.push({ uri: uri, payload: payload, cb: once });
    if (regd) flushQueue(); else connect();
  }

  // parâmetros com que o app foi aberto (agendamento ou clique no aviso)
  function launchParams() {
    try { return JSON.parse(window.PalmSystem && PalmSystem.launchParams || '{}') || {}; } catch (e) { return {}; }
  }

  window.TVCtl = {
    luna: luna,
    scheduleLaunch: scheduleLaunch,
    toast: toast,
    activate: function () { try { PalmSystem.activate(); } catch (e) {} },
    // volta para o app que estava na frente (medido: o YouTube volta)
    // aberto do zero, a página nasce escondida e só aparece um instante depois; o pedido feito antes disso é
    // ignorado. Espera aparecer e repete até ela sumir de novo (até ~10 s).
    deactivate: function () {
      var n = 0, tried = false;
      (function again() {
        if (++n > 20 || (tried && document.hidden)) return;
        if (!document.hidden) { tried = true; try { PalmSystem.deactivate(); } catch (e) { return; } }
        setTimeout(again, 500);
      })();
    },
    cancel: cancel,
    ssap: ssap,
    // pareia já (ao ligar o timer): na hora de desligar não sobra nada para dar errado
    warmup: function () { if (!regd) connect(); },
    turnOff: function (cb) { ssap('ssap://system/turnOff', {}, cb); },
    launchParams: launchParams
  };
})();
