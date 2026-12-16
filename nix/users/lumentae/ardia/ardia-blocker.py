#!/usr/bin/env python3
"""Local proxy for Ardia's Rust app layer: forwards everything except ardia.dev.

Ardia's app layer (libardia_app.so) sends its daily "opened today" ping to
https://ardia.dev/otel/v1/logs even with sharing off. It honours HTTPS_PROXY,
so a Flatpak override points it here. Requests to ardia.dev or any subdomain
are answered 403 and never leave the machine; all other hosts are tunnelled
through unchanged (HTTPS stays end-to-end encrypted, nothing is inspected).

Listens on 127.0.0.1 only. If this proxy isn't running, Ardia's app-layer
requests fail instead of going out directly.
"""
import asyncio
import os
import sys

LISTEN_HOST = "127.0.0.1"
LISTEN_PORT = int(os.environ.get("ARDIA_BLOCKER_PORT", "18080"))
BLOCKED = ("ardia.dev",)
VERBOSE = os.environ.get("ARDIA_BLOCKER_VERBOSE") == "1"


def is_blocked(host: str) -> bool:
    host = host.strip("[]").rstrip(".").lower()
    return any(host == d or host.endswith("." + d) for d in BLOCKED)


def log(msg: str) -> None:
    print(msg, file=sys.stderr, flush=True)


async def pipe(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


def split_host_port(hostport: str, default_port: int) -> tuple[str, int]:
    if hostport.startswith("["):  # [v6]:port
        host, _, rest = hostport[1:].partition("]")
        return host, int(rest[1:]) if rest.startswith(":") else default_port
    host, sep, port = hostport.rpartition(":")
    if sep and port.isdigit():
        return host, int(port)
    return hostport, default_port


async def handle(client_r: asyncio.StreamReader, client_w: asyncio.StreamWriter) -> None:
    try:
        head = await asyncio.wait_for(client_r.readuntil(b"\r\n\r\n"), 30)
    except Exception:
        client_w.close()
        return
    lines = head.decode("latin-1").split("\r\n")
    try:
        method, target, version = lines[0].split(" ", 2)
    except ValueError:
        client_w.close()
        return

    if method.upper() == "CONNECT":
        host, port = split_host_port(target, 443)
        rest = b""
    else:
        # Plain-HTTP proxy request with an absolute URI: http://host[:port]/path
        if not target.lower().startswith("http://"):
            client_w.write(b"HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\n\r\n")
            client_w.close()
            return
        hostport, _, path = target[7:].partition("/")
        host, port = split_host_port(hostport, 80)
        kept = [l for l in lines[1:] if l and not l.lower().startswith(("proxy-", "connection:"))]
        rest = (f"{method} /{path} {version}\r\n" + "\r\n".join(kept)
                + "\r\nConnection: close\r\n\r\n").encode("latin-1")

    if is_blocked(host):
        log(f"blocked {method} {host}:{port}")
        client_w.write(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        await client_w.drain()
        client_w.close()
        return

    try:
        up_r, up_w = await asyncio.wait_for(asyncio.open_connection(host, port), 20)
    except Exception as e:
        if VERBOSE:
            log(f"upstream failed {host}:{port}: {e}")
        client_w.write(b"HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        client_w.close()
        return

    if VERBOSE:
        log(f"allow {method} {host}:{port}")
    if rest:
        up_w.write(rest)
    else:
        client_w.write(b"HTTP/1.1 200 Connection Established\r\n\r\n")
    await asyncio.gather(pipe(client_r, up_w), pipe(up_r, client_w))


async def main() -> None:
    server = await asyncio.start_server(handle, LISTEN_HOST, LISTEN_PORT)
    log(f"ardia-blocker listening on {LISTEN_HOST}:{LISTEN_PORT}, blocking {', '.join(BLOCKED)}")
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
