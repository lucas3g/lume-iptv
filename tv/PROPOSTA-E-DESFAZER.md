# TV LG 55NANO81SNA — proposta de limpeza e como desfazer

Estado original salvo em `backup/2026-10-18T23-06-36-533Z/` (apps, launch points, serviços, rede) e `apps-antes.txt`.
O webOS não permite "desativar" apps. Tudo abaixo é feito por teclas reais do controle (você vê na TV) e é reversível.

## A. Desligar anúncios e rastreamento (menus da TV)
| Ajuste | Caminho | Novo valor | Desfazer |
|---|---|---|---|
| Promoção na Página Inicial | Configurações → Geral → Configurações da Página Inicial | Desligado | Ligar de novo |
| Recomendação de conteúdo | Configurações → Geral → Configurações adicionais | Desligado | Ligar de novo |
| LivePlus (reconhecimento do que passa na tela / ACR) | Configurações → Geral → Configurações adicionais → LivePlus | Desligado | Ligar de novo |
| Contratos do usuário: Informações de visualização, Publicidade baseada em interesses, Termos de voz | Configurações → Geral → Sobre a TV → Contratos do usuário | Discordar | Concordar de novo |
| DNS | Configurações → Conexão/Rede → Wi‑Fi/Cabo → Avançado → Editar → DNS manual | 94.140.14.14 (AdGuard; webOS não tem DNS privado/DoH) | Voltar para "Definir automaticamente" |

## B. Remover apps promocionais da LG (removíveis; reinstaláveis na LG Content Store)
- `webos.day` — LG Streaming Week
- `epoxyaisports` — LG Sports Playbook
- `com.twin.app.gamingportal` — LG Gaming Portal

Desfazer: LG Content Store → buscar o nome → Instalar.

## Não vou tocar
- Apps de provedores e TV ao vivo: Netflix, Prime Video, Disney+, HBO Max, Paramount+, Globoplay, SKY+, YouTube, LG Channels, Live TV, entradas HDMI
- Apps de sistema (Home, Configurações, teclado, entradas, Content Store) — o webOS nem permite
- Apps que eu não consigo identificar com segurança (Fun Play, Dream TV, XCloud TV, BOB Player, Watch TV, Quick Player Iptv) — você decide
- Spotify e Twitch — decisão sua

## Itens do seu pedido que não existem no webOS
- Escala de animação 0.5 → sem equivalente
- DNS privado `dns.adguard-dns.com` → substituído por DNS manual 94.140.14.14
- Desativar com `pm disable` → não existe; os apps de anúncio do sistema (`com.webos.app.adapp`, `adoverlay*`, `acr*`) são desligados pelos ajustes da tabela A
