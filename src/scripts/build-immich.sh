#!/usr/bin/env bash
# build-immich.sh — Immich server + web UI + core plugin for all-dev-immich.
#
# R4: called from snapcraft.yaml (`override-build: $CRAFT_PROJECT_DIR/src/scripts/build-immich.sh`).
# Build-time only: the `wrappers` part excludes build-*.sh, so this never ships.
#
# Mirrors upstream server/Dockerfile (v3): sdk -> plugin-sdk -> server (pnpm deploy --prod),
# web (static, served by the server), plugin-core (extism-js -> WASM).
# R8: ships only the pruned production server, the built web assets and the plugin dist.
#
# Layout in the snap:
#   $SNAP/usr/bin/node                               Node runtime
#   $SNAP/usr/lib/immich/server/                     pnpm-deployed production server (dist/main.js)
#   $SNAP/usr/lib/immich/build/www/                  web UI (IMMICH_BUILD_DATA/www)
#   $SNAP/usr/lib/immich/build/plugins/immich-plugin-core/{dist,manifest.json}
set -euo pipefail

NODE_VERSION="${NODE_VERSION:?}"
PNPM_VERSION="${PNPM_VERSION:?}"
EXTISM_JS_VERSION="${EXTISM_JS_VERSION:?}"
BINARYEN_VERSION="${BINARYEN_VERSION:?}"
SRC="$CRAFT_PART_BUILD"
DEST="$CRAFT_PART_INSTALL"
LIB="$DEST/usr/lib/immich"
log() { echo "[build-immich] $*"; }

case "${CRAFT_ARCH_BUILD_FOR:-$(dpkg --print-architecture)}" in
  amd64) NODE_ARCH=x64; GH_ARCH=x86_64 ;;
  arm64) NODE_ARCH=arm64; GH_ARCH=aarch64 ;;
  *) echo "unsupported architecture" >&2; exit 1 ;;
esac

# Tools live next to the checkout, never inside it, and never in /tmp (shared across builds).
WORK="$(dirname "$CRAFT_PART_BUILD")/forge-build-tools"
DL="$WORK/dl"
TOOLS="$WORK/bin"
rm -rf "$WORK"
mkdir -p "$DL" "$TOOLS"

# --- 1. Node (checksum-verified) ----------------------------------------------------
TARBALL="node-v${NODE_VERSION}-linux-${NODE_ARCH}.tar.xz"
log "Node ${NODE_VERSION}"
curl -fsSL --retry 5 "https://nodejs.org/dist/v${NODE_VERSION}/${TARBALL}" -o "$DL/$TARBALL"
curl -fsSL --retry 5 "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" -o "$DL/SHASUMS256.txt"
( cd "$DL" && grep " ${TARBALL}\$" SHASUMS256.txt | sha256sum -c - )
mkdir -p "$WORK/node"
tar -xJf "$DL/$TARBALL" -C "$WORK/node" --strip-components=1
export PATH="$WORK/node/bin:$TOOLS:$PATH"

# --- 2. pnpm (npm-installed: corepack is not dependable across Node releases) ------
npm install -g --prefix "$WORK/pnpm" "pnpm@${PNPM_VERSION}"
export PATH="$WORK/pnpm/bin:$PATH"
export PNPM_HOME="$WORK/pnpm-home" CI=1 COREPACK_ENABLE_DOWNLOAD_PROMPT=0
export NODE_OPTIONS="--max-old-space-size=4096"
# Destructive-mode builds run snapcraft under sudo; pnpm 12 refuses `pnpm config set`
# (and global writes) while SUDO_USER is set (ERR_PNPM_SUDO_NOT_SUPPORTED).
unset SUDO_USER SUDO_UID SUDO_GID SUDO_COMMAND
# sharp: use its prebuilt libvips. Ubuntu 24.04's libvips is too old for sharp 0.35's
# source build (upstream builds against its own newer libvips in base-server-prod).
export SHARP_IGNORE_GLOBAL_LIBVIPS=1
pnpm config set store-dir "$WORK/pnpm-store"
log "pnpm $(pnpm --version)"

# --- 3. Plugin toolchain: extism-js + binaryen (wasm-merge/wasm-opt) ------------------
curl -fsSL --retry 5 -o "$DL/extism-js.gz" \
  "https://github.com/extism/js-pdk/releases/download/${EXTISM_JS_VERSION}/extism-js-${GH_ARCH}-linux-${EXTISM_JS_VERSION}.gz"
