# /// script
# requires-python = ">=3.11"
# dependencies = ["websockets>=15,<17"]
# ///
import asyncio
import uuid
from websockets.asyncio.client import connect
from websockets.asyncio.server import serve
from relay import handle, rooms


async def check():
    async with serve(handle, "127.0.0.1", 0, max_size=64) as server:
        address = f"ws://127.0.0.1:{server.sockets[0].getsockname()[1]}"
        async with connect(address) as a, connect(address) as b, connect(address) as c:
            name = str(uuid.uuid4()).upper()
            for client, group in [(a,name),(b,name),(c,str(uuid.uuid4()).upper())]:
                await client.send(group)
                assert await client.recv() == "ready"
            await a.send("refresh")
            assert await b.recv() == "refresh"
            for other in (a,c):
                try:
                    await asyncio.wait_for(other.recv(), 0.1)
                except TimeoutError:
                    continue
                raise AssertionError("Unexpected cross-room notification or echo")
            await b.send("bad message")
            await b.wait_closed()
            assert b.close_code == 1008
    assert not rooms
    print("Three-client relay isolation, invalid input and cleanup checks passed")


asyncio.run(asyncio.wait_for(check(), 10))
