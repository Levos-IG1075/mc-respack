Pack host directory for mandatory server resource packs.

Current live pack:
- `AcademyPack-2026-02-27.zip`

Release workflow:
1. Build a new versioned pack zip and place it in this directory.
2. Compute SHA1 for that zip.
3. Generate a new UUID for `resource-pack-id`.
4. Update `server.properties`:
   - `resource-pack`
   - `resource-pack-sha1`
   - `resource-pack-id`
5. Restart the server with `start.bat`.

The startup script launches a local HTTP pack host on port `8080`.
The pack host is persistent by design and is not auto-stopped when the Java launcher exits.
To stop it manually:
- `powershell -ExecutionPolicy Bypass -File scripts/stop-packhost.ps1`
