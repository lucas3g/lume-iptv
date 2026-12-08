#!/usr/bin/env node
// Gera launcher/logos/ (imagens de 96 px em WebP, ou PNG sem o cwebp, + index.js) com as logos dos canais ao vivo da playlist do config.json,
// tiradas do catálogo aberto do iptv-org. O app usa essas logos quando a do servidor IPTV não existe ou não abre.
// As imagens vão no pacote porque o imgur (onde está a maioria) responde 429 para o navegador da TV.
// O `node tv.js inicio` roda isto sozinho quando a playlist do config.json muda; à mão: `node ferramentas/gerar-logos.js`.
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm'), crypto = require('crypto');
const {execFileSync} = require('child_process');

const DIR = path.join(__dirname, '..');
const OUT = path.join(DIR, 'launcher', 'logos');
const CWEBP = ['/opt/homebrew/bin/cwebp', '/usr/local/bin/cwebp'].find((f) => fs.existsSync(f));
const EXT = CWEBP ? '.webp' : '.png';
const UA_TV = 'Mozilla/5.0 (Web0S; Linux/SmartTV) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/94.0.4606.128 Safari/537.36 WebAppManager';

// a mesma normalização de nome do app (launcher/iptv-core.js)
const sandbox = {self: {}};
vm.runInNewContext(fs.readFileSync(path.join(DIR, 'launcher', 'iptv-core.js'), 'utf8'), sandbox);
const chaves = sandbox.self.IPTVCore.chaves;

// o Wikimedia limita (429) quem não se identifica e quem pede rápido demais: user-agent descritivo e nova tentativa
async function get(url, ua, tipo) {
    for (let t = 0; ; t++) {
        const r = await fetch(url, {headers: {'User-Agent': ua || 'tv-channel-logos/1.0 (personal TV launcher; logo cache)'}, redirect: 'follow', signal: AbortSignal.timeout(120000)});
        if (r.status === 429 && t < 4) { await new Promise((ok) => setTimeout(ok, 4000 * (t + 1))); continue; }
        if (!r.ok) throw new Error(`HTTP ${r.status} ${url}`);
        return tipo === 'buf' ? Buffer.from(await r.arrayBuffer()) : r.json();
    }
}

(async () => {
    const cfg = JSON.parse(fs.readFileSync(path.join(DIR, 'config.json'), 'utf8'));
    const m = /^(https?:\/\/[^/?#]+)[^?]*\?(.*)$/.exec(cfg.funplay_playlist || '');
    if (!m) throw new Error('funplay_playlist sem linha no config.json');
    const q = new URLSearchParams(m[2]);
    console.log('baixando canais da playlist…');
    const live = await get(`${m[1]}/player_api.php?username=${encodeURIComponent(q.get('username'))}&password=${encodeURIComponent(q.get('password'))}&action=get_live_streams`, UA_TV);
    console.log('baixando catálogo do iptv-org…');
    const [chs, logos] = await Promise.all([get('https://iptv-org.github.io/api/channels.json'), get('https://iptv-org.github.io/api/logos.json')]);

    // uma logo por canal do catálogo: a principal (sem feed), em PNG/JPEG, a mais larga
    const best = {};
    for (const l of logos) {
        if (!/^(PNG|JPEG)$/i.test(l.format || '')) continue;
        const b = best[l.channel], s = (l.feed ? 0 : 1e6) + (l.width || 0);
        if (!b || s > b.s) best[l.channel] = {url: l.url, s};
    }
    // nome (e apelidos) → logo; canal do Brasil vence o de fora
    const lmap = {};
    for (const c of chs) {
        if (!best[c.id]) continue;
        const pri = c.country === 'BR' ? 0 : 1;
        for (const nm of [c.name].concat(c.alt_names || [])) {
            const k = chaves(nm, false)[0];
            if (k && (!lmap[k] || pri < lmap[k].pri)) lmap[k] = {pri, url: best[c.id].url};
        }
    }

    const table = {}, urls = new Map();
    let semLogo = 0;
    for (const v of live) {
        const k = chaves(v.name, true).find((x) => lmap[x]);
        if (!k) { semLogo++; continue; }
        table[k] = lmap[k].url;
        urls.set(lmap[k].url, null);
    }
    console.log(`${live.length} canais · ${Object.keys(table).length} logos casadas · ${semLogo} canais sem logo no catálogo`);

    fs.mkdirSync(OUT, {recursive: true});
    const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'logos-'));
    let ok = 0, falhou = 0;
    const lista = [...urls.keys()];
    async function uma(url) {
        const nome = crypto.createHash('md5').update(url).digest('hex').slice(0, 12) + EXT;
        const dest = path.join(OUT, nome);
        if (!fs.existsSync(dest)) {
            const f = path.join(tmp, nome + '.src');
            fs.writeFileSync(f, await get(url, null, 'buf'));
            // a lista mostra a logo em até 78×46 px
            const png = CWEBP ? f + '.png' : dest;
            execFileSync('/usr/bin/sips', ['-Z', '96', '-s', 'format', 'png', f, '--out', png], {stdio: 'ignore'});
            if (CWEBP) execFileSync(CWEBP, ['-quiet', '-q', '82', '-alpha_q', '90', png, '-o', dest], {stdio: 'ignore'});
        }
        urls.set(url, 'logos/' + nome);
    }
    for (let i = 0; i < lista.length; i += 4) {
        await Promise.all(lista.slice(i, i + 4).map((u) => uma(u).then(() => ok++, (e) => { falhou++; console.log('  falhou:', e.message); })));
    }
    fs.rmSync(tmp, {recursive: true, force: true});

    const final = {};
    for (const k of Object.keys(table).sort()) if (urls.get(table[k])) final[k] = urls.get(table[k]);
    // tira PNGs que nenhum canal usa mais
    const usados = new Set(Object.values(final).map((p) => path.basename(p)));
    for (const f of fs.readdirSync(OUT)) if (/\.(png|webp)$/.test(f) && !usados.has(f)) fs.unlinkSync(path.join(OUT, f));
    fs.writeFileSync(path.join(OUT, 'index.js'), '// Gerado por ferramentas/gerar-logos.js (catálogo iptv-org). Não edite aqui.\nwindow.CANAIS_LOGOS = ' + JSON.stringify(final) + ';\n');
    console.log(`${ok} imagens prontas, ${falhou} falharam · ${Object.keys(final).length} chaves em launcher/logos/index.js`);
    // o `tv.js inicio` compara com isto para saber se a playlist mudou desde a última geração
    fs.mkdirSync(path.join(DIR, 'logs'), {recursive: true});
    fs.writeFileSync(path.join(DIR, 'logs', 'logos-fonte.txt'), cfg.funplay_playlist);
})().catch((e) => { console.error(e.message); process.exit(1); });
