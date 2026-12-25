# Optional cinema relay

The app works with iCloud alone. This service only asks other active players to read CloudKit sooner. It accepts a random screening UUID and sends refresh hints between sockets with the same UUID. It never decides who can play a film. It keeps no persistent room state. Connections expose IP addresses and a temporary grouping identifier to the operator.

Run the local integration test with `uv run check.py`. For a managed deployment run `uv run relay.py` behind a trusted TLS reverse proxy that supports WebSocket upgrades. The listener binds to loopback port 8765. Limit connection rates at the proxy and disable request body logging. Use a single instance because groups live in memory. Set the main app’s FamilyWatchRelay Info.plist string to the resulting wss URL. Leave it absent for CloudKit alone.

No public endpoint or provider is configured by default. Players periodically refresh from iCloud even with an active socket. A disconnected socket falls back to the ordinary refresh interval until the next screening.
