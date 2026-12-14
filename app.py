"""Read-only API for the fictional build board."""

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import psycopg


class BuildBoardHandler(BaseHTTPRequestHandler):
    def send_json(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/healthz":
            self.send_json(200, {"status": "ok"})
            return
        if self.path not in {"/readyz", "/builds"}:
            self.send_json(404, {"error": "not found"})
            return

        try:
            with psycopg.connect(connect_timeout=2) as connection:
                if self.path == "/readyz":
                    connection.execute("SELECT build_id FROM builds LIMIT 1")
                    payload = {"status": "ready"}
                else:
                    rows = connection.execute(
                        "SELECT build_id, platform, status FROM builds ORDER BY build_id"
                    )
                    payload = {
                        "builds": [
                            {"id": build_id, "platform": platform, "status": status}
                            for build_id, platform, status in rows
                        ]
                    }
        except psycopg.Error as error:
            self.log_error("Database request failed (%s)", type(error).__name__)
            self.send_json(503, {"error": "database unavailable"})
            return

        self.send_json(200, payload)


if __name__ == "__main__":
    with ThreadingHTTPServer(("0.0.0.0", 8080), BuildBoardHandler) as server:
        server.serve_forever()
