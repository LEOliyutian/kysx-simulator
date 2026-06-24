#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
BUNDLE_DIR="$ROOT/assets-bundles"
BUNDLE_NAME="kysx-simulator-assets.tar.gz"

mkdir -p "$BUNDLE_DIR"

cd "$ROOT"
tar -czf "$BUNDLE_DIR/$BUNDLE_NAME" \
  Songti.ttc \
  assets/mount_hood_south_usgs.pdf \
  fonts/noto-sc

echo "Created: $BUNDLE_DIR/$BUNDLE_NAME"
