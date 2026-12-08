# TV LG 55NANO81SNA (webOS 5.0, 192.168.1.16) — cheat sheet

Todos os comandos rodam a partir de `lgtv/`. Cada comando é registrado com horário em `logs/commands.log`.

## Monitor ao vivo
```bash
zsh ./monitor.sh
```
Mostra cada comando com timestamp e o tráfego da TV só enquanto um comando roda (o webOS não tem logcat).

## Controle (API oficial de rede local, SSAP)
| O quê | Comando |
|---|---|
| Info da TV | `node tv.js info` |
| Teclas reais | `node tv.js key HOME` · `key UP DOWN LEFT RIGHT ENTER BACK EXIT` |
| Abrir app | `node tv.js launch netflix` |
| Abrir o launcher | `node tv.js launch com.lucas.inicio` |
| YouTube direto num vídeo | `node tv.js yt https://youtu.be/ID` |
| Screenshot (vídeo com DRM sai preto) | `node tv.js shot logs/tela.png` |
| Aviso na tela | `node tv.js toast "Olá"` |
| Lista de apps | `node tv.js apps` |
| Backup do estado | `node tv.js backup` |

## Modo desenvolvedor (ferramenta oficial LG, `@webos-tools/cli`)
| O quê | Comando |
|---|---|
| Ver conexão | `npx ares-device --device tv --system-info` |
| Apps instalados por mim | `npx ares-install --device tv --list` |
| Instalar IPK | `npx ares-install --device tv arquivo.ipk` |
| Reempacotar o launcher | `npx ares-package launcher -o dist` |
| Atualizar apps do launcher (após instalar/remover app) | `node tv.js sincronizar-apps` |
| Logos de reserva dos canais (o `inicio` refaz sozinho quando a playlist muda) | `node ferramentas/gerar-logos.js` |
| Quanto falta para expirar | `node tv.js dev-status` |
| Renovar agora (= **Extend** na TV) | `node tv.js renovar-dev` |

O modo desenvolvedor dura até 1000 h a cada renovação (antes eram ~50 h). Se expirar, o Início e o Jellyfin somem; basta reativar e rodar `ares-install` de novo. `renovar-dev` lê o token da sessão na TV pelo `ares` e pede a renovação ao servidor da LG. A renovação é manual. (`agendar-renovacao` existe, mas está desligado por escolha.)

## Launcher Início 3 (estilo Free My TV)
- **Configurar:** edite `config.json` (cidade com latitude/longitude, moeda, minutos do protetor e, se quiser, `tmdb_key`) e rode `node tv.js inicio` — gera `launcher/config.js` e reinstala. A chave TMDB é sua: cole só no `config.json`, nunca no chat.
- **Para você:** três destaques do momento (em alta na semana + lançamentos) só dos serviços instalados (Netflix, Prime, Disney+, HBO Max, Globoplay, Paramount+…), abas Explorar/Filmes/Séries, troca a cada hora. OK abre o app do serviço (o TMDB não dá o link direto do título). Sem chave: relógio, nascer/pôr do sol e clima no lugar.
- **Prateleira de vidro:** ←/→ escolhe, OK abre, **segurar OK** fixa o app no começo.
- **Gaveta (↓ na prateleira):** entradas HDMI com o nome do aparelho, Configurações, Navegador, Developer Mode; clima das próximas horas, nascer/pôr do sol e cotações (BTC, ETH, SOL, dólar) com variação de 24 h. ↑ ou Voltar fecha.
- **Tema:** claro de dia, escuro do pôr ao nascer do sol da sua cidade (Open-Meteo).
- **Protetor de tela:** depois de `screensaver_minutes` parado no Início, fotos dos destaques com zoom lento e relógio grande; qualquer tecla volta.
- **Timer para dormir (botão vermelho, em qualquer tela do Início):** o 1º toque mostra quanto falta; os seguintes trocam entre 15, 30, 45, 60, 90 e 120 min, fim do vídeo (com filme ou episódio tocando) e desligado. A lua com o tempo aparece no topo e no player. 60 s antes surge um aviso (OK: +15 min, Voltar: cancela); no fim a TV desliga. Funciona até com outro app na frente: o Início se abre 60 s antes para avisar.
- **Tirar do Continuar:** no menu IPTV, na categoria **Continuar** (canais, filmes ou séries), o botão **amarelo** tira o item em foco. No filme, apaga também o ponto onde parou.
- **Lembretes do guia:** na TV ao vivo, → na lista de canais entra em "A SEGUIR"; OK marca ou desmarca o programa (sino). Aparece a categoria **Lembretes**. 5 min antes e na hora aparece um aviso da TV por cima de qualquer app; o clique abre o canal em tela cheia. Com o Início na frente, o aviso é dele: OK assiste.
- **Controle de videogame:** se já estiver conectado pela TV, navega (✕ abre, ◯ volta). A conexão/pareamento automático do DualSense foi removido.
- O botão Home do controle continua abrindo a Home da LG (trocar isso exigiria root). Versão anterior guardada em `backup/inicio-2.7.1/`.
- **Fun Play vencido:** a conta do MAC da TV venceu e o servidor não dá linha nova para aparelho conhecido. Com `funplay_spoof_playlist` no `config.json`, se a conta do MAC não devolver linha viva o launcher cadastra um MAC forjado (teste de 30 dias), cola a linha nele e guarda esse MAC no `localStorage`. Para pular o Fun Play e usar a linha direto: `funplay_playlist`. Para refazer na mão: `node ferramentas/funplay-forjar.js`. Detalhes e limites em `ferramentas/FUNPLAY.md`.

