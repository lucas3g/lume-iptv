// Web Worker do IPTV: baixar, ler e indexar ~15 MB de listas aqui não trava a tela.
// Mensagens: { id, op: 'list'|'match'|'search'|'info'|'reset', acc, ... } → { id, ok, v | err }.
// A lista volta em pedaços de texto JSON: copiar strings entre threads é barato, e a página lê um pedaço por quadro
// (nenhum quadro trava lendo 20 mil itens de uma vez).
importScripts('iptv-core.js');

var C = self.IPTVCore;

var CHUNK = 2000;
function pack(v) {
  var chunks = [];
  for (var i = 0; i < v.items.length; i += CHUNK) chunks.push(JSON.stringify(v.items.slice(i, i + CHUNK)));
  return { at: v.at, cats: v.cats, chunks: chunks };
}

function reply(id, err, v) { self.postMessage({ id: id, ok: !err, v: v, err: err ? String(err.message || err) : null }); }

self.onmessage = function (e) {
  var m = e.data;
  C.handle(m, function (err, v) {
    if (m.op === 'list' && v) { try { v = pack(v); } catch (x) { err = x; v = null; } }
    reply(m.id, err, v);
  });
};

self.postMessage({ ready: true });
