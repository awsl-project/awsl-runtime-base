import asyncio
import json
import os
import re
import signal
import time
from pathlib import Path

socket = Path("/ipc/browser.sock")
binary = "/usr/local/bin/lightpanda"
tools = os.environ["BROWSER_TOOLS"].split(",")
limit = int(os.environ["CONCURRENCY"])
idle_seconds = int(os.environ["IDLE_SECONDS"])
slots = asyncio.Semaphore(limit)
pool_lock = asyncio.Lock()
sessions = {}
locks = {}


class Browser:
    def __init__(self, key):
        self.jar = Path("/cookies", key + ".json") if key else None
        self.proc = None
        self.idle_since = None
        self.ident = 0

    async def start(self):
        args = [binary, "mcp", "--tools", ",".join(tools), "--block-private-networks"]
        if self.jar:
            self.pending = self.jar.with_suffix(".tmp")
            self.pending.unlink(missing_ok=True)
            args.extend(["--cookie-jar", str(self.pending)])
            if self.jar.exists():
                args.extend(["--cookie", str(self.jar)])
        for cidr in filter(None, os.environ["PROXY_CIDRS"].split(",")):
            args.extend(["--block-cidrs", "-" + cidr])
        self.proc = await asyncio.create_subprocess_exec(
            *args, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL, limit=8 * 1024 * 1024,
        )
        await self.rpc("initialize", {"protocolVersion": "2025-11-25", "capabilities": {},
                                      "clientInfo": {"name": "browser", "version": "1"}})
        await self.rpc("notifications/initialized", {}, notify=True)

    async def rpc(self, method, params, notify=False):
        packet = {"jsonrpc": "2.0", "method": method, "params": params}
        if not notify:
            self.ident += 1
            packet["id"] = self.ident
        self.proc.stdin.write(json.dumps(packet).encode() + b"\n")
        await self.proc.stdin.drain()
        if notify:
            return
        while line := await self.proc.stdout.readline():
            reply = json.loads(line)
            if reply.get("id") == self.ident:
                if "error" in reply:
                    return {"isError": True, "content": [{"type": "text", "text": reply["error"]["message"]}]}
                return reply["result"]
        raise RuntimeError("浏览器连接中断")

    async def close(self):
        if not self.proc:
            return
        self.proc.stdin.close()
        try:
            await asyncio.wait_for(self.proc.wait(), 5)
            if self.jar and self.proc.returncode == 0 and isinstance(json.loads(self.pending.read_bytes()), list):
                self.pending.replace(self.jar)
        except (OSError, TimeoutError, ValueError) as exc:
            print("Browser shutdown failed", type(exc).__name__)
        finally:
            if self.proc.returncode is None:
                self.proc.kill()
                await self.proc.wait()
            if self.jar:
                self.pending.unlink(missing_ok=True)


async def acquire(key):
    async with pool_lock:
        browser = sessions.get(key)
        if browser and browser.proc.returncode is None:
            browser.idle_since = None
            return browser
        if browser:
            await sessions.pop(key).close()
        if len(sessions) >= limit:
            idle = [k for k, b in sessions.items() if b.idle_since is not None]
            oldest = min(idle, key=lambda k: sessions[k].idle_since)
            await sessions.pop(oldest).close()
        browser = Browser(key)
        try:
            await browser.start()
        except BaseException:
            await browser.close()
            raise
        sessions[key] = browser
        return browser


async def call(request):
    key = request["workspace"]
    name = request["name"]
    if not re.fullmatch("[0-9a-f]{64}", key) or name not in tools:
        raise ValueError("未授权的浏览器调用")
    async with locks.setdefault(key, asyncio.Lock()), slots:
        browser = await acquire(key)
        try:
            params = {"name": name, "arguments": request["arguments"]}
            return await browser.rpc("tools/call", params)
        except BaseException:
            await sessions.pop(key).close()
            raise
        finally:
            browser.idle_since = time.monotonic()


async def handle(reader, writer):
    try:
        async with asyncio.timeout(45):
            response = await call(json.loads(await reader.readline()))
    except (OSError, RuntimeError, LookupError, TypeError, ValueError) as exc:
        response = {"isError": True, "content": [{"type": "text", "text": f"浏览器调用失败 {type(exc).__name__}"}]}
    try:
        writer.write(json.dumps(response, ensure_ascii=False).encode() + b"\n")
        await writer.drain()
    finally:
        writer.close()


async def main():
    os.umask(0o077)
    socket.unlink(missing_ok=True)
    probe = Browser(None)
    try:
        await probe.start()
        catalog = (await probe.rpc("tools/list", {}))["tools"]
        if {t["name"] for t in catalog} != set(tools):
            raise RuntimeError("Lightpanda 工具清单与配置不一致")
        temp = socket.with_name("tools.tmp")
        temp.write_text(json.dumps(catalog))
        temp.replace(socket.with_name("tools.json"))
    finally:
        await probe.close()
    stop = asyncio.Event()
    asyncio.get_running_loop().add_signal_handler(signal.SIGTERM, stop.set)
    server = await asyncio.start_unix_server(handle, path=socket, limit=256 * 1024)
    async with server:
        while not stop.is_set():
            try:
                await asyncio.wait_for(stop.wait(), min(5, idle_seconds))
            except TimeoutError:
                async with pool_lock:
                    for key, browser in list(sessions.items()):
                        if browser.idle_since is not None and time.monotonic() - browser.idle_since >= idle_seconds:
                            await sessions.pop(key).close()
    for _ in range(limit):
        await slots.acquire()
    await asyncio.gather(*(b.close() for b in sessions.values()))


asyncio.run(main())
