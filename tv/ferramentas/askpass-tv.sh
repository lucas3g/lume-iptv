#!/bin/sh
# Devolve a senha da chave SSH da TV (vem do tv.js por variável de ambiente; nunca fica em disco).
printf "%s\n" "$TV_KEY_PASS"
