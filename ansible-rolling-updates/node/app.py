"""A service whose requests take 0.4 s. It reads its version once, when it starts."""
import socket, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = open('/usr/share/zlab-app/version').read().strip()


class App(BaseHTTPRequestHandler):
    def answer(self):
        body = f'{socket.gethostname()} {VERSION}\n'.encode()
        self.send_response(200)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    do_GET = answer

    def do_POST(self):
        time.sleep(0.4)
        self.answer()

    def log_message(self, *args):
        pass


ThreadingHTTPServer(('', 8080), App).serve_forever()
