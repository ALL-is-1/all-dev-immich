# all-dev-immich

High performance self-hosted photo and video management solution

| | |
|---|---|
| Upstream | https://github.com/immich-app/immich.git |
| Stack | npm |
| Port | 16753 |
| Confinement | strict |

## Configure

```bash
sudo snap set all-dev-immich port=16753 bind=0.0.0.0
sudo snap get all-dev-immich
```

`bind=0.0.0.0` makes it reachable on the LAN, and `127.0.0.1` keeps it on loopback only. The
configure hook validates the values and restarts the service.

State lives in `/var/snap/all-dev-immich/common/`: `state/`, `config/` (live config files), `logs/` (hook logs).

## Layout

```
snap/hooks/install               first install: runtime dirs, port/bind defaults, copy config defaults
snap/hooks/configure             every `snap set`: validate; restart the daemon only if a value changed
snap/gui/icon.png                store / Control Tower icon
snap/snapcraft.yaml              recipe (app part + cli / wrappers / configs parts)
src/bin/                         user-facing CLIs          -> $SNAP/bin
src/scripts/immich-wrapper      the daemon's service wrapper -> $SNAP/bin (`command: bin/immich-wrapper`)
src/configs/<name>.default       default configs           -> $SNAP/etc/all-dev-immich/ -> common/config/<name>
ISSUE.md                         description · logs · AppArmor, plus the lessons forge syncs
```

The Control Tower deploy files (`POST.json`, `app.json`) live in the **snap-reference** mono repo
under `all-dev-immich/`.

## Build

```bash
make help       # every target
make build      # sudo snapcraft pack --destructive-mode
make install    # install the local .snap (strict, --dangerous)
make status     # service state + snap config
make logs
make check      # shellcheck + forge verify
```

Or let forge do it: `forge build all-dev-immich`.
