#!/usr/bin/env node
// Cadastro de teste no Fun Play por MAC forjado — a conta do MAC real venceu e o servidor não dá
// linha nova para aparelho conhecido. MAC nunca visto ganha teste de 7 dias; a linha é colada
// depois com o token do próprio aparelho. Ver FUNPLAY.md.
//
// O MAC e a ficha do aparelho imitam uma TV LG de verdade (OUI de LG/Arcadyan, versão de webOS),
// porque MAC aleatório com o bit de localmente-administrado ligado e os_version "smart" entregam
// que o cliente não é o app oficial.
//
//   node ferramentas/funplay-forjar.js
//   node ferramentas/funplay-forjar.js --linha "http://host/get.php?username=U&password=P&type=m3u_plus&output=ts"
//   node ferramentas/funplay-forjar.js --mac "aa:bb:cc:dd:ee:ff" --linha "..."
//
// Só fala com a API do Fun Play e com a Xtream; não mexe em nenhum arquivo do projeto.

'use strict';

const HOST = 'https://api.funplays.app';

function arg(nome) {
  const i = process.argv.indexOf(nome);
  return i > 0 ? process.argv[i + 1] : null;
}

// OUI de aparelho webOS de verdade (LG, LG Innotek, Arcadyan) e versões de webOS em uso.
// Sem o bit 0x02 (localmente administrado) no primeiro octeto: MAC de fábrica não tem.
const OUI = ['2c:54:cf', '5c:70:a3', 'c8:02:10', 'e8:5b:5b', 'f0:86:20', '88:36:6c', 'a8:16:b2', 'e8:5b:5b'];
const WEBOS = ['3.4.0', '4.9.0', '5.6.2', '6.3.1', '22', '23'];

function macAleatorio() {
  const pre = OUI[Math.floor(Math.random() * OUI.length)].split(':');
  const b = pre.slice();
  for (let i = 0; i < 3; i++) b.push(Math.floor(Math.random() * 256).toString(16).padStart(2, '0'));
  return b.join(':');
}

function ficha() {
  return {
    mac: macAleatorio(),
    model: 'webos',
    os_version: WEBOS[Math.floor(Math.random() * WEBOS.length)],
    app_version: '1.1.0'      // versão que o app de TV do Fun Play declara
  };
}

async function chamar(metodo, caminho, corpo, token) {
  const r = await fetch(HOST + caminho, {
    method: metodo,
    headers: Object.assign({ 'Content-Type': 'application/json' }, token ? { Authorization: 'Bearer ' + token } : {}),
    body: corpo ? JSON.stringify(corpo) : undefined
  });
  const texto = await r.text();
  let v;
  try { v = JSON.parse(texto); } catch (e) { v = { erro: texto }; }
  return v;
}

function registrar(f) {
  return chamar('POST', '/api/register_device', f);
}

function lerLinha(url) {
  const m = /^(https?:\/\/[^/?#]+)(\/[^?#]*)?\?(.*)$/.exec(url || '');
  if (!m) return null;
  const q = {};
  m[3].split('&').forEach(function (kv) {
    const i = kv.indexOf('=');
    if (i > 0) q[kv.slice(0, i)] = decodeURIComponent(kv.slice(i + 1));
  });
  return q.username && q.password ? { base: m[1], u: q.username, p: q.password } : null;
}

async function testar(a) {
  const url = a.base + '/player_api.php?username=' + encodeURIComponent(a.u) + '&password=' + encodeURIComponent(a.p);
  try {
    const r = await fetch(url, { signal: AbortSignal.timeout(20000) });
    const v = await r.json();
    if (v.user_info) return 'ok — ' + (v.user_info.status || 'ativo') + ', vence ' + (v.user_info.exp_date || '?');
    return 'painel respondeu: ' + JSON.stringify(v).slice(0, 120);
  } catch (e) {
    return 'sem resposta (' + e.message + ')';
  }
}

(async function () {
  const f = ficha();
  if (arg('--mac')) f.mac = arg('--mac').toLowerCase();
  const mac = f.mac;
  const linha = arg('--linha');

  console.log('MAC:', mac, '| webOS', f.os_version);
  let r = await registrar(f);
  if (r.error) {
    console.error('register falhou:', JSON.stringify(r));
    process.exit(1);
  }

  const d = r.message.device;
  console.log('dispositivo', d.id, '| payed:', d.payed, '| free_trial:', d.free_trial);
  console.log('teste válido até:', d.free_trial_expired || '(não informado)');

  let url = (r.message.playlists[0] || {}).url;
  if (!url && linha) {
    const up = await chamar('POST', '/api/playlist', { name: 'linha', mac, url: linha }, r.message.token);
    if (up.error) {
      console.error('vincular linha falhou:', JSON.stringify(up));
      process.exit(1);
    }
    console.log('linha vinculada (playlist id ' + (up.message && up.message.id) + ')');
    r = await registrar(Object.assign({ mac }, f));
    url = (r.message.playlists[0] || {}).url;
  }

  if (!url) {
    console.log('sem playlist — o teste abre, mas não tem linha. Reaproveite este MAC com --linha.');
    process.exit(0);
  }

  const a = lerLinha(url);
  console.log('');
  console.log('servidor:', a ? a.base : url);
  if (a) {
    console.log('usuário :', a.u);
    console.log('senha   :', a.p);
    console.log('teste   :', await testar(a));
  }
  console.log('');
  console.log('No launcher: funplay_mac = ' + mac + ' (a conta forjada fica guardada no localStorage).');
})().catch(function (e) {
  console.error(e);
  process.exit(1);
});
