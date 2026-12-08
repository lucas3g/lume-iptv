# lgtv

## Visão geral
Ferramentas para controlar e personalizar uma TV LG webOS 5 pela rede local, sem root. `tv.js` é uma CLI Node que fala a API oficial "second screen" (SSAP, portas 3000/3001) e usa a ferramenta oficial da LG (`ares-*`) no modo desenvolvedor. `launcher/` é um app web webOS próprio ("Lume", antigo "Início", id `com.lucas.inicio`) que substitui a tela inicial: destaques TMDB, prateleira de apps, gaveta (HDMI, clima, cotações), protetor de tela, timer para dormir, lembretes e menu/player IPTV. Documentação de uso em `CHEATSHEET.md`; histórico de mudanças na TV e como desfazer em `PROPOSTA-E-DESFAZER.md`.

## Stack e versões
- Node.js, CommonJS (`package.json` `"type": "commonjs"`); versão do Node: A preencher pelo Lucas
- `lgtv2 ^1.9.0` (cliente SSAP) e `@webos-tools/cli ^3.2.6` (`ares-package`, `ares-install`, `ares-device`)
- Launcher: JavaScript puro (ES5, IIFE + `'use strict'`) + `index.html`, sem bundler; alvo webOS 5 = Chromium 68
- `launcher/appinfo.json`: `type: web`, `version` atual 3.0.50, resolução 1920x1080, permissões `applications.operation`, ACG `application.launcher`/`activities`
- Shell: `monitor.sh` (zsh)
- Sem banco de dados; não é repositório git

## Estrutura de pastas
- `tv.js` — CLI (`node tv.js help` lista os comandos); registra tudo em `logs/commands.log` e `logs/events.log`
- `launcher/` — app webOS: `app.js` (tela inicial), `menu.js`, `apps.js`, `iptv.js`/`iptv-core.js`/`iptv-worker.js`, `player.js`, `sleep.js` (timer), `reminders.js` (lembretes do guia), `tvctl.js`, `feature.js`, `icons/`, `fonts/`
- `launcher/config.js` — GERADO por `node tv.js inicio` a partir de `config.json` ("Não edite aqui")
- `config.example.json` — modelo de configuração (chaves `tmdb_key`, `tmdb_region`, `city`, `latitude`, `longitude`, `currency`, `screensaver_minutes`, `funplay_mac`, `funplay_playlist`, `funplay_spoof_playlist`, `iptv_live_format`); `config.json` — configuração local real (sensível)
- `dist/` — IPKs empacotados (`com.lucas.inicio_<versão>_all.ipk`)
- `backup/` — estado original da TV (JSON de apps, launch points, serviços, rede) e versão antiga do launcher (`inicio-2.7.1/`)
- `ferramentas/` — `askpass-tv.sh`, app auxiliar `desparear/`, `funplay-forjar.js` (cadastro de teste por MAC forjado) e `FUNPLAY.md` (como a API do Fun Play funciona e os furos)
- `logs/` — logs de comandos/eventos, `devmode.json` e screenshots; `divulgacao/` — imagens e vídeo de demonstração
- `apps-antes.txt` / `apps-depois.txt` — lista de apps antes/depois da limpeza
- `../.claude/launch.json` (pasta-mãe) — servidor de preview `python3 -m http.server 8765` servindo `lgtv/launcher`

## Comandos
```bash
node tv.js help                    # lista de comandos
node tv.js pair                    # pareia (aceitar na TV); grava a chave em .keyfile
node tv.js info | apps | fg | key HOME | launch <appId> | toast "texto" | shot logs/tela.png | backup
node tv.js inicio                  # gera launcher/config.js a partir de config.json e reinstala o launcher
node tv.js inicio --so-gerar       # só gera o config.js
node tv.js sincronizar-apps        # copia lista/ícones de apps da TV para o launcher e reinstala
node tv.js dev-status | renovar-dev   # prazo / renovação do modo desenvolvedor
node ferramentas/funplay-forjar.js   # cadastro de teste (MAC forjado) no Fun Play; ver ferramentas/FUNPLAY.md
npx ares-package launcher -o dist  # empacota o IPK
npx ares-install --device tv dist/<arquivo>.ipk
zsh ./monitor.sh                   # monitor ao vivo de comandos e tráfego
```
- IP da TV: variável de ambiente `TV_IP` (há um padrão no código de `tv.js`).
- Sem testes (`npm test` só imprime erro).

## API / Backend
- API Delphi: Não se aplica.
- TV: SSAP via WebSocket (`ssap://...`), autenticado pela chave de pareamento em `.keyfile`; modo desenvolvedor via `ares` (SSH com chave de `~/.webos/tv/novacom-devices.json`) e servidor de renovação da LG.
- APIs externas do launcher: TMDB (`api.themoviedb.org`, `image.tmdb.org`; chave `tmdb_key` do `config.json`), Open-Meteo (clima/sol), Binance (cotações), provedores Fun Play (`api.funplays.*`, registro por MAC `funplay_mac`; MAC forjado com `funplay_spoof_playlist` quando a conta vence — `ferramentas/FUNPLAY.md`).

## Convenções do código
- Comentários, mensagens e comandos da CLI em português.
- Launcher compatível com Chromium 68: sem flex `gap`, sem `backdrop-filter`; animar só `transform`/`opacity`.
- Scripts do launcher carregados em ordem fixa no `index.html` (config → tvctl → sleep → reminders → apps → iptv-core → iptv → player → menu → app); estado global via `window.CONFIG`.
- A cada alteração do launcher: subir `version` em `launcher/appinfo.json`, reempacotar em `dist/` e reinstalar (o `tv.js inicio` faz isso).
- Toda alteração na TV deve ser reversível e documentada em `CHEATSHEET.md` (tabela "O que foi alterado e como desfazer").

## Banco de dados
Não se aplica (estado do launcher em `localStorage` da TV; estado do modo dev em `logs/devmode.json`).

## Deploy
Instalação na TV via `ares-install` do IPK de `dist/` (modo desenvolvedor ativo; se expirar, os apps instalados somem e é preciso reinstalar). Renovação automática via launchd (`agendar-renovacao`) existe mas está desligada por escolha.

## Armadilhas conhecidas
A preencher pelo Lucas

## Regras para agentes
- O código da API em /Volumes/192.168.254.200/ELINFO/Gerenciador é somente leitura; alterações na API são feitas pelo Lucas no Windows
- Ao mudar chamadas de API no app, conferir o endpoint correspondente no código Delphi antes
- Não alterar arquivos .dfm/.fmx manualmente
- Não editar migrations já aplicadas; criar novas
- Nunca executar comandos contra bancos de produção
- Perguntar antes de qualquer comando destrutivo
- Não ler/copiar valores de `config.json`, `launcher/config.js`, `.keyfile`, `.keyfile.mac` nem `ferramentas/askpass-tv.sh` (chaves, MAC e credenciais); usar só `config.example.json` como referência
- Perguntar antes de qualquer comando que mude a TV (`key`, `launch`, `close`, `raw`, `inicio`, `ares-install`, `renovar-dev`)
