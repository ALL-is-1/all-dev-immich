#!/usr/bin/env bash
# build-immich-data.sh — runtime data and native extras for all-dev-immich.
#
# R4: called from the `data` part (source: immich-app/base-images).
# Build-time only: never ships.
#
#   $SNAP/usr/lib/immich/build/geodata/          reverse-geocoding data (geonames + natural-earth)
#   $SNAP/usr/lib/immich/build/build-lock.json   base-image component versions (server "about")
#   $SNAP/usr/lib/postgresql/16/lib/vchord.so    VectorChord (+ /usr/share/postgresql/16/extension)
#   $SNAP/usr/lib/jellyfin-ffmpeg/{ffmpeg,ffprobe}
set -euo pipefail

VCHORD_VERSION="${VCHORD_VERSION:?}"
JELLYFIN_FFMPEG_VERSION="${JELLYFIN_FFMPEG_VERSION:?}"
SRC="$CRAFT_PART_BUILD"
DEST="$CRAFT_PART_INSTALL"
BUILD="$DEST/usr/lib/immich/build"
log() { echo "[build-immich-data] $*"; }
WORK="$(dirname "$CRAFT_PART_BUILD")/forge-data-dl"
rm -rf "$WORK"; mkdir -p "$WORK" "$BUILD/geodata"
get() { curl -fsSL --retry 5 -o "$1" "$2"; }

case "${CRAFT_ARCH_BUILD_FOR:-$(dpkg --print-architecture)}" in
  amd64) DEB_ARCH=amd64; FF_ARCH=linux64 ;;
  arm64) DEB_ARCH=arm64; FF_ARCH=linuxarm64 ;;
  *) echo "unsupported architecture" >&2; exit 1 ;;
esac

# --- geodata ---------------------------------------------------------------------
log "geodata"
get "$WORK/cities500.zip" https://download.geonames.org/export/dump/cities500.zip
unzip -o -q "$WORK/cities500.zip" -d "$BUILD/geodata"
get "$BUILD/geodata/admin1CodesASCII.txt" https://download.geonames.org/export/dump/admin1CodesASCII.txt
get "$BUILD/geodata/admin2Codes.txt" https://download.geonames.org/export/dump/admin2Codes.txt
get "$BUILD/geodata/ne_10m_admin_0_countries.geojson" \
  https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_0_countries.geojson
date --iso-8601=seconds | tr -d '\n' > "$BUILD/geodata/geodata-date.txt"
test -s "$BUILD/geodata/cities500.txt"

# --- build-lock.json (same shape base-server-prod writes) ---------------------------
log "build-lock.json"
jq -s '.' "$SRC/server/sources/"*.json > "$WORK/sources.json"
jq -s '.' "$SRC/server/packages/"*.json > "$WORK/packages.json"
jq -n --slurpfile sources "$WORK/sources.json" --slurpfile packages "$WORK/packages.json" \
  '{sources: $sources[0], packages: $packages[0]}' > "$BUILD/build-lock.json"
chmod 644 "$BUILD/build-lock.json"

# --- VectorChord for PostgreSQL 16 ------------------------------------------------------
log "vchord ${VCHORD_VERSION}"
DEB="postgresql-16-vchord_${VCHORD_VERSION}-1_${DEB_ARCH}.deb"
get "$WORK/$DEB" "https://github.com/tensorchord/VectorChord/releases/download/${VCHORD_VERSION}/${DEB}"
dpkg-deb -x "$WORK/$DEB" "$DEST"
test -f "$DEST/usr/lib/postgresql/16/lib/vchord.so"
rm -rf "$DEST/usr/share/doc"

# --- jellyfin-ffmpeg (portable, static) -------------------------------------------------
log "jellyfin-ffmpeg ${JELLYFIN_FFMPEG_VERSION}"
FF="jellyfin-ffmpeg_${JELLYFIN_FFMPEG_VERSION}_portable_${FF_ARCH}-gpl.tar.xz"
get "$WORK/$FF" "https://github.com/jellyfin/jellyfin-ffmpeg/releases/download/v${JELLYFIN_FFMPEG_VERSION}/${FF}"
mkdir -p "$DEST/usr/lib/jellyfin-ffmpeg"
tar -xJf "$WORK/$FF" -C "$DEST/usr/lib/jellyfin-ffmpeg"
for b in ffmpeg ffprobe; do
  f="$(find "$DEST/usr/lib/jellyfin-ffmpeg" -type f -name "$b" | head -1)"
  [ -n "$f" ] || { echo "$b missing from $FF" >&2; exit 1; }
  [ "$f" = "$DEST/usr/lib/jellyfin-ffmpeg/$b" ] || mv "$f" "$DEST/usr/lib/jellyfin-ffmpeg/$b"
  chmod 755 "$DEST/usr/lib/jellyfin-ffmpeg/$b"
done

rm -rf "$WORK"
log "done"
