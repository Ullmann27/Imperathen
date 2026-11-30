#!/usr/bin/env python3
"""Serve only the immutable bounded receipt and process liveness."""
from http.server import BaseHTTPRequestHandler, HTTPServer
import os
from pathlib import Path


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/healthz":
            data = b'{"service_alive":true,"release_approved":false}\n'
        elif self.path == "/status.json":
            data = Path("/public/status.json").read_bytes()
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "10000"))
    if not 1 <= port <= 65535:
        raise ValueError("Invalid service port")
    HTTPServer(("0.0.0.0", port), Handler).serve_forever()