## O que foi alterado e como desfazer
Valores originais em `logs/alteracoes.txt` e `backup/2026-10-18T23-06-36-533Z/`.

| Alteração | Desfazer |
|---|---|
| Promoção de Proteção de Tela: desligada | Configurações → Geral → Configurações adicionais → ligar |
| Live Plus: desligado | Mesmo menu → ligar |
| Limitar Acompanhamento de Publicidade: ligado | Mesmo menu → Publicidade → desligar |
| Contratos: Visualização, Publicidade por interesses, Marketing → discordo | Configurações → Suporte → Configurações adicionais → Acordos de Usuário → marcar → Concordar (a TV reinicia) |
| Wi‑Fi: IP manual 192.168.1.16, DNS 94.140.14.14 | Conexão → Wi‑Fi → Configurações avançadas → Editar → marcar **Definir Automaticamente** → Conectar (volta ao DNS 8.8.8.8 do roteador) |
| Removidos: LG Streaming Week, LG Sports Playbook, LG Gaming Portal | LG Content Store → buscar o nome → Instalar |
| Instalados: Início (`com.lucas.inicio`), Jellyfin (`org.jellyfin.webos`) | `npx ares-install --device tv --remove com.lucas.inicio` e `... --remove org.jellyfin.webos` |
| Pareamento SSAP do computador | apagar `lgtv/.keyfile`; na TV: Configurações → Geral → dispositivos conectados / LG Connect Apps |
| Modo desenvolvedor | app Developer Mode → Dev Mode Status: OFF (a TV reinicia) |
| IPTV: conta do Fun Play trocada por MAC forjado (automático) | `IPTV.reset('tudo')` no console do app e reabrir; limpar `funplay_playlist`/`funplay_spoof_playlist` do `config.json` desliga de vez |

Promoção na página inicial já estava desligada; nada foi feito.

## 28/10/2026 — IPTV: conta de teste por MAC forjado (3.0.48 → 3.0.50)
Instalado na TV (modo dev ativo, 837 h). A conta Fun Play do MAC da TV venceu e o cadastro automático foi
escrito e testado; na TV ele já rodou (MAC forjado `13:86:be:b7:12:a0` guardado no `localStorage` da TV).
O menu IPTV continua vazio porque **a linha do painel `mypersonaldns.top` está vencida** — isso se resolve
com o provedor, não no código. Depois de renovar a linha, ponha-a em `funplay_spoof_playlist` no `config.json`
e rode `node tv.js inicio`, ou apague o MAC forjado com `IPTV.reset('tudo')` no inspetor.

Bugs corrigidos no caminho (todos na validação da linha, antes de instalar): conta em cache não era
verificada, fila de espera do login se perdia, cadastro não repetia sem conta, e linha forjada vencida era
descartada em vez de adotada.

