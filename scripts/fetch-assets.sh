#!/bin/sh
set -eu

if [ $# -lt 1 ]; then
  echo "Usage: $0 /path/to/kysx-simulator-assets.tar.gz" >&2
  exit 1
fi

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
BUNDLE="$1"

cd "$ROOT"
tar -xzf "$BUNDLE"

echo "Simulator assets restored into $ROOT"
