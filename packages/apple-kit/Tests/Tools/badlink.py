#!/usr/bin/env python3
"""Range-capable static file server that imitates a bad link, for exercising
the rig's stall accounting, the tuned-mpv fallback and, later, the
bridge's watchdog. Synthetic: it tests mechanics, never how a real link
hangs.

  python3 packages/apple-kit/Tests/Tools/badlink.py DIR --port 8766 --mbps 12 --outage 8 --every 25

Five faults, each a window of wall-clock time (the last a number of
requests):

  outage   the path is down: nothing is sent on any connection, old or new
           (a new connection is accepted by the kernel and then gets no
           response headers either).
  hang     the connections open when the window starts go silent; a
           connection opened during the window is served normally. This is
           "one connection hung while the path still works".
  trickle  every connection sends at BPS bytes per second — under the
           downloader's hang threshold (64 KB in 5 s = 12.8 kB/s) when BPS
           is a few hundred, yet never fully silent.
  sources  (one-shot only) the server has the file only up to byte FROM:
           bytes before FROM are served, and a response that reaches FROM
           goes silent there (its headers are sent). This is "the server is
           waiting on the sources": a replacement at the download position
           stays silent while a probe for old bytes is answered. It runs
           beside the other three, not instead of them.
  swap     (one-shot only) every file request is answered with another file
           of DIR: in its place (same URL, another size), or, with
           redirect=1, by a 302 to it. The second is what a server does
           that answers with a clip of its own in place of a file it
           cannot give: a redirect to that clip. Open responses are not
           touched: pair it with a hang to make the client reconnect into
           it.
  answer   (one-shot only) the next COUNT file requests that are no probe's
           are answered with STATUS, a Retry-After where one is named, and
           BODY: a server that says in words why it has no bytes. With
           held=1 the body is left unfinished and the connection open.

Encrypted as well, where it is asked to be: `--tls PORT --shows PEM` serves
the same files under the same faults on a second port, showing the
certificate in PEM (its key in the same file). `another`, one-shot, has it
show the one of `--other PEM` for a while: another server at its address.

Periodic (one fault per run; the window is the END of every --every period):

  --outage N --every M
  --hang N --every M
  --trickle BPS --for N --every M

One-shot, while it runs (a run of the tuned-mpv fallback is given its fault
only once >= 10 min are ahead, which only the player knows):

  curl 'http://HOST:PORT/_badlink/hang?secs=30'
  curl 'http://HOST:PORT/_badlink/trickle?bps=300&secs=30'
  curl 'http://HOST:PORT/_badlink/outage?secs=120'
  curl 'http://HOST:PORT/_badlink/sources?from=500000000&secs=60'
  curl 'http://HOST:PORT/_badlink/swap?to=other.mkv&secs=30'
  curl 'http://HOST:PORT/_badlink/swap?to=videos/refused.mp4&secs=30&redirect=1'
  curl 'http://HOST:PORT/_badlink/answer?status=503&count=2&after=5&body=later'
  curl 'http://HOST:PORT/_badlink/another?secs=30'
  curl 'http://HOST:PORT/_badlink/clear'
  curl 'http://HOST:PORT/_badlink/status'

The control path answers at once, whatever fault is active. It is open to
anyone who can reach the port: bind --host 0.0.0.0 only on a LAN you trust.

`--probe PATH` answers that path with a tiny JSON body when DIR has no such
file, so that a prober that opens a fresh connection every second can aim at
this server: it gets through a hang, and times out in an outage.
"""
import argparse
import http.server
import json
import os
import re
import ssl
import sys
import threading
import time
import urllib.parse

args = None
START = time.monotonic()
CHUNK = 64 * 1024

_lock = threading.Lock()
# The one-shot fault: {"kind", "start", "end", "bps"} in monotonic seconds.
_oneshot = None
# The one-shot wait on the sources: {"from", "end"}; bytes at or past "from" are held.
_sources = None
# The one-shot swap: {"to" (a URL path), "end", "redirect"}.
_swap = None
# The one-shot answer: {"status", "left", "after", "body"}.
_answer = None
# Until when the encrypted port shows the other certificate.
_another = 0.0


def log(text: str) -> None:
    sys.stderr.write(f"{time.strftime('%H:%M:%S')} +{time.monotonic() - START:7.1f}s {text}\n")
    sys.stderr.flush()


def periodic_kind():
    if args.outage > 0:
        return "outage", args.outage
    if args.hang > 0:
        return "hang", args.hang
    if args.trickle > 0:
        return "trickle", args.trickle_for
    return None, 0


