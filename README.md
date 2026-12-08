<div align="center">

<img src="macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png" width="112" alt="Ícone do Lume IPTV" />

# Lume IPTV

**Sua playlist IPTV com cara de serviço de streaming — no iPhone, no Mac, no Windows e na TV LG.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-15%2B-111?logo=apple&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-✓-111?logo=apple&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-✓-0078D4?logo=windows&logoColor=white)
![webOS](https://img.shields.io/badge/LG%20webOS-5-A50034?logo=lg&logoColor=white)

</div>

---

## O que é

O Lume transforma uma lista IPTV (Xtream Codes ou M3U) em algo agradável de usar: TV ao vivo com guia de programação, filmes e séries com capa e sinopse, "continuar assistindo", favoritos e destaques do momento vindos do TMDB.

O projeto tem duas partes que compartilham a mesma identidade visual:

| | Onde roda | Feito com | Pasta |
|---|---|---|---|
| 📱💻 **App Lume IPTV** | iPhone, Mac, Windows (e Linux) | Flutter | raiz |
| 📺 **Início para TV** | TV LG webOS 5 | JavaScript puro (web app webOS) + CLI Node | [`tv/`](tv/) |

---

## 📱💻 App Lume IPTV

### Destaques

- **Listas Xtream e M3U** — cadastre quantas quiser e troque entre elas; a sincronização com o painel Fun Play também é suportada.
- **TV ao vivo** com guia (EPG) do painel ou de uma fonte externa quando o painel não tem grade, programa atual com barra de progresso e logos de reserva.
- **Filmes e séries** com página de detalhes, temporadas, episódios e retomada de onde parou.
- **Destaques do TMDB** cruzados com a sua playlist: só aparece o que dá para assistir.
- **Mini player ao vivo** no celular, que continua tocando enquanto você navega.
- **AirPlay e Picture-in-Picture** no iPhone (AVPlayer nativo), com media_kit como reserva para o que o AVPlayer não toca.
- **Teclado e controle** — tudo navegável com setas, Enter e Esc no desktop.

### Visual "Aurora"

Tema escuro quente — tinta, marfim e damasco, sem neon — com tipografia **Inter** e **Bricolage Grotesque**. As animações usam molas (pressionar, entrar, trocar de aba) e respeitam a opção *Reduzir movimento* do sistema.

| Celular | Mac | Windows |
|---|---|---|
| Barra de abas flutuante e mini player | Barra lateral de vidro flutuante | Barra lateral rente e barra de título no estilo Windows 11 |

### Arquitetura

Clean Architecture por feature, com **flutter_bloc** para estado e **get_it** para injeção de dependências.

```
lib/
├── core/            tema, animações, rede, DI, widgets comuns
└── features/
    ├── account/     listas, Xtream/M3U, Fun Play
    ├── catalog/     canais, filmes, séries, guia, detalhes
    ├── highlights/  destaques do TMDB
    ├── home/        telas principais (celular e desktop)
    ├── library/     favoritos, progresso, ajustes
    └── player/      motores de vídeo (media_kit / AVPlayer) e controles
```

### Rodando

```bash
flutter pub get
flutter run -d macos          # ou -d windows / -d linux
flutter test
```

**iPhone** — sempre em *release* (o build de debug no iOS só abre com o depurador conectado):

```bash
flutter build ios --release
xcrun devicectl device install app --device <UDID> build/ios/iphoneos/Runner.app
```

**Instalador do Mac (.dmg)**:

```bash
flutter build macos --release
# depois empacote build/macos/Build/Products/Release/iptv_player.app com hdiutil
```

> Os destaques precisam de uma chave grátis do [TMDB](https://www.themoviedb.org/settings/api), colada em **Ajustes › Destaques** (ou passada no build com `--dart-define=TMDB_KEY=...`).

---

## 📺 Início para TV LG

<p align="center">
  <img src="tv/divulgacao/1-inicio.png" width="49%" alt="Tela inicial na TV" />
  <img src="tv/divulgacao/2-filmes.png" width="49%" alt="Filmes na TV" />
</p>

Um app web para webOS que substitui a tela inicial da TV, sem root:

- **Para você** — destaques do momento só dos serviços instalados, marcando o que está na sua playlist.
- **Prateleira de apps** de vidro, com apps fixáveis, e uma gaveta com entradas HDMI, clima e cotações.
- **Menu IPTV e player embutido** — ao vivo com guia, lembretes de programas, filmes, séries e "continuar".
- **Protetor de tela** com as capas dos destaques, **tema claro/escuro** pelo pôr do sol e **timer para dormir**.

Tudo é controlado pelo `tv.js`, uma CLI que conversa com a TV pela rede local:

```bash
cd tv
npm ci
cp config.example.json config.json   # preencha cidade, chave do TMDB e a playlist
node tv.js pair                      # aceite o pedido na TV
node tv.js inicio                    # gera a configuração e instala o Início
node tv.js help                      # todos os comandos
```

O guia completo de uso está em [`tv/CHEATSHEET.md`](tv/CHEATSHEET.md), e o histórico do que foi alterado na TV (e como desfazer) em [`tv/PROPOSTA-E-DESFAZER.md`](tv/PROPOSTA-E-DESFAZER.md).

---

## 🔒 O que fica fora do git

Dados pessoais e segredos ficam só na máquina local:

- `tv/config.json` e o `tv/launcher/config.js` gerado a partir dele (contas e chaves)
- `tv/.keyfile*` (chave de pareamento com a TV)
- logs, backups e pacotes gerados (`tv/logs`, `tv/backup`, `tv/dist`, `build/`)

---

<div align="center">
<sub>Feito com carinho para assistir TV do jeito certo.</sub>
</div>
