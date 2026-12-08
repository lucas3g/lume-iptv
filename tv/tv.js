#!/usr/bin/env node
// Controle local da LG webOS via API oficial "second screen" (SSAP, portas 3000/3001).
// Uso: node tv.js <comando> [args]   — veja `node tv.js help`
'use strict';

const fs = require('fs');
const path = require('path');
const http = require('http');
const https = require('https');
const LGTV = require('lgtv2');

const HOST = process.env.TV_IP || '192.168.1.16';
const DIR = __dirname;
const LOG_DIR = path.join(DIR, 'logs');
fs.mkdirSync(LOG_DIR, {recursive: true});
const CMD_LOG = path.join(LOG_DIR, 'commands.log');
const EVT_LOG = path.join(LOG_DIR, 'events.log');

const ts = () => new Date().toISOString().replace('T', ' ').replace('Z', '');
const logCmd = (s) => fs.appendFileSync(CMD_LOG, `[${ts()}] ${s}\n`);
const logEvt = (s) => fs.appendFileSync(EVT_LOG, `[${ts()}] ${s}\n`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const [cmd = 'help', ...args] = process.argv.slice(2);

const HELP = `
Comandos:
  pair                      pareia (aceite o aviso na TV)
  info                      modelo, versão do webOS, app em primeiro plano
  apps                      lista apps instalados (id  título)
  fg                        app em primeiro plano
  key NOME [NOME...]        teclas reais do controle (HOME UP DOWN LEFT RIGHT ENTER BACK EXIT ...)
  launch APP_ID [JSON]      abre app (ex.: youtube.leanback.v4)
  close APP_ID              fecha app
  yt VIDEO_ID|URL           abre o YouTube direto no vídeo
  shot [arquivo.png]        screenshot da tela (vídeo com DRM sai preto)
  toast "texto"             mostra aviso na TV
  backup                    salva estado atual em backup/
  raw URI [JSON]            requisição SSAP arbitrária
  yt-destaque URL|remover  vídeo em destaque no launcher (reinstala o app)
  sincronizar-apps          copia a lista de apps e os ícones da TV para o launcher (reinstala o app)
  inicio                    aplica config.json (cidade, chave TMDB) e reinstala o launcher
  dev-status                quanto falta para o modo desenvolvedor expirar
  renovar-dev               renova o modo desenvolvedor (o mesmo que "Extend" na TV)
  agendar-renovacao         renova sozinho a cada 6 h pelo Mac (launchd); remover-renovacao desfaz
`;

if (cmd === 'help') { console.log(HELP); process.exit(0); }

// config.json (fora do pacote) -> launcher/config.js. Na primeira vez cria config.json a partir do exemplo.
function writeConfig() {
    const file = path.join(DIR, 'config.json');
    if (!fs.existsSync(file)) {
        fs.copyFileSync(path.join(DIR, 'config.example.json'), file);
        console.log('Criei config.json: coloque sua cidade e, se quiser os destaques, sua chave TMDB.');
    }
    const c = JSON.parse(fs.readFileSync(file, 'utf8'));
    Object.keys(c).filter((k) => k[0] === '_').forEach((k) => delete c[k]);
    fs.writeFileSync(path.join(DIR, 'launcher', 'config.js'),
        '// Gerado por `node tv.js inicio` a partir de config.json. Não edite aqui.\nwindow.CONFIG = ' + JSON.stringify(c, null, 1) + ';\n');
    // a chave nunca vai para o log
    return {city: c.city, tmdb: !!(c.tmdb_key || '').trim()};
}

// Sobe a versão do launcher, reempacota e instala na TV. Devolve a nova versão.
function reinstallLauncher() {
    const {execFileSync} = require('child_process');
    writeConfig();
    // playlist trocada no config: refaz as logos de reserva (launcher/logos) antes de empacotar.
    // Se falhar (sem rede, catálogo fora do ar), segue com as logos que já existem.
    const linha = JSON.parse(fs.readFileSync(path.join(DIR, 'config.json'), 'utf8')).funplay_playlist || '';
    const fonte = (() => { try { return fs.readFileSync(path.join(LOG_DIR, 'logos-fonte.txt'), 'utf8'); } catch (e) { return null; } })();
    if (linha && fonte !== linha) {
        console.log('playlist nova: refazendo as logos de reserva…');
        try { execFileSync(process.execPath, [path.join(DIR, 'ferramentas', 'gerar-logos.js')], {cwd: DIR, stdio: 'inherit'}); }
        catch (e) { console.error('não deu para refazer as logos; seguindo com as atuais'); }
    }
    const info = path.join(DIR, 'launcher', 'appinfo.json');
    const app = JSON.parse(fs.readFileSync(info, 'utf8'));
    const v = app.version.split('.').map(Number); v[2]++;
    app.version = v.join('.');
    fs.writeFileSync(info, JSON.stringify(app, null, 2));
    const dist = path.join(DIR, 'dist');
    fs.readdirSync(dist).filter((f) => f.endsWith('.ipk')).forEach((f) => fs.unlinkSync(path.join(dist, f)));
    const run = (bin, a) => execFileSync(path.join(DIR, 'node_modules', '.bin', bin), a, {cwd: DIR, stdio: 'inherit'});
    run('ares-package', ['launcher', '-o', 'dist']);
    run('ares-install', ['--device', 'tv', path.join('dist', `${app.id}_${app.version}_all.ipk`)]);
    return app.version;
}

// Define o vídeo em destaque do launcher (miniatura no fundo + "Abrir" vai direto nele) e reinstala o app.
if (cmd === 'yt-destaque') {
    const https = require('https');
    const arg = args.join(' ');
    const m = arg.match(/(?:v=|youtu\.be\/|shorts\/|live\/)([\w-]{11})/) || arg.match(/^([\w-]{11})$/);
    const write = (feature) => {
        fs.writeFileSync(path.join(DIR, 'launcher', 'feature.js'),
            '// Gerado por `node tv.js yt-destaque URL`. Vazio = sem destaque.\nwindow.FEATURE = ' + JSON.stringify(feature) + ';\n');
        const version = reinstallLauncher();
        logCmd(`yt-destaque ${feature ? feature.id + ' "' + feature.title + '"' : '(removido)'} -> ${version}`);
        console.log(feature ? `Destaque: ${feature.title} · ${feature.author}` : 'Destaque removido');
    };
    logCmd(`$ tv yt-destaque ${arg}`);
    if (arg === 'remover') { write(null); process.exit(0); }
    if (!m) { console.error('Use: node tv.js yt-destaque <link do YouTube | remover>'); process.exit(1); }
    const id = m[1];
    https.get(`https://www.youtube.com/oembed?format=json&url=${encodeURIComponent('https://www.youtube.com/watch?v=' + id)}`, (r) => {
        let b = ''; r.on('data', (d) => b += d);
        r.on('end', () => {
            let o = {};
            try { o = JSON.parse(b); } catch (e) { console.error('YouTube não encontrou esse vídeo (privado ou removido?)'); process.exit(1); }
            write({id, title: o.title, author: o.author_name});
            process.exit(0);
        });
    }).on('error', (e) => { console.error('sem acesso ao YouTube:', e.message); process.exit(1); });
    return;
}

if (cmd === 'inicio') {
    logCmd('$ tv inicio');
    const c = writeConfig();
    console.log(`Cidade: ${c.city} · destaques TMDB: ${c.tmdb ? 'ligados' : 'sem chave'}`);
    if (args[0] === '--so-gerar') process.exit(0);
    const version = reinstallLauncher();
    logCmd(`inicio -> ${version} (tmdb ${c.tmdb ? 'sim' : 'não'})`);
    process.exit(0);
}

// Modo desenvolvedor: quando a sessão expira (hoje até 1000 h por renovação), a TV apaga os apps instalados por mim (Início, Jellyfin).
// O token da sessão fica na TV (lido pelo ares, sem root) e o servidor da LG renova o prazo — é o que o botão
// "Extend" do app Developer Mode faz. O token nunca vai para a tela nem para o log.
const DEV_STATE = path.join(LOG_DIR, 'devmode.json');
const DEV_PLIST = path.join(require('os').homedir(), 'Library', 'LaunchAgents', 'com.lucas.lgtv.renovar-dev.plist');

function notifyMac(text) {
    try { require('child_process').execFileSync('osascript', ['-e', `display notification ${JSON.stringify(text)} with title "TV LG — modo desenvolvedor"`]); } catch (e) {}
}

// Pelo launchd, o macOS bloqueia o node de falar com a rede local (EHOSTUNREACH; "Rede Local" em Privacidade) e
// nem pergunta. O /usr/bin/ssh da Apple passa, então ele é a reserva, com a mesma chave e o mesmo usuário do ares.
function devTokenSsh() {
    const {execFileSync} = require('child_process');
    const dev = JSON.parse(fs.readFileSync(path.join(require('os').homedir(), '.webos', 'tv', 'novacom-devices.json'), 'utf8'))
        .find((d) => d.name === 'tv');
    const key = path.join(require('os').homedir(), '.ssh', dev.privateKey.openSsh);
    return execFileSync('/usr/bin/ssh', ['-i', key, '-p', String(dev.port), '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=/dev/null',
        '-o', 'ConnectTimeout=15', '-o', 'LogLevel=ERROR', '-o', 'HostKeyAlgorithms=+ssh-rsa', '-o', 'PubkeyAcceptedAlgorithms=+ssh-rsa', `${dev.username}@${dev.host}`, 'cat /var/luna/preferences/devmode_enabled'],
    {encoding: 'utf8', timeout: 40000, stdio: ['ignore', 'pipe', 'pipe'],
        env: Object.assign({}, process.env, {SSH_ASKPASS: path.join(DIR, 'ferramentas', 'askpass-tv.sh'), SSH_ASKPASS_REQUIRE: 'force', TV_KEY_PASS: dev.passphrase || '', DISPLAY: ':0'})});
}

function devToken() {
    const {execFileSync} = require('child_process');
    let out;
    try {
        out = execFileSync(path.join(DIR, 'node_modules', '.bin', 'ares-novacom'),
            ['--device', 'tv', '--run', 'cat /var/luna/preferences/devmode_enabled'],
            {cwd: DIR, encoding: 'utf8', timeout: 40000, stdio: ['ignore', 'pipe', 'pipe']});
    } catch (e) {
        if (!/EHOSTUNREACH/.test(String(e.stderr || e.message))) throw e;
        out = devTokenSsh();
    }
    const token = out.split('\n').filter((l) => !l.startsWith('[')).join('').trim();
    if (!/^[0-9a-f]{20,}$/i.test(token)) throw new Error('token do modo desenvolvedor não encontrado na TV');
    return token;
}

if (cmd === 'dev-status' || cmd === 'renovar-dev') {
    logCmd(`$ tv ${cmd}`);
    const state = (() => { try { return JSON.parse(fs.readFileSync(DEV_STATE, 'utf8')); } catch (e) { return {}; } })();
    const failed = (why) => {
        console.error('falhou:', why);
        logCmd(`${cmd} falhou: ${why}`);
        // falha de vez em quando é normal (TV desligada); avisa só quando o prazo está ficando curto
        const left = state.expiresAt ? state.expiresAt - Date.now() : 0;
        if (cmd === 'renovar-dev' && (!state.expiresAt || left < 20 * 3600e3)) {
            notifyMac(left > 0 ? `Não consegui renovar: faltam ${Math.floor(left / 3600e3)} h. Ligue a TV.` : 'Não consegui renovar. Ligue a TV ou abra o Developer Mode e toque em Extend.');
        }
        process.exit(1);
    };
    let token;
    try { token = devToken(); } catch (e) { failed(e.stderr ? String(e.stderr).trim().split('\n').pop() : e.message); }
    const lg = (page, cb) => https.get(`https://developer.lge.com/secure/${page}.dev?sessionToken=${encodeURIComponent(token)}`, {timeout: 20000}, (r) => {
        let b = ''; r.on('data', (d) => b += d);
        r.on('end', () => {
            let o = {};
            try { o = JSON.parse(b); } catch (e) { return failed(`resposta inesperada da LG (HTTP ${r.statusCode})`); }
            if (o.result !== 'success') return failed(`LG respondeu ${o.errorCode || r.statusCode}: ${o.errorMsg || b.slice(0, 120)}`);
            cb(o);
        });
    }).on('error', (e) => failed('sem acesso à LG: ' + e.message)).on('timeout', function () { this.destroy(new Error('tempo esgotado')); });
    // a renovação responde só {"result":"success","errorMsg":"GNL"}; o tempo vem da consulta:
    // {"result":"success","errorCode":"200","errorMsg":"999:59:52"} (a sessão hoje vai até 1000 h)
    const check = () => lg('CheckDevModeSession', (o) => {
        const m = String(o.errorMsg || '').match(/(\d+):(\d{2}):(\d{2})/);
        if (!m) return failed(`LG respondeu ${o.errorCode}: ${o.errorMsg}`);
        const left = (+m[1] * 3600 + +m[2] * 60 + +m[3]) * 1000;
        fs.writeFileSync(DEV_STATE, JSON.stringify({checkedAt: Date.now(), expiresAt: Date.now() + left}, null, 2));
        const msg = `${cmd === 'renovar-dev' ? 'renovado' : 'sessão'}: faltam ${m[1]} h ${m[2]} min (até ${new Date(Date.now() + left).toLocaleString('pt-BR')})`;
        console.log(msg);
        logCmd(`${cmd} ${msg}`);
        process.exit(0);
    });
    if (cmd === 'renovar-dev') lg('ResetDevModeSession', check); else check();
    return;
}

// Agenda `renovar-dev` no Mac a cada 6 h (launchd; roda também ao fazer login). Com a TV desligada a tentativa
// falha e a próxima tenta de novo; perto de expirar, aparece uma notificação no Mac.
if (cmd === 'agendar-renovacao' || cmd === 'remover-renovacao') {
    const {execFileSync} = require('child_process');
    const uid = process.getuid();
    try { execFileSync('launchctl', ['bootout', `gui/${uid}`, DEV_PLIST], {stdio: 'ignore'}); } catch (e) {}
    if (cmd === 'remover-renovacao') {
        if (fs.existsSync(DEV_PLIST)) fs.unlinkSync(DEV_PLIST);
        logCmd('$ tv remover-renovacao');
        console.log('Renovação automática removida.');
        process.exit(0);
    }
    const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    const log = path.join(LOG_DIR, 'renovar-dev.log');
    fs.writeFileSync(DEV_PLIST, `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.lucas.lgtv.renovar-dev</string>
  <key>ProgramArguments</key>
  <array><string>${esc(process.execPath)}</string><string>${esc(path.join(DIR, 'tv.js'))}</string><string>renovar-dev</string></array>
  <key>WorkingDirectory</key><string>${esc(DIR)}</string>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>${esc(path.dirname(process.execPath))}:/usr/bin:/bin:/usr/sbin:/sbin</string></dict>
  <key>StartInterval</key><integer>21600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>${esc(log)}</string>
  <key>StandardErrorPath</key><string>${esc(log)}</string>
</dict>
</plist>
`);
    execFileSync('launchctl', ['bootstrap', `gui/${uid}`, DEV_PLIST]);
    logCmd('$ tv agendar-renovacao');
    console.log(`Agendado: renova a cada 6 h (e agora). Log em ${path.relative(DIR, log)}. Para tirar: node tv.js remover-renovacao`);
    process.exit(0);
}

const lgtv = new LGTV({host: HOST, reconnect: 2000, verifyCert: 'lg', timeout: 20000,
    keyFile: path.join(DIR, '.keyfile')});

logCmd(`$ tv ${[cmd, ...args].join(' ')}`);
logEvt(`>>> início: ${[cmd, ...args].join(' ')}`);
lgtv.on('message', (m) => { if (m && m.utf8Data) logEvt(m.utf8Data.slice(0, 600)); });
lgtv.on('prompt', () => { console.log('>> Aceite o pedido de conexão na TV (controle remoto: OK em "Aceitar").'); logCmd('pairing prompt na TV'); });
lgtv.on('error', (e) => { if (!started) { logCmd(`retry: ${e.message || e}`); return; } console.error('erro:', e.message || e); logCmd(`erro: ${e.message || e}`); });

async function fg() {
    const r = await lgtv.request('ssap://com.webos.applicationManager/getForegroundAppInfo');
    return r.appId;
}

async function pointer() {
    return lgtv.getSocket('ssap://com.webos.service.networkinput/getPointerInputSocket');
}

async function keys(names, delay = 450) {
    const sock = await pointer();
    for (const n of names) {
        sock.send('button', {name: n.toUpperCase()});
        console.log(`tecla ${n.toUpperCase()}`);
        logCmd(`  tecla ${n.toUpperCase()}`);
        await sleep(delay);
    }
}

function download(url, file) {
    return new Promise((res, rej) => {
        (url.startsWith('https') ? https : http).get(url, {rejectUnauthorized: false}, (r) => {
            if (r.statusCode !== 200) { r.resume(); return rej(new Error('HTTP ' + r.statusCode)); }
            const out = fs.createWriteStream(file);
            r.pipe(out); out.on('finish', () => res(file));
        }).on('error', rej);
    });
}

async function shot(file) {
    const r = await lgtv.request('ssap://tv/executeOneShot', {path: '/tmp/capture.png', method: 'DISPLAY', format: 'PNG'});
    file = file || path.join(LOG_DIR, `shot-${Date.now()}.png`);
    await download(r.imageUri, file);
    return file;
}

function ytId(s) {
    const m = s.match(/(?:v=|youtu\.be\/|shorts\/)([\w-]{11})/);
    return m ? m[1] : s;
}

async function run() {
    switch (cmd) {
    case 'pair':
        console.log('Pareado. Chave salva em', lgtv.keyFile); break;
    case 'info': {
        const sw = await lgtv.request('ssap://com.webos.service.update/getCurrentSWInformation');
        const sys = await lgtv.request('ssap://system/getSystemInfo');
        console.log(JSON.stringify({modelo: sys.modelName, webOS: sw.product_name, firmware: sw.major_ver + '.' + sw.minor_ver, pais: sw.country, fg: await fg()}, null, 2));
        break;
    }
    case 'apps': {
        const r = await lgtv.request('ssap://com.webos.applicationManager/listApps');
        r.apps.sort((a, b) => a.id.localeCompare(b.id))
            .forEach((a) => console.log(`${a.id}\t${a.title}${a.systemApp ? '\t[sistema]' : ''}${a.removable ? '\t[removível]' : ''}${a.visible === false ? '\t[oculto]' : ''}`));
        break;
    }
    case 'fg': console.log(await fg()); break;
    case 'key': await keys(args); break;
    case 'launch': {
        const r = await lgtv.request('ssap://system.launcher/launch', {id: args[0], params: args[1] ? JSON.parse(args[1]) : undefined});
        console.log(r); break;
    }
    case 'close': console.log(await lgtv.request('ssap://system.launcher/close', {id: args[0]})); break;
    case 'yt': {
        const id = ytId(args.join(' '));
        const r = await lgtv.request('ssap://system.launcher/launch', {id: 'youtube.leanback.v4', contentId: id,
            params: {contentTarget: `https://www.youtube.com/tv?v=${id}`}});
        console.log('YouTube aberto no vídeo', id, r.returnValue ? 'ok' : r); break;
    }
    case 'sincronizar-apps': {
        // o próprio launcher não pode chamar listLaunchPoints (permissão negada), então a lista vai embutida
        const r = await lgtv.request('ssap://com.webos.applicationManager/listLaunchPoints');
        const icons = path.join(DIR, 'launcher', 'icons');
        const list = [];
        for (const lp of r.launchPoints || []) {
            if (lp.id === 'com.lucas.inicio' || /^com\.webos\.app\.hdmi\d/.test(lp.id)) continue;
            const file = path.join(icons, lp.id + '.png');
            const url = lp.largeIcon || lp.icon;
            // ícones já existentes (copiados à mão) são mantidos
            if (!fs.existsSync(file) && url) {
                try { await download(url, file); } catch (e) { console.log('sem ícone:', lp.id); }
            }
            const item = {id: lp.id, title: lp.title, systemApp: !!lp.systemApp};
            if (lp.params && Object.keys(lp.params).length) item.params = lp.params;
            list.push(item);
        }
        fs.writeFileSync(path.join(DIR, 'launcher', 'apps.js'),
            '// Gerado por `node tv.js sincronizar-apps`. Rode de novo após instalar ou remover apps.\nwindow.INSTALLED = ' + JSON.stringify(list, null, 1) + ';\n');
        console.log(list.length + ' apps:', list.map((a) => a.title).join(', '));
        const version = reinstallLauncher();
        logCmd(`sincronizar-apps ${list.length} apps -> ${version}`);
        break;
    }
    case 'shot': console.log('screenshot:', await shot(args[0])); break;
    case 'toast': console.log(await lgtv.request('ssap://system.notifications/createToast', {message: args.join(' ')})); break;
    case 'raw': console.log(JSON.stringify(await lgtv.request(args[0], args[1] ? JSON.parse(args[1]) : undefined), null, 2)); break;
    case 'backup': {
        const bdir = path.join(DIR, 'backup', new Date().toISOString().replace(/[:.]/g, '-'));
        fs.mkdirSync(bdir, {recursive: true});
        const save = async (name, uri, payload) => {
            try { fs.writeFileSync(path.join(bdir, name + '.json'), JSON.stringify(await lgtv.request(uri, payload), null, 2)); console.log('ok  ', name); }
            catch (e) { console.log('falhou', name, '-', e.message); }
        };
        await save('system-info', 'ssap://system/getSystemInfo');
        await save('sw-info', 'ssap://com.webos.service.update/getCurrentSWInformation');
        await save('apps', 'ssap://com.webos.applicationManager/listApps');
        await save('launch-points', 'ssap://com.webos.applicationManager/listLaunchPoints');
        await save('services', 'ssap://api/getServiceList');
        await save('connection', 'ssap://com.webos.service.connectionmanager/getinfo');
        console.log('backup em', bdir); break;
    }
    default: console.log(HELP);
    }
}

let started = false;
lgtv.on('connect', async () => {
    if (started) return;
    started = true;
    let code = 0;
    try { await run(); } catch (e) { console.error('falhou:', e.message); logCmd(`falhou: ${e.message}`); code = 1; }
    logEvt(`<<< fim: ${cmd}`);
    await lgtv.disconnect().catch(() => {});
    process.exit(code);
});

setTimeout(() => { console.error('tempo esgotado conectando em', HOST); logCmd('timeout'); process.exit(2); }, cmd === 'pair' ? 120000 : 30000);
