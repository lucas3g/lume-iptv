# Fun Play (api.funplays.*) — como funciona e como furar o cadastro pago

> Investigação feita em 28/10/2026, sem a TV ligada, só com a API na mão.
> O código do launcher já fazia o caminho "oficial": `POST /api/register_device` com o MAC da TV e
> usa o usuário/senha do Xtream que vem na playlist. O problema não é o protocolo — é que a conta
> do MAC venceu e o Fun Play **não dá linha nova** para aparelho que ele já conhece.
>
> **Resumo:** o servidor identifica a conta pelo MAC e não confere se ele existe de verdade.
> Se o app mandar um MAC aleatório nunca visto, o servidor cria um "dispositivo" novo, com período
> de teste **de 7 dias** (medido em três cadastros; o `free_trial_duration: 30` do `app_info` é
> config de tela e não vale).
> Em seguida basta colar uma linha (credenciais Xtream) nesse dispositivo novo com o token que ele
> mesmo devolve. Como o MAC forjado é guardado no `localStorage`, ele se torna a identidade fixa do app.

## O que o servidor faz (observado)

| chamada | resultado |
|---|---|
| `POST /api/register_device` `{"mac":"f0:86:20:ea:76:fc",...}` | devolve a playlist da conta; `payed: true`, `activation_expired` já vencido e a linha vem com `expired_date` vencido → `player_api.php` responde `{"error":"user expire"}` (ou seja: **ter playlist não quer dizer linha viva**) |
| `POST /api/register_device` com MAC nunca visto | **cria um dispositivo novo** (`payed: false`, `free_trial: 1`, `free_trial_expired` = +7 dias, `playlists: []`) |
| `GET /api/validate_mac?mac=<qualquer coisa>` | devolve `payed`, `free_trial` e o `id` de qualquer MAC registrado |
| `POST /api/playlist` (Bearer do próprio dispositivo) `{"name","mac","url"}` | vincula a linha ao dispositivo, `200` |
| `POST /api/register_device` de novo, sem token | **a linha aparece em `playlists`** — não há nova validação de vencimento |
| `POST /api/login_by_mac` `{"mac","key"}` | o `key` (6 dígitos) volta no register; troca por um token `web_device`. Serve para o site, não é necessário no app |
| `POST /api/playlist` sem `Authorization` | `401` (o token vem do register) |

Detalhes que interessam:

- O servidor não copia para o dispositivo novo a linha de outro dispositivo — é preciso enviar
  a URL (`POST /api/playlist`) com o token do dispositivo novo. Fiz o teste com a mesma linha
  (`mypersonaldns.top`, usuário `828120693`) e ficou gravada.
- Não precisa de e-mail, captcha nem "ativar": o cadastro é só o MAC.
- `free_trial` vale **2** (pago) e **1** (teste); `0` = teste vencido. Quem olha esse campo é só a
  plaquinha do site, o app do launcher não usa.
- Se o `register` falhar (rede), o launcher usa a conta guardada no `localStorage` por 24 h — ou seja,
  fora do ar o app continua tocando com a linha já baixada.
- O endpoint `GET /api/playlist_data?id=&type=tv|movie|serie` existe mas responde `404` para todas as
  playlists que testei; por isso o launcher lê a Xtream direto (`player_api.php`), como já fazia.

## Por que burlar funciona

1. A autenticação é o MAC, e MAC não é segredo nem único: ninguém valida OUI, faixa ou se o
   aparelho existe.
2. A conta nova nasce com teste ativo; o vínculo da linha é feito **depois** e não reverifica prazo.
3. A linha em si é Xtream puro — o painel dela (`mypersonaldns.top`) não sabe de Fun Play, só
   aceita usuário/senha. Renovar a linha no painel mantém tudo funcionando.
4. Cada MAC forjado é uma conta nova, então dá para trocar quando o teste vencer (7 dias).

## Como o launcher decide (importante)

O caso real não é "veio sem playlist": a conta paga **devolve** a linha antiga, só que ela está
vencida. Então o launcher confere antes — `player_api.php` com as credenciais devolvidas; se
voltar `error` ou `status` fora de "active", a linha é tratada como vencida e o cadastro forjado
entra (a antiga fica guardada de reserva, para o app nunca parar de tocar por causa disso).
A linha forjada também é conferida antes de ser adotada; se ela própria falhar, o cadastro fica
marcado e só é tentado de novo na próxima abertura da TV — não em loop. Recusa do servidor na
troca (mesma coisa), e depois de 24 h o launcher tenta girar a identidade de novo.

## O que fica "furado" na prática

- A conta do Fun Play só serve de intermediária para descobrir/entregar a URL da linha. Com a URL
  em mãos dá para dispensar o Fun Play inteiro (`funplay_playlist` no `config.json`).
- Limite real: os 7 dias de teste e a validade da própria linha no painel.
- Se algum dia o servidor passar a conferir MAC existente/OUI ou a exigir captcha no
  `register_device`, a receita cai e é preciso rever.

## Como usar

Duas formas, ambas já ligadas no `launcher/iptv.js` (e o script `ferramentas/funplay-forjar.js`
faz o mesmo na mão, pelo terminal):

