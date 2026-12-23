import ctypes
import errno
import os
import re
import selectors
import socketserver
from pathlib import Path


def restrict_ipc():
    lib = ctypes.CDLL("libseccomp.so.2")
    lib.seccomp_init.restype = ctypes.c_void_p
    policy = ctypes.c_void_p(lib.seccomp_init(0x7FFF0000))
    if not policy:
        raise RuntimeError("seccomp 初始化失败")
    for name in (
        b"socket",
        b"ptrace",
        b"process_vm_readv",
        b"process_vm_writev",
        b"pidfd_getfd",
        b"shmget",
        b"msgget",
        b"semget",
        b"unshare",
        b"setns",
    ):
        number = lib.seccomp_syscall_resolve_name(name)
        if number < 0 or lib.seccomp_rule_add(policy, 0x50000 | errno.EPERM, number, 0):
            raise RuntimeError("seccomp 规则失败")
    if lib.seccomp_load(policy):
        raise RuntimeError("seccomp 安装失败")


class Listener(socketserver.ForkingMixIn, socketserver.UnixStreamServer):
    pass


class Session(socketserver.StreamRequestHandler):
    rbufsize = 0

    def handle(self):
        self.connection.settimeout(5)
        token = self.rfile.readline(34)
        if not re.fullmatch(rb"[a-f0-9]{32}\n", token):
            return
        self.connection.settimeout(None)
        os.dup2(self.connection.fileno(), 0)
        os.dup2(self.connection.fileno(), 1)
        restrict_ipc()
        os.chroot(self.server.root)
        os.chdir("/")
        os.setgroups([])
        os.setgid(1001)
        os.setuid(self.server.uid)
        os.chdir("/workspaces/" + self.server.workspace)
        os.execve(
            "/runner/pi-env",
            ["pi-env", "serve", "--token", token.strip().decode()],
            {"HOME": "/tmp", "PATH": "/usr/local/bin:/usr/bin:/bin", "LANG": "C.UTF-8"},
        )


os.umask(0o007)
selector = selectors.DefaultSelector()
for uid, workspace in enumerate(sorted(Path("/jails").glob("*/workspaces/*")), 1000):
    root = workspace.parent.parent
    if not (root / "runner/pi-env").is_file() or not (root / "usr/bin").is_dir():
        raise RuntimeError("Missing runner environment")
    path = Path("/ipc") / (workspace.name + ".sock")
    path.unlink(missing_ok=True)
    listener = Listener(str(path), Session)
    listener.root, listener.uid = root, uid
    listener.workspace = workspace.name
    selector.register(listener, selectors.EVENT_READ)

while True:
    for key, _ in selector.select(1):
        key.fileobj.handle_request()
    for key in selector.get_map().values():
        key.fileobj.service_actions()
