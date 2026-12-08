#!/bin/zsh
# Monitor ao vivo: cada comando com timestamp + tráfego da TV (só enquanto um comando roda).
cd "$(dirname "$0")/logs" 2>/dev/null || { mkdir -p "$(dirname "$0")/logs"; cd "$(dirname "$0")/logs"; }
touch commands.log events.log
echo "Monitorando TV LG — Ctrl+C para sair"
tail -n 0 -F commands.log events.log | sed -u \
  -e 's/^==> commands.log <==$/--- comandos ---/' \
  -e 's/^==> events.log <==$/--- tráfego da TV ---/'