def fault(now: float):
    """The active fault as (kind, window_start, bps), or (None, 0, 0)."""
    with _lock:
        one = _oneshot
    if one and one["start"] <= now < one["end"]:
        return one["kind"], one["start"], one["bps"]
    kind, length = periodic_kind()
    if kind and args.every > 0:
        elapsed = now - START
        into = elapsed % args.every
        if into >= args.every - length:
            return kind, now - (into - (args.every - length)), args.trickle
    return None, 0.0, 0.0


def sources_from(now: float):
    """The first byte the server "does not have yet", or None."""
    with _lock:
        sw = _sources
    return sw["from"] if sw and now < sw["end"] else None


def swap_now(now: float):
    """The active swap, or None."""
    with _lock:
        sw = _swap
    return sw if sw and now < sw["end"] else None


def answer_now():
    """The answer this request gets in place of the file, or None."""
    with _lock:
        if not _answer or _answer["left"] <= 0:
            return None
        _answer["left"] -= 1
        return dict(_answer)


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def __init__(self, *a, **kw):
        super().__init__(*a, directory=args.dir, **kw)

    def setup(self):
        super().setup()
        self.accepted_at = time.monotonic()
        self.due = 0.0  # when the next piece may go out
        self.sent = 0   # bytes written on this connection

    def handle(self):
        try:
            super().handle()
        except (ConnectionResetError, BrokenPipeError, TimeoutError):
            pass  # the peer went away between requests

    def log_message(self, fmt, *a):
        pass

    # --- fault application -------------------------------------------------

    def blocked(self) -> bool:
        """True while this connection must send nothing."""
        kind, started, _ = fault(time.monotonic())
        if kind == "outage":
            return True
        return kind == "hang" and self.accepted_at < started

    def hold_while_blocked(self) -> None:
        while self.blocked():
            time.sleep(0.05)

    def send_paced(self, data: bytes) -> bool:
        """Sends `data` under whatever fault is active. False once the peer
        has gone."""
        view = memoryview(data)
        try:
            while view:
                if self.blocked():
                    self.hold_while_blocked()
                    self.due = 0.0
                kind, _, bps = fault(time.monotonic())
                if kind == "trickle" and bps > 0:
                    # Small pieces, so the wire never carries a burst that
                    # would beat the threshold.
                    piece = view[: max(1, min(len(view), int(bps / 10) or 1))]
                    rate = bps
                else:
                    piece = view[:CHUNK]
                    rate = args.mbps * 1e6 / 8
                # Paced against a schedule, not by sleeping per piece: sleep
                # overshoot would otherwise make the cap ~10 % low. The
                # schedule restarts after a fault or a stall of the peer, so
                # lost time is never made up in a burst.
                now = time.monotonic()
                if self.due < now - 0.5:
                    self.due = now
                elif self.due > now:
                    time.sleep(self.due - now)
                self.wfile.write(piece)
                self.sent += len(piece)
                self.due += len(piece) / rate
                view = view[len(piece):]
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            return False
        return True

    # --- routes --------------------------------------------------------------

    def control(self, parsed) -> None:
        global _oneshot, _sources, _swap, _answer, _another
        action = parsed.path[len("/_badlink/"):]
        q = urllib.parse.parse_qs(parsed.query)
        now = time.monotonic()
        try:
            if action in ("outage", "hang", "trickle"):
                secs = float(q["secs"][0])
                bps = float(q.get("bps", ["300"])[0]) if action == "trickle" else 0.0
                if secs <= 0 or (action == "trickle" and bps <= 0):
                    raise ValueError("secs and bps must be positive")
                with _lock:
                    _oneshot = {"kind": action, "start": now, "end": now + secs, "bps": bps}
                log(f"one-shot {action} for {secs:g}s" + (f" at {bps:g} B/s" if bps else ""))
            elif action == "sources":
                secs = float(q["secs"][0])
                first = int(q["from"][0])
                if secs <= 0 or first < 0:
                    raise ValueError("secs must be positive and from non-negative")
                with _lock:
                    _sources = {"from": first, "end": now + secs}
                log(f"one-shot wait on the sources for {secs:g}s from byte {first}")
            elif action == "swap":
                secs = float(q["secs"][0])
                to = "/" + q["to"][0].lstrip("/")
                if secs <= 0 or not os.path.isfile(self.translate_path(to)):
                    raise ValueError("secs must be positive and to a file of the served directory")
                redirect = q.get("redirect", ["0"])[0] == "1"
                with _lock:
                    _swap = {"to": to, "end": now + secs, "redirect": redirect}
                log(f"one-shot swap for {secs:g}s: every file request "
                    + (f"is redirected to {to}" if redirect else f"is answered with {to}"))
            elif action == "answer":
                status, count = int(q["status"][0]), int(q["count"][0])
                if not 200 <= status <= 599 or count <= 0:
                    raise ValueError("status must be one of HTTP's and count positive")
                with _lock:
                    _answer = {"status": status, "left": count, "after": q.get("after", [None])[0],
                               "body": q.get("body", [""])[0], "held": q.get("held", ["0"])[0] == "1"}
                log(f"one-shot answer {status} to the next {count} request(s)")
            elif action == "another":
                secs = float(q["secs"][0])
                if secs <= 0 or not args.other:
                    raise ValueError("secs must be positive, and --other given")
                with _lock:
                    _another = now + secs
                log(f"another server's certificate for {secs:g}s")
            elif action == "clear":
                with _lock:
                    _another = 0.0
                    _answer = None
                    _oneshot = None
                    _sources = None
                    _swap = None
                log("one-shot cleared")
            elif action != "status":
                raise ValueError(f"unknown action {action!r}")
        except (KeyError, ValueError, IndexError) as e:
            self.reply_json(400, {"error": str(e)})
            return
        kind, started, bps = fault(now)
        body = {"fault": kind, "bps": bps or None, "uptime": round(now - START, 1)}
        with _lock:
            if _oneshot and _oneshot["end"] > now:
                body["oneshot_left"] = round(_oneshot["end"] - now, 1)
            if _sources and _sources["end"] > now:
                body["sources_from"] = _sources["from"]
                body["sources_left"] = round(_sources["end"] - now, 1)
            if _swap and _swap["end"] > now:
                body["swap_to"] = _swap["to"]
                body["swap_redirect"] = _swap["redirect"]
                body["swap_left"] = round(_swap["end"] - now, 1)
        self.reply_json(200, body)

    def reply_json(self, code: int, body) -> None:
        data = (json.dumps(body) + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        parsed = urllib.parse.urlsplit(self.path)
        if parsed.path.startswith("/_badlink/"):
            self.control(parsed)
            return

        # A probe asks for what the client has already: it is served.
        if not self.headers.get("User-Agent", "").endswith("-probe"):
            answer = answer_now()
            if answer:
                body = answer["body"].encode()
                head = [f"HTTP/1.1 {answer['status']} Said", "Content-Type: application/json", f"Content-Length: {len(body) + (100 if answer['held'] else 0)}"]
                if answer["after"] is not None:
                    head.append(f"Retry-After: {answer['after']}")
                if args.verbose:
                    log(f"GET {parsed.path} answered {answer['status']}")
                self.send_paced("\r\n".join(head + ["", ""]).encode() + body)
                if answer["held"]:
                    time.sleep(20)
                    self.close_connection = True
                return

        path = self.translate_path(parsed.path)
        swap = swap_now(time.monotonic())
        if swap and parsed.path not in (swap["to"], args.probe):
            if swap["redirect"]:
                if args.verbose:
                    log(f"GET {parsed.path} redirected to {swap['to']}")
                self.send_paced(f"HTTP/1.1 302 Found\r\nLocation: {swap['to']}\r\n"
                                "Content-Length: 0\r\n\r\n".encode())
                return
            path = self.translate_path(swap["to"])
        if not os.path.isfile(path):
            if args.probe and parsed.path == args.probe:
                # The prober's target: tiny, but subject to the active fault.
                body = b'{"id":"badlink"}\n'
                head = (b"HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
                        b"Content-Length: " + str(len(body)).encode() + b"\r\n\r\n")
                self.send_paced(head + body)
                return
            self.hold_while_blocked()
            self.send_error(404)
            return

        size = os.path.getsize(path)
        start, end = 0, size - 1
        status = 200
        m = re.match(r"bytes=(\d*)-(\d*)", self.headers.get("Range", ""))
        if m and (m.group(1) or m.group(2)):
            if m.group(1):
                start = int(m.group(1))
                end = min(int(m.group(2)), size - 1) if m.group(2) else size - 1
            else:
                start = max(0, size - int(m.group(2)))
            if start >= size or end < start:
                self.hold_while_blocked()
                self.send_response(416)
                self.send_header("Content-Range", f"bytes */{size}")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            status = 206

        # Headers go through the fault too: a dead path answers nothing.
        head = [f"HTTP/1.1 {status} {'Partial Content' if status == 206 else 'OK'}"]
        if status == 206:
            head.append(f"Content-Range: bytes {start}-{end}/{size}")
        head += ["Accept-Ranges: bytes",
                 f"Content-Type: {self.guess_type(path)}",
                 f"Content-Length: {end - start + 1}", "", ""]
        if args.verbose:
            log(f"GET {parsed.path} {start}-{end} from {self.client_address[0]}:{self.client_address[1]}")
        if not self.send_paced("\r\n".join(head).encode()):
            return

        before = self.sent
        with open(path, "rb") as f:
            f.seek(start)
            left = end - start + 1
            pos = start
            while left > 0:
                data = f.read(min(CHUNK, left))
                if not data:
                    break
                # A wait on the sources: serve what lies before its first byte, then
                # hold this response until the wait is over.
                first = sources_from(time.monotonic())
                if first is not None and pos + len(data) > first:
                    keep = max(0, first - pos)
                    if keep and not self.send_paced(data[:keep]):
                        break
                    self.wfile.flush()
                    while sources_from(time.monotonic()) is not None:
                        time.sleep(0.05)
                    data = data[keep:]
                    pos += keep
                    left -= keep
                    self.due = 0.0
                    if not data:
                        continue
                if not self.send_paced(data):
                    break
                pos += len(data)
                left -= len(data)
        if args.verbose:
            sent = self.sent - before
            log(f"closed {parsed.path} from {start}: {sent} of {end - start + 1} bytes sent"
                f" ({self.client_address[0]}:{self.client_address[1]})")


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True
    # A probe a second for an hour must not run the listen queue dry.
    request_queue_size = 128


class Encrypted(Server):
    """The same, over TLS. The handshake is made by the connection's own
    thread, at its first read: one that is slow holds up no other."""

    def __init__(self, address, shows, other):
        super().__init__(address, Handler)
        self.own, self.other = self.context(shows), self.context(other) if other else None

    @staticmethod
    def context(pem):
        made = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        made.load_cert_chain(pem)
        made.num_tickets = 0
        return made

    def get_request(self):
        conn, address = super().get_request()
        with _lock:
            other = self.other and time.monotonic() < _another
        context = self.other if other else self.own
        return context.wrap_socket(conn, server_side=True, do_handshake_on_connect=False), address

    def handle_error(self, request, client_address):
        pass  # a client that does not take the certificate ends the handshake


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("dir")
    p.add_argument("--host", default="127.0.0.1",
                   help="address to bind; 0.0.0.0 for the Apple TV (default 127.0.0.1)")
    p.add_argument("--port", type=int, default=8766)
    p.add_argument("--mbps", type=float, default=12, help="rate cap per connection outside a fault")
    p.add_argument("--outage", type=float, default=0, metavar="N", help="path down for N s every --every")
    p.add_argument("--hang", type=float, default=0, metavar="N",
                   help="open connections silent for N s every --every; new ones are served")
    p.add_argument("--trickle", type=float, default=0, metavar="BPS",
                   help="bytes per second during a trickle window (needs --for)")
    p.add_argument("--for", dest="trickle_for", type=float, default=0, metavar="N",
                   help="length of the trickle window in seconds")
    p.add_argument("--every", type=float, default=0, metavar="M", help="period of the fault, seconds")
    p.add_argument("--verbose", action="store_true", help="log each file request and its close")
    p.add_argument("--probe", metavar="PATH", help="a path answered with a tiny body, for a prober")
    p.add_argument("--tls", type=int, metavar="PORT", help="serve over TLS as well, on this port (needs --shows)")
    p.add_argument("--shows", metavar="PEM", help="the certificate shown there, and its key")
    p.add_argument("--other", metavar="PEM", help="the one shown while `another` is on")
    args = p.parse_args()

    chosen = [n for n, v in (("--outage", args.outage), ("--hang", args.hang), ("--trickle", args.trickle)) if v > 0]
    if len(chosen) > 1:
        p.error(f"one periodic fault per run, got {' and '.join(chosen)}; use /_badlink/ for sequences")
    if args.trickle > 0 and args.trickle_for <= 0:
        p.error("--trickle needs --for N")
    if args.trickle_for > 0 and args.trickle <= 0:
        p.error("--for needs --trickle BPS")
    kind, length = periodic_kind()
    if kind and args.every <= 0:
        p.error(f"--{kind} needs --every M")
    if kind and length >= args.every:
        p.error(f"the {kind} window ({length:g}s) must be shorter than --every ({args.every:g}s)")
    if args.mbps <= 0:
        p.error("--mbps must be positive")

    server = Server((args.host, args.port), Handler)
    if args.tls:
        encrypted = Encrypted((args.host, args.tls), args.shows, args.other)
        threading.Thread(target=encrypted.serve_forever, daemon=True).start()
    log(f"serving {args.dir} on {args.host}:{args.port} at {args.mbps:g} Mb/s"
        + (f", {kind} {length:g}s every {args.every:g}s" if kind else ", no periodic fault"))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
