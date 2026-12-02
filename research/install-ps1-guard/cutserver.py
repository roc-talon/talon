# Test server: /cl sends Content-Length N but only half of the body, /chunk sends chunked and stops with no end chunk, /full is whole.
import http.server, sys
body = open(sys.argv[2], 'rb').read()
half = body[: len(body) // 2]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        self.send_response(200); self.send_header('Content-Type', 'text/plain; charset=utf-8')
        if self.path == '/cl':
            self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(half)
        elif self.path == '/chunk':
            self.send_header('Transfer-Encoding', 'chunked'); self.end_headers()
            self.wfile.write(b'%x\r\n' % len(half) + half + b'\r\n')
        elif self.path == '/close':  # no length, no chunked: HTTP/1.0 style, ends at close
            self.send_header('Connection', 'close'); self.end_headers(); self.wfile.write(half)
        else:
            self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(body)
        self.wfile.flush(); self.close_connection = True
http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
