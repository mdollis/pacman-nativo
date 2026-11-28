#!/usr/bin/env python3
"""Servidor exclusivamente local, sem dependências externas."""
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import os, webbrowser
os.chdir(Path(__file__).resolve().parent)
class Handler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, '.mjs': 'text/javascript'}
    def log_message(self, *_): pass
    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()
with ThreadingHTTPServer(('127.0.0.1', 19800), Handler) as server:
    url = f'http://127.0.0.1:{server.server_port}/'
    print(f'PAC-MAN está pronto: {url}\nMantenha esta janela aberta. Para encerrar, pressione Control+C.', flush=True)
    if not os.environ.get("PACMAN_NO_OPEN"): webbrowser.open(url)
    try: server.serve_forever()
    except KeyboardInterrupt: print('\nAté a próxima partida!')