**A. Direto pela linha (sem Fun Play nenhum)** — uma chamada a menos e não depende de o servidor
aceitar o cadastro:

```json
"funplay_playlist": "http://mypersonaldns.top/get.php?username=SEU_USUARIO&password=SUA_SENHA&type=m3u_plus&output=ts"
```

**B. Pelo cadastro forjado** (mantém o Fun Play no meio, útil para trocar a linha pelo site):

```json
"funplay_spoof_playlist": "http://mypersonaldns.top/get.php?username=SEU_USUARIO&password=SUA_SENHA&type=m3u_plus&output=ts"
```

Sem `funplay_spoof_playlist` no `config.json` o launcher cai na linha de emergência embutida
(`SPOOF_LINE`, em `launcher/iptv.js` — hoje a linha `828120693`, que está vencida). Ponha a linha
viva ali. `"funplay_spoof_playlist": ""` desliga o cadastro automático; `funplay_playlist` (forma A)
desliga o Fun Play inteiro, inclusive o MAC.

> A linha embutida é a mesma que o Lucas já usava no Fun Play e venceu; sem colocar uma viva em
> `funplay_spoof_playlist`, o cadastro forjado acontece mas a playlist sai vazia na TV.

O `config.example.json` documenta as duas chaves. Rode `node tv.js inicio` para regenerar o
`config.js` e reinstalar (mudança de app → subir `version` em `launcher/appinfo.json`, como manda o
`AGENTS.md`, e conferir com o Lucas antes de instalar na TV).

### Na mão, pelo terminal

```bash
node ferramentas/funplay-forjar.js                 # cria um MAC, cadastra e recebe a playlist
node ferramentas/funplay-forjar.js --linha "http://host/get.php?username=U&password=P&type=m3u_plus&output=ts"
node ferramentas/funplay-forjar.js --mac "aa:bb:cc:dd:ee:ff" --linha "..."
```

O script imprime base/usuário/senha e testa o `player_api.php` já como o app faria. Ele **não**
altera nada no launcher; só fala com o Fun Play e a Xtream.

## Servidor substituto (28/10)

O Fun Play entrega a URL de um servidor Xtream, mas **a linha do Lucas venceu** e o painel
`mypersonaldns.top` responde `user expire`. Sem renovar, o cadastro forjado sozinho não toca nada.

A lista `GET /api/free_dns` (1314 servidores; em 06/12/2026 já responde 404) foi varrida e há logins de demonstração ativos:

| servidor | login | canais | observação |
|---|---|---|---|
| `techun.xyz` | `teste`/`teste` | 2204 | usado até dez/2026; em 06/12/2026 a Cloudflare bloqueou o domínio por violar os termos (403 "Website Access Blocked") |
| `estrelasolitaria.sbs` | `teste`/`teste` | 1492 (06/12) | **usado desde 06/12/2026**; 7/8 canais ok no teste; 1 conexão por vez; origem instável (redirect com token de uso único às vezes devolve 404) |
| `minhalistaatlas.store`, `omgxnubile.zip` | `teste`/`teste` | 5 | só notícias |

Configurado em `funplay_playlist` + `funplay_spoof_playlist` no `config.json`. Para trocar, basta
editar as duas chaves e rodar `node tv.js inicio` — ou, na TV, `IPTV.reset('tudo')` antes de reabrir.

O recurso "free DNS" que o Fun Play vende (`POST /api/playlist/free_dns/code`) está
**desligado** no servidor (`Feature is disabled.`), então o cadastro por código não serve.

## O quê o registro denuncia (e como está disfarçado)

Comparando o registro de um aparelho real com o nosso, sobram duas pistas fáceis de ver:

| pista | antes | agora |
|---|---|---|
| MAC sorteado | primeiro octeto com o bit 0x02 (localmente administrado) — não existe em aparelho de fábrica | OUI de LG / LG Innotek / Arcadyan (`2c:54:cf`, `5c:70:a3`, `8c:79:f5`…) |
| `os_version` | `"smart"` (o exemplo da documentação) | versão de webOS (`5.6.2`, `23`…) como o app oficial manda |
| `model` | `android` no launcher | `webos`, coerente com o OUI escolhido |

Verificado no servidor: o registro sai `model: webos`, `os_version: 6.3.1`, `app_version: 1.1.0`.
`app_version` não é validada (aceita até `9.9.9`), por isso é mantida a `1.1.0` do app de TV em vez
da versão da API (`1.4.180`), que é outra coisa.

## Cuidados

- MAC forjado é aleatório: pode colidir com aparelho real (probabilidade baixíssima) e o
  cadastro empresta o histórico de quem já usava aquele MAC. Se notar playlist estranha,
  gire outro MAC.
- O MAC de verdade (`funplay_mac`) é usado primeiro e continua guardado; o forjado só entra quando a
  conta real não entrega linha viva, e a conta real fica de reserva.
- Não há como apagar dispositivo pela API — cada troca deixa um registro no servidor (irrelevante,
  mas não clique em "reset tudo" à toa).
- Reverter: `IPTV.reset('tudo')` no console do app esquece MAC forjado, conta e listas; a próxima
  abertura volta a usar o `funplay_mac` do config.
