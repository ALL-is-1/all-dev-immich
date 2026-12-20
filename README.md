# all-dev-immich

High performance self-hosted photo and video management solution

| | |
|---|---|
| Upstream | https://github.com/immich-app/immich.git |
| Stack | npm |
| Port | 16753 |
| Confinement | strict |

## Configure

Every setting is a `snap set` key; the configure hook validates it, refuses a bad value
and restarts only what changed.

| Key | Default | Meaning |
|---|---|---|
| `port` | `16753` | Web UI port |
| `bind` | `0.0.0.0` | Listen address: `0.0.0.0` LAN, `127.0.0.1` loopback only |
| `all360.storage` | `cloud` | `local` keeps the photo library on the device even when cloud storage is connected |
| `all360.mount-path` | `$SNAP_COMMON/cloud` | Where the storage area appears (inside `$SNAP_COMMON`) |
| `all360.cache-mode` | `full` | `off`, `minimal`, `writes` or `full` |
| `all360.cache-size` | `5G` | Device space for uploads in progress and recently read files |

```bash
sudo snap get all-dev-immich
sudo snap set all-dev-immich port=16753 bind=0.0.0.0
sudo snap set all-dev-immich all360.storage=local
sudo snap set all-dev-immich all360.cache-size=30G   # Control Tower sets 20G
```

Main actions:

```bash
sudo snap logs -n 50 all-dev-immich.daemon       # server log (migrations, start)
sudo snap restart all-dev-immich                 # restart mount, database, server, ML
sudo snap services all-dev-immich                # cloud-mount, daemon, postgresql, redis, ml
```

## Cloud storage (all-360storage)

With an all-360storage storage area connected, Immich keeps the **original photos and
videos** (`media/upload`, `media/library`), **profile pictures** and the **database
backups** in the cloud (encrypted by all-360storage). The PostgreSQL database,
thumbnails and transcoded videos always stay on the device: the database cannot run
on a network folder, and thumbnails are read on every timeline scroll and can be made
again from the originals.

```bash
sudo snap connect all-dev-immich:fuse-support
sudo snap connect all-dev-immich:cloud-storage all-360storage:share-NN   # the area's slot
snap logs -n 20 all-dev-immich.cloud-mount
snap logs -n 20 all-dev-immich.daemon | grep -E 'all360-run|immich-wrapper'
```

all-360storage only accepts the connection when `all-dev-immich` is on its app list
(`snap set all-360storage apps=...`). On the first connection, existing originals are
copied to the empty cloud folders and the device copy is kept in
`$SNAP_COMMON/.all360-local/`. Immich does not start until the copy is done, and the copy
needs about the library's size free on the device (it passes through the mount cache);
with less free space it waits and retries every 5 minutes. Disconnecting switches back
to the device folders; photos uploaded while connected stay in the cloud.

Control Tower installs Immich with `all360.cache-size=20G` (POST.json; the kit's own
default is 5G), as the all-360storage integration guide suggests for photo libraries:
uploads wait in the cache until all-360storage has them, and recent photos open from it.

The connector kit (`src/scripts/all360-*`, version 4.2) is copied unchanged from
all-360storage; `src/configs/folders.conf` lists the cloud folders.

State lives in `/var/snap/all-dev-immich/common/`: `postgresql/` (database), `media/`
(library; with cloud storage, `upload`, `library`, `profile` and `backups` are links into
the cloud), `cache/` (ML models), `state/`, `logs/` (hook logs).

## Layout

```
snap/hooks/install               first install: runtime dirs, port/bind defaults, copy config defaults
snap/hooks/configure             every `snap set`: validate (incl. all360.*); restart only what changed
snap/hooks/*-plug-cloud-storage  restart the snap when cloud storage is (dis)connected
snap/gui/icon.png                store / Control Tower icon
snap/snapcraft.yaml              recipe (app part + cli / wrappers / configs parts)
src/bin/                         user-facing CLIs          -> $SNAP/bin
src/scripts/immich-wrapper       the daemon's service wrapper (`command: bin/all360-run bin/immich-wrapper`)
src/scripts/*-wrapper            postgresql, redis and ml service wrappers -> $SNAP/bin
src/scripts/build-*.sh           build scripts for the immich, ml, data and rclone parts (R4, not shipped)
src/scripts/all360-*             all-360storage connector kit 4.2 -> $SNAP/bin
src/configs/folders.conf         cloud folders for the kit       -> $SNAP/all360/folders.conf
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