gunzip -c "$DL/extism-js.gz" > "$TOOLS/extism-js"
chmod +x "$TOOLS/extism-js"
curl -fsSL --retry 5 -o "$DL/binaryen.tar.gz" \
  "https://github.com/WebAssembly/binaryen/releases/download/${BINARYEN_VERSION}/binaryen-${BINARYEN_VERSION}-${GH_ARCH}-linux.tar.gz"
tar -xzf "$DL/binaryen.tar.gz" -C "$WORK"
export PATH="$WORK/binaryen-${BINARYEN_VERSION}/bin:$PATH"
command -v wasm-opt >/dev/null || { echo "binaryen: wasm-opt missing" >&2; exit 1; }

cd "$SRC"

# --- 4. SDKs, then the server ---------------------------------------------------------
log "sdk + plugin-sdk"
pnpm --filter @immich/sdk --filter @immich/plugin-sdk install --frozen-lockfile
pnpm --filter @immich/sdk build
pnpm --filter @immich/plugin-sdk build

log "server"
pnpm --filter immich install --frozen-lockfile
pnpm --filter immich build
rm -rf "$LIB/server"
mkdir -p "$LIB"
# --prod WITH optional deps: that is what brings sharp's prebuilt @img/sharp-* binaries.
pnpm --filter immich --prod deploy "$LIB/server"
test -f "$LIB/server/dist/main.js" || { echo "server dist/main.js missing" >&2; exit 1; }

# pnpm can still drop the platform-specific @img/* packages from an isolated deploy.
# Copy them from the build's virtual store and link them where sharp looks.
DEST_PNPM="$LIB/server/node_modules/.pnpm"
if ! ( cd "$LIB/server" && node -e "require('sharp')" ) 2>/dev/null; then
  log "sharp: restoring @img/sharp-* from the build store"
  for src in "$SRC/node_modules/.pnpm"/@img+sharp-*; do
    [ -d "$src" ] || continue
    base="$(basename "$src")"
    [ -d "$DEST_PNPM/$base" ] || cp -a "$src" "$DEST_PNPM/$base"
  done
  for sharp_dir in "$DEST_PNPM"/sharp@*; do
    [ -d "$sharp_dir" ] || continue
    mkdir -p "$sharp_dir/node_modules/@img"
    for pkg in "$DEST_PNPM"/@img+sharp-*; do
      [ -d "$pkg" ] || continue
      base="$(basename "$pkg")"
      name="$(echo "$base" | sed -E 's/@img\+(sharp-[^@]+)@.*/\1/')"
      ln -sfn "../../../$base/node_modules/@img/$name" "$sharp_dir/node_modules/@img/$name"
    done
  done
fi
( cd "$LIB/server" && node -e "const s=require('sharp'); console.log('[build-immich] sharp', s.versions.sharp, 'libvips', s.versions.vips)" )

# Upstream runs the server from its own dir; drop dev/test leftovers the deploy copies.
rm -rf "$LIB/server/test" "$LIB/server/Dockerfile" "$LIB/server/.nvmrc" \
       "$LIB/server/nest-cli.json" "$LIB/server/pnpm-lock.yaml"

# --- 5. Web UI --------------------------------------------------------------------------
log "web"
pnpm --filter immich-web install --frozen-lockfile
pnpm --filter immich-web build
mkdir -p "$LIB/build"
rm -rf "$LIB/build/www"
cp -a "$SRC/web/build" "$LIB/build/www"

# --- 6. Core plugin (WASM) -----------------------------------------------------------
log "plugin-core"
pnpm --filter @immich/sdk --filter @immich/plugin-sdk --filter @immich/plugin-core install --frozen-lockfile
pnpm --filter @immich/plugin-core build
PLUG="$LIB/build/plugins/immich-plugin-core"
mkdir -p "$PLUG"
cp -a "$SRC/packages/plugin-core/dist" "$PLUG/dist"
install -m644 "$SRC/packages/plugin-core/manifest.json" "$PLUG/manifest.json"
test -f "$PLUG/dist/plugin.wasm" || { echo "plugin.wasm missing" >&2; exit 1; }

# --- 7. Node runtime into the snap (bin + lib only) -------------------------------------
mkdir -p "$DEST/usr/bin"
install -m755 "$WORK/node/bin/node" "$DEST/usr/bin/node"
install -Dm644 "$SRC/LICENSE" "$LIB/LICENSE"

rm -rf "$WORK"
log "done"
