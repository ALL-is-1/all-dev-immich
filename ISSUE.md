# all-dev-immich — issues

Stack: npm · Upstream: https://github.com/immich-app/immich.git · Port: 16753

Write what you like in the sections above the `forge:lessons` block. Forge rewrites that
block from `forge lessons` on every pack, `forge lessons fix`, and failed build.

## Description

Repacked from scratch on 2026-11-27 (replaces the hand-built rev 11). Built from upstream v2.7.5 since 1.0.6
(2026-12-24); 1.0.2 to 1.0.4 were built from v3.4.2.

Known gaps:
- **HEIC (HEVC) stills**: sharp uses its prebuilt libvips, which has no HEVC decoder (same as rev 11).
  Upstream builds sharp against its own newer libvips; Ubuntu 24.04's 8.15 is too old for sharp 0.35.
- **FUTO backups** (restic + restic-proxy) are not bundled; the database-backup job (pg_dump) works.
- **CPU-only ML**: no CUDA/OpenVINO/ROCm extras.
- **No downgrade from 3.4.2**: a database written by 1.0.2-1.0.4 (beta up to rev 13) is not usable by the 2.7.5
  build. Those devices need a fresh start or a backup made on 2.7.5 or earlier.
- **Upgrade from rev 11** (not tested): same PG 16 and media paths; VectorChord goes 0.3.0 -> 0.4.3. Take
  `sudo snap save all-dev-immich` first.
- **Fixed in 1.0.6**: on a fresh install PostgreSQL never started (the data dir was created as root inside a
  _daemon_ directory). Affected 1.0.2-1.0.5.
- rev 11's postgresql.sh checked PGDATA as root (no dac_override under confinement), saw no PG_VERSION
  and tried `rm -rf` on the live cluster at every restart. postgresql-wrapper checks as _daemon_ and
  refuses to wipe a dir with base/ or global/.

- 2026-12-20: all-360storage cloud storage added (connector kit 4.2, as in all-dev-papra):
  media/upload, media/library, media/profile, media/backups to the cloud; database, thumbs and
  encoded-video stay local. Not built yet. To check on the first build/test:
  - Immich's start-up integrity check reads the `.immich` marker in each media folder: confirm it
    passes after the first connection (markers are copied with the files) and after a disconnect.
  - upload speed of a phone backup through the FUSE mount (cache-mode full, cache-size 5G).
  - the nightly database dump job writing to media/backups on the mount.

## Logs

- _none_ (paste the relevant `snap logs all-dev-immich` / `forge logs all-dev-immich` excerpt here)

## AppArmor / confinement

- _none_ (denials from `journalctl -k | grep -i apparmor`, missing plugs, interface gaps)

<!-- forge:decisions:start -->
## Pack decisions (forge agent)

- **plan**: web-server in TypeScript; entrypoints ['main.ts']; unknowns ['The exact location of the prebuilt release asset.', 'Any specific environment variables required for the application to run.']
- **build** (heuristic fallback): `{"route": "plugin", "build_plugin": "npm", "build_packages": [], "stage_packages": [], "subdir": ""}`
- **run** (confidence 1.0): `{"run_command": "$SNAP/bin/node $SNAP/lib/node_modules/@immich-app/server/dist/main.js --port $PORT", "entry": "$SNAP/lib/node_modules/@immich-app/server/dist/main.js"}`
  - why: The previous decision was incorrect because it cited 'server/src/main.ts', which I never read. I need to re-evaluate the run command and entry point based on the files I have actually read.
  - evidence: server/package.json, server/Dockerfile
  - rejected: Use the main file directly from the source — The main file is compiled and located in the 'dist' directory, not the source directory.
- **port** (heuristic fallback): `{"upstream_port": 0, "set_by": "none", "knob": ""}`
- **paths** (heuristic fallback): `{"env": {}, "hardcoded": []}`
<!-- forge:decisions:end -->

<!-- forge:lessons:start -->
## Build history (forge lessons) — currently: built

- ? **fixed**: `(no error signature)`
  - fix: postgresql.sh: confined root has no dac_override, so [ -s PGDATA/PG_VERSION ] on the 0700 _daemon_ dir is false on an existing cluster and every restart hit rm -rf PGDATA. Check with _setpriv test -s, and refuse to wipe when base/ or global/ exist.
- 2026-11-27 19:34 **unknown**: `(no error signature)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-27 19:34 **unknown**: `(no error signature)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-27 19:39 **unknown**: `(no error signature)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-27 19:44 **unknown**: `(no error signature)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-27 19:49 **unknown**: `(no error signature)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-27 21:32 **test-fail**: `endpoint http://127.0.0.1:3001 unreachable (000)`
  - fix: pnpm 12 under destructive-mode sudo: ERR_PNPM_SUDO_NOT_SUPPORTED on pnpm config set -> unset SUDO_USER SUDO_UID SUDO_GID SUDO_COMMAND in build-immich.sh before any pnpm call. Also: a failed build left an older all-dev-immich_*.snap in the builder dir and forge reported BUILT + tested that stale file.
- 2026-11-27 22:08 **test-fail**: `endpoint http://127.0.0.1:3001 unreachable (000)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-11-28 03:15 **test-fail**: `endpoint http://127.0.0.1:3001 unreachable (000)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)
- 2026-12-20 23:17 **test-fail**: `endpoint http://127.0.0.1:3001 unreachable (000)`
  - fix: _none recorded_ (`forge lessons fix all-dev-immich "..."`)