### Emenda: por que não carregava e o que foi feito (3.0.51 → 3.0.52)
O cadastro forjado funcionou, mas **não resolvia**: ele só entrega a URL de um servidor Xtream, e a
linha do Lucas venceu no painel (`mypersonaldns.top` → `user expire`). Trocado o Fun Play inteiro por
um servidor com login de demonstração ativo (`techun.xyz`, `teste`/`teste`), em `funplay_playlist` no
`config.json`. Conferido na TV: 2204 canais, 19732 filmes, 9615 séries, e os três tocam (canal ao vivo,
filme e episódio com `currentTime` correndo). Lista de substitutos e testes em `ferramentas/FUNPLAY.md`.

Reverter: apagar `funplay_playlist` do `config.json` (volta ao Fun Play + cadastro por MAC forjado) e
rodar `node tv.js inicio`; na TV, `IPTV.reset('tudo')` antes de reabrir para esquecer a conta em cache.

### Emenda 2: servidor de demo é instável, player agora insiste (3.0.53 → 3.0.54)
O `techun.xyz` oscila: cheguei a medir 1/20 canais abrindo e, minutos depois, 30/30. O player só
tentava o `.ts` uma vez e mostrava "tente outro". Agora, em erro, ele repete o próprio endereço **3 vezes**
com espera crescente (1,2 s / 2,4 s / 3,6 s) e só então desiste, avisando na tela. Isso resolve o caso
"abri e não carregou" sem você precisar trocar de canal. Conferido na TV: canais, filme e episódio tocando.

### Emenda 3: registro menos denunciável (3.0.55)
O cadastro mandava MAC sorteado (bit de localmente-administrado ligado) e `os_version: "smart"`, que é o
exemplo da documentação — um lado a lado com aparelho real entregava o cliente não-oficial. Agora o MAC
usa OUI de LG/LG Innotek/Arcadyan e o `os_version` vai como versão de webOS, com `model: webos` coerente.
De quebra, o prazo real do teste (7 dias) foi corrigido nos textos, que diziam 30.

## 04/11/2026 — Filme: barra de buffer + trocar de versão/qualidade (3.0.58 → 3.0.62)
Pedido: deixar o filme pausado para encher o buffer, ver quanto já carregou e poder escolher a qualidade
(um filme travava).

**Como o buffer se comporta nessa TV** (medido via `ares-inspect` + CDP, lendo `vid.buffered` com o filme
pausado): o filme VOD é um `.mp4` progressivo tocado direto (não passa pelo hls.js). O buffer **cresce, mas
muito devagar**, preso à velocidade do servidor — no `techun.xyz` deu ~0,5× tempo real (≈8 s de vídeo a cada
15 s reais; numa 1ª leitura chegou a estagnar em ~35 s). Logo, pausar junta folga só aos poucos e a
reprodução não acompanha o bitrate → trava.

**Barra de buffer (3.0.62):** faixa **azul** atrás da barra de tempo mostrando o trecho já baixado, mais um
texto **"buffer +Xs"** ao lado do tempo (só com pausado) com os segundos carregados à frente — o texto é o
que dá para ler, porque a faixa fica poucos px à frente do cursor. (Uma 1ª versão 3.0.59/3.0.60 foi revertida
quando a 1ª medição sugeriu que não crescia; a 2ª medição mostrou que cresce, e ela voltou.)

**Trocar de versão/qualidade (3.0.61):** como cada "qualidade" é um arquivo separado no painel, o app procura
no catálogo as **outras cópias do mesmo filme** (mesmo nome sem tags, mesmo ano) e liga a troca por **↑ / ↓**
no player — reaproveitando o zap do ao vivo —, mantendo o ponto. Mostra *"↑ ↓ trocam a qualidade (N versões)"*
ao ligar e *"Qualidade: CINEMA (2/3)"* a cada troca, para cair numa cópia mais leve. No catálogo real o
*Verity* tem 3 cópias. Se **todas** travarem, o gargalo é a conexão/servidor do provedor.

Arquivos: `menu.js` (`playMovie`/`attachVersions`/`verLabel`), `player.js` (`paintBuf` + faixa `#plBuf`/texto
`#plBufT`; `zap` por ↑↓ + `Player.setZap`), `index.html` (barra), `iptv.js` (`IPTV.norm`).

Reverter: reinstalar um IPK anterior de `dist/` — `npx ares-install --device tv dist/com.lucas.inicio_3.0.58_all.ipk`.
