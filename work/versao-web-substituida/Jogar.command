#!/bin/zsh
cd "${0:A:h}"
if command -v python3 >/dev/null 2>&1; then
  exec python3 server.py
fi
osascript -e 'display dialog "Este jogo precisa do Python 3 para iniciar o servidor local. Instale o Python 3 em python.org e tente novamente." buttons {"OK"} default button "OK"'
