# /// script
# requires-python = ">=3.11"
# dependencies = ["websockets>=15,<17"]
# ///
"""Loopback wake-up relay. Terminate TLS and limit connections at the reverse proxy."""
import asyncio
import re
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

rooms = {}
key = re.compile(r"[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}")


async def handle(ws):
    try:
        name = await asyncio.wait_for(ws.recv(), 5)
        if not isinstance(name, str) or not key.fullmatch(name):
            await ws.close(1008)
            return
        group = rooms.setdefault(name, set())
        if len(group) >= 64:
            await ws.close(1013)
            return
        group.add(ws)
        try:
            await ws.send("ready")
            last = 0
            async for event in ws:
                now = asyncio.get_running_loop().time()
                if event != "refresh":
                    await ws.close(1008)
                    return
                if now - last >= 0.25:
                    last = now
                    await asyncio.gather(*(p.send("refresh") for p in group if p != ws),
                                         return_exceptions=True)
        finally:
            group.remove(ws)
            if not group:
                del rooms[name]
    except (ConnectionClosed, TimeoutError):
        pass


async def main():
    async with serve(handle, "127.0.0.1", 8765, compression=None, max_size=64, max_queue=4):
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())