## Verified pitfalls for the npm stack (proven on other snaps)

- static SPA: use the self-contained release zip (CyberChef_<hash>.zip); copy the versioned CyberChef_v*.html to index.html; serve via bundled lighttpd (runtime config, port/bind wired). No node build.
- Generate KENER_SECRET_KEY, support configurable ORIGIN, and disable SvelteKit checkOrigin for LAN IP access
- flowise BUILDS on node22 but crash-loops at runtime: ERR_PACKAGE_PATH_NOT_EXPORTED — nested @langchain/langgraph-checkpoint imports '@langchain/core/utils/uuid' but the @langchain/core that 'npm install -g flowise@latest' freshly resolved dropped that export. Upstream dep skew (npm -g resolves transitive RANGES fresh, no lockfile). Likely fix: LOCAL install with npm 'overrides' pinning @langchain/core to a version exporting ./utils/uuid, or a flowise version with aligned flowise-components. Not a snap issue.
- npm app that crash-loops exit=1 on first boot: forge drafts 'npm install' + 'node server/index.js' but skips the app's required env. yuvomi (Express+better-sqlite3) needs SESSION_SECRET + DB_ENCRYPTION_KEY (encrypted DB -> throws if unset) + DB_PATH on writable $SNAP_COMMON + PORT/OIKOS_HTTP_PORT. Launcher must GENERATE+PERSIST secrets once ($SNAP_COMMON/secrets.env, sourced) so restarts don't rotate the DB key, run from writable cwd, and NOT cd into read-only $SNAP/opt. Check .env.example for REPLACE_WITH_* required vars.
- Security-hardened apps (PQC-TLS, mTLS soft-guard via socket.destroy, sealed vault) can RUN green as a daemon yet fail a plain-HTTP web-probe on the registered port — the transport itself rejects the probe. Disabling PQC_ENFORCE/MTLS_REQUIRED/ENFORCE_MTLS_STRICT + nonexistent TLS_CERT was insufficient. These are a distinct class: daemon-healthy but not plain-HTTP-probeable. Don't sink >2 rebuilds; park and note which layers were tried.
- homebridge REPO has no web UI — install the prebuilt npm packages homebridge + homebridge-config-ui-x (local install into opt/homebridge/node_modules, NOT from source). homebridge 2.x bin is bin/homebridge.js (not bin/homebridge). Run via config-ui-x's supervisor: node .../homebridge-config-ui-x/dist/bin/hb-service.js run -U STORAGE -P node_modules — plain 'homebridge -P' loads the UI plugin but its forked UI child never serves. hb-service REFUSES root -> system-usernames snap_daemon + setpriv, chown storage. config-ui-x web UI then serves on the config.json 'config' platform port. build-packages need build-essential+python3 for node-pty.
- Appliance nodes have no operator to run allowed-hostname CLI; auto-detect LAN/Tailscale IPs via hostname -I in launcher, patch privateHostnameGuard to bypass DNS rebinding restriction, and patch better-auth trustedOrigins to derive origins dynamically from incoming request host headers.
- Fixed Next.js build failure caused by Turbopack workspace root detection (.home directory) by routing HOME to /tmp/dify-home in dify-web part
- For LibreChat monorepo, remove packageManager field and build subpackage workspaces (data-provider, mcp, client) sequentially with npm before top-level build
- Electron-AppImage app as a strict-confinement WEB snap (orca serve). (1) Ship the official linux AppImage: curl the release asset, './x.AppImage --appimage-extract' at build time (no FUSE, no privileges), stage squashfs-root at $SNAP/opt/<app>, run AppRun. Far cheaper than a pnpm+electron-vite source build. (2) Electron needs ELECTRON_DISABLE_SANDBOX=1 (chrome-sandbox wants setuid root, strict will not grant) + LIBGL_ALWAYS_SOFTWARE=1. (3) Do NOT rely on an app's own Xvfb auto-start -- it silently times out ('Xvfb did not become ready') then Electron SEGVs on 'Missing X server or $DISPLAY'. Start Xvfb in the launcher, rm the stale /tmp/.X<n>-lock (restarts leave it), wait for the /tmp/.X11-unix/X<n> socket, export DISPLAY. (4) THE killer: the X server execs xkbcomp at its compiled-in ABSOLUTE path, which resolves in the BASE snap where it does not exist -> 'XKB: Failed to compile keymap' -> 'Failed to activate virtual core keyboard' -> fatal. Fix = stage x11-xkb-utils + xkb-data AND layout-bind /usr/bin/xkbcomp (bind-file) + /usr/share/X11/xkb (bind). The '_XSERVTransSocketCreateListener: failed to bind listener' line is the abstract socket apparmor denies -- benign, ignore it. (5) nginx inside a snap must set 'user root;' -- the master chowns its temp dirs to nobody(65534) and snap root has no CAP_CHOWN -> [emerg] chown failed, crash-loop. (6) orca-specific: the runtime serves the web client ONLY at /web-index.html + /assets/* ('/' 404s, which also false-fails the health probe and skips the shot) -> front it with nginx 'location = / { return 302 /web-index.html; }' + proxy_pass with Upgrade/Connection headers for the ws runtime; pass --pairing-address <ip>:<PUBLIC port> because Orca appends the BOUND port when the advertised address omits one (would advertise the internal port).
<!-- forge:lessons:end -->
