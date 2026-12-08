#!/usr/bin/env python3
"""本地受控 HTTPS/HTTP 端点，供 remote-probe 做 TLS 负路径取证。

先用 ``make_certs.py`` 在 ``generated/`` 生成材料，再运行本脚本：

    python examples/remote-probe/local-certs/server.py

端口分配（仅监听 ``127.0.0.1``）：

- 18441：``good``，测试 CA 签发，SAN 含 127.0.0.1 / localhost，有效期正常；
- 18442：``self``，自签名自用；
- 18443：``mismatch``，SAN 只有 localhost，按 127.0.0.1 连接主机名不符；
- 18444：``expired``，有效期已过；
- 18080：明文 HTTP，``/ok`` 返回 200，``/500`` 返回 500。

所有 HTTPS 端点的 ``/ok`` 返回小 JSON；脚本不读写仓库其它目录，
私钥只从 ``generated/`` 读取，不通过网络发送。
"""

from __future__ import annotations

import http.server
import json
import os
import ssl
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
GEN_DIR = os.path.join(HERE, "generated")
HOST = "127.0.0.1"

HTTPS_PORTS: dict[int, tuple[str, str]] = {
    18441: ("good.pem", "good-key.pem"),
    18442: ("self.pem", "self-key.pem"),
    18443: ("mismatch.pem", "mismatch-key.pem"),
    18444: ("expired.pem", "expired-key.pem"),
}
HTTP_PORT = 18080


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "moon-facet-probe/1.0"

    def log_message(self, *_args: object) -> None:
        return

    def _send(self, code: int, payload: dict[str, object]) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802 - http.server 约定
        if self.path == "/500":
            self._send(500, {"error": "synthetic server error", "path": self.path})
        else:
            self._send(
                200,
                {"ok": True, "path": self.path, "port": self.server.server_address[1]},
            )


def _serve_http() -> None:
    httpd = http.server.ThreadingHTTPServer((HOST, HTTP_PORT), Handler)
    print(f"http  {HOST}:{HTTP_PORT}  /ok 200, /500 500")
    httpd.serve_forever()


def _serve_https(port: int, cert_file: str, key_file: str) -> None:
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(
        certfile=os.path.join(GEN_DIR, cert_file),
        keyfile=os.path.join(GEN_DIR, key_file),
    )
    httpd = http.server.ThreadingHTTPServer((HOST, port), Handler)
    httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    print(f"https {HOST}:{port}  {cert_file}")
    httpd.serve_forever()


def main() -> None:
    threads: list[threading.Thread] = []
    for port, (cert_file, key_file) in HTTPS_PORTS.items():
        t = threading.Thread(
            target=_serve_https, args=(port, cert_file, key_file), daemon=True
        )
        t.start()
        threads.append(t)
    http_thread = threading.Thread(target=_serve_http, daemon=True)
    http_thread.start()
    threads.append(http_thread)
    for t in threads:
        t.join()


if __name__ == "__main__":
    main()
