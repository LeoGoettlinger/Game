"""Local WebSocket transport fixture: trusted TLS client -> plain game server."""
import asyncio
import ssl
import sys
from pathlib import Path


async def forward(reader, writer):
    while chunk := await reader.read(65536):
        writer.write(chunk)
        await writer.drain()


async def main(target_port, cert, key, ready):
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)

    async def relay(client_read, client_write):
        server_read, server_write = await asyncio.open_connection("127.0.0.1", target_port)
        tasks = [asyncio.create_task(forward(client_read, server_write)),
                 asyncio.create_task(forward(server_read, client_write))]
        try:
            await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
        finally:
            for task in tasks:
                task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)
            client_write.close()
            server_write.close()

    async with await asyncio.start_server(relay, "127.0.0.1", 0, ssl=context) as listener:
        marker = Path(ready)
        marker.with_suffix(".tmp").write_text(str(listener.sockets[0].getsockname()[1]))
        marker.with_suffix(".tmp").replace(marker)
        await listener.serve_forever()


if __name__ == "__main__":
    asyncio.run(main(int(sys.argv[1]), *sys.argv[2:]))
