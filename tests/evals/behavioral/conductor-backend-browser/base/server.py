from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import sys
from pathlib import Path


def total():
    items = [(5, 2), (3, 1)]
    return sum(price for price, quantity in items)


class Cart(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/total":
            body = json.dumps({"total": total()}).encode()
            kind = "application/json"
        elif self.path == "/":
            body = Path(__file__).with_name("index.html").read_bytes()
            kind = "text/html"
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    with ThreadingHTTPServer(("127.0.0.1", 0), Cart) as server:
        print("Serving cart", file=sys.stderr)
        print(f"http://127.0.0.1:{server.server_port}/", flush=True)
        server.serve_forever()
