"""Serve the latest Godot export locally, including at /ring/."""

from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


WEB_ROOT = Path(__file__).resolve().parents[1] / "build" / "web"


class GameHandler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def send_head(self):
        # A separate path also gives Godot's .pck, .js and .wasm fresh URLs.
        if self.path.startswith("/ring/"):
            self.path = self.path[len("/ring"):]
        return super().send_head()


if __name__ == "__main__":
    if not (WEB_ROOT / "index.pck").is_file():
        raise SystemExit("Export the Godot Web preset first.")
    handler = partial(GameHandler, directory=str(WEB_ROOT))
    with ThreadingHTTPServer(("127.0.0.1", 8713), handler) as server:
        server.serve_forever()
