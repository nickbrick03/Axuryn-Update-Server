# Axuryn Update Server

This workspace runs the update artifact service for Axuryn Studio behind an existing public Caddy reverse proxy. It serves only release artifacts for `electron-updater`; the application source repository can stay private.

## URLs

The updater in Axuryn Studio is configured to read this feed:

```text
https://updates.axuryn.de/axuryn-studio/
```

The following files must be reachable without authentication:

```text
https://updates.axuryn.de/axuryn-studio/latest.yml
https://updates.axuryn.de/axuryn-studio/Axuryn-Studio-<version>-x64-Setup.exe
https://updates.axuryn.de/axuryn-studio/Axuryn-Studio-<version>-x64-Setup.exe.blockmap
```

## Server Setup Behind Existing Caddy

1. Point the DNS `A` record for `updates.axuryn.de` to the VPS IPv4 address.
2. Keep the existing Caddy container as the only service that binds public ports `80` and `443`.
3. Install Docker and Docker Compose on the VPS if they are not already installed.
4. Copy this workspace to the VPS, for example to:

```text
/opt/axuryn-update-server
```

5. Deploy this repository through Hostinger or start it manually once. The compose project builds a small Caddy image with the internal `Caddyfile` baked in, so Hostinger does not need to mount that file separately. It also creates the shared `caddy_proxy` network automatically:

```bash
cd /opt/axuryn-update-server
docker compose up -d
```

6. Connect the existing public Caddy container to the `caddy_proxy` network. If you do not know the existing Caddy container name, use the helper script on the VPS:

```bash
cd /opt/axuryn-update-server
chmod +x ./scripts/setup-behind-existing-caddy.sh
./scripts/setup-behind-existing-caddy.sh
```

The script searches for a running Caddy container, writes `.env`, starts `axuryn-update-server` if needed, connects the public Caddy container to the shared network, and prints the Caddy snippet you need to add to the existing Caddy configuration. If multiple Caddy-like containers exist, run `docker ps` and pass the right container name manually:

```bash
./scripts/setup-behind-existing-caddy.sh <existing-caddy-container-name>
```

If you already know the network, you can pass both values:

```bash
./scripts/setup-behind-existing-caddy.sh <existing-caddy-container-name> <docker-network-name>
```

Manual alternative: attach the existing public Caddy container to the network created by this compose project. Replace `existing-caddy-container` with the actual container name:

```bash
docker network connect caddy_proxy existing-caddy-container || true
```

If your existing Caddy setup must use another shared network name, copy `.env.example` to `.env`, set `CADDY_NETWORK` to that network name, and redeploy this compose project.

7. Add this site block to the existing public Caddy configuration, for example the Caddyfile used by the Spyline stack:

```caddyfile
updates.axuryn.de {
	encode zstd gzip
	reverse_proxy axuryn-update-server:8080
}
```

The same snippet is also stored in `existing-caddy-snippet.Caddyfile`.

8. If you did not use Hostinger or the helper script, start the internal Axuryn update artifact service manually:

```bash
cd /opt/axuryn-update-server
docker compose up -d
```

The Axuryn update container does not bind public ports. It exposes `8080` to the shared Docker network and binds `127.0.0.1:8088` only for local VPS debugging. The existing public Caddy container handles HTTPS certificates for `updates.axuryn.de` and proxies requests to `axuryn-update-server:8080`.

9. Reload the existing public Caddy container after changing its config. The command depends on how that Caddy container is managed, for example:

```bash
docker exec existing-caddy-container caddy reload --config /etc/caddy/Caddyfile
```

## Release Upload

Build Axuryn Studio locally first:

```powershell
cd E:\Programmierung\Axuryn-Studio
npm test
npm run dist
```

Then upload the generated artifacts to the VPS. From this workspace on Windows:

```powershell
.\scripts\upload-release.ps1 -SshTarget root@updates.axuryn.de
```

By default, the upload script copies files into Hostinger's compose project path:

```text
/docker/axuryn-update-server/artifacts/axuryn-studio
```

If you deploy the update server somewhere else, pass `-RemoteDir` explicitly.

The script reads `..\Axuryn-Studio\release\latest.yml`, detects the installer filename, and uploads exactly these files:

```text
latest.yml
Axuryn-Studio-<version>-x64-Setup.exe
Axuryn-Studio-<version>-x64-Setup.exe.blockmap
```

## Verify

After the upload, verify the public feed:

```powershell
.\scripts\verify-feed.ps1
```

You can also test manually in a browser:

```text
https://updates.axuryn.de/axuryn-studio/latest.yml
```

On the VPS itself, you can also test the internal artifact service directly:

```bash
curl -I http://127.0.0.1:8088/axuryn-studio/latest.yml
```

## Update Flow

For every release:

1. Increase `version` in Axuryn Studio's `package.json`.
2. Run `npm test`.
3. Run `npm run dist`.
4. Upload the three release artifacts to this server.
5. Start an older installed Axuryn Studio build and use `Check for Updates` or wait for the startup check.

## Notes

- Do not upload source files, `src/`, `node_modules/`, or the private repository to this server.
- Do not bind this workspace to public ports `80` or `443`; the existing public Caddy container owns HTTPS.
- `latest.yml` should not be cached aggressively; the Caddy config sets `no-store` for it.
- Versioned installer files and blockmaps are cached as immutable artifacts.
- For public production releases, sign the Windows installer before uploading it.
