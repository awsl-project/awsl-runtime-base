import os
import socketserver
from pathlib import Path


class Connection(socketserver.StreamRequestHandler):
    rbufsize = 0

    def handle(self):
        self.connection.settimeout(5)
        token = self.rfile.readline(34).strip()
        if len(token) != 32 or token.strip(b"0123456789abcdef"):
            return
        self.connection.settimeout(None)
        os.dup2(self.connection.fileno(), 0)
        os.dup2(self.connection.fileno(), 1)
        os.chroot("/jail")
        os.chdir("/")
        os.setgroups([])
        os.setgid(1001)
        os.setuid(1000)
        os.chdir("/workspace")
        os.execve("/runner/pi-env", ["pi-env", "serve", "--token", token.decode()], {"HOME": "/tmp"})


os.umask(0o007)
path = Path("/ipc") / (os.environ["RUNNER_NAME"] + ".sock")
path.unlink(missing_ok=True)
with socketserver.ForkingUnixStreamServer(str(path), Connection) as server:
    server.serve_forever()
