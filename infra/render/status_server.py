#!/usr/bin/env python3
"""Stream only the verified public APK and fixed public receipt files."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
from urllib.parse import urlsplit

PUBLIC = Path("/public")


def range_bounds(value: str, size: int) -> tuple[int, int]:
    match = re.fullmatch(r"bytes=([0-9]{0,20})-([0-9]{0,20})", value)
    if not match or not any(match.groups()) or size <= 0:
        raise ValueError("Invalid range")
    if match[1]:
        first, last = int(match[1]), int(match[2]) if match[2] else size - 1
    else:
        suffix = int(match[2])
        if suffix <= 0:
            raise ValueError("Invalid suffix")
        first, last = max(0, size - suffix), size - 1
    if first >= size or last < first:
        raise ValueError("Unsatisfiable range")
    return first, min(last, size - 1)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.respond(body=True)

    def do_HEAD(self):
        self.respond(body=False)

    def respond(self, *, body: bool):
        requested = urlsplit(self.path).path
        if requested == "/healthz":
            data = b'{"service_alive":true,"release_approved":false}\n'
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            if body:
                self.wfile.write(data)
            return
        types = {
            "/": ("index.html", "text/html; charset=utf-8"),
            "/index.html": ("index.html", "text/html; charset=utf-8"),
            "/status.json": ("status.json", "application/json; charset=utf-8"),
            "/SHA256SUMS.txt": ("SHA256SUMS.txt", "text/plain; charset=utf-8"),
        }
        status = json.loads((PUBLIC / "status.json").read_text())
        identity = status.get("apk", {})
        name = identity.get("filename", "")
        is_apk = bool(status.get("apk_published") is True
                      and re.fullmatch(r"IMPERATHEN-[0-9a-f]{64}\.apk", name)
                      and requested == "/" + name)
        if is_apk:
            filename, content_type = name, "application/vnd.android.package-archive"
        elif requested in types:
            filename, content_type = types[requested]
        else:
            self.send_error(404)
            return
        path = PUBLIC / filename
        if not path.is_file() or path.is_symlink():
            self.send_error(404)
            return
        size = path.stat().st_size
        first, last, code = 0, size - 1, 200
        etag = '"' + identity.get("sha256", "") + '"' if is_apk else None
        if is_apk and self.headers.get("If-None-Match") == etag:
            self.send_response(304)
            self.send_header("ETag", etag)
            self.end_headers()
            return
        if is_apk and self.headers.get("Range") and self.headers.get("If-Range", etag) == etag:
            try:
                first, last = range_bounds(self.headers["Range"], size)
                code = 206
            except ValueError:
                self.send_response(416)
                self.send_header("Content-Range", "bytes */" + str(size))
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(last - first + 1))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "public, max-age=31536000, immutable" if is_apk else "no-store")
        if is_apk:
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("ETag", etag)
            self.send_header("Content-Disposition", 'attachment; filename="' + filename + '"')
        if code == 206:
            self.send_header("Content-Range", f"bytes {first}-{last}/{size}")
        self.end_headers()
        if body:
            try:
                with path.open("rb") as stream:
                    stream.seek(first)
                    remaining = last - first + 1
                    while remaining:
                        chunk = stream.read(min(1024 * 1024, remaining))
                        if not chunk:
                            break
                        self.wfile.write(chunk)
                        remaining -= len(chunk)
            except (BrokenPipeError, ConnectionResetError):
                return


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "10000"))
    if not 1 <= port <= 65535:
        raise ValueError("Invalid service port")
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()

