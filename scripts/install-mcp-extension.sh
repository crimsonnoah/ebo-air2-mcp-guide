#!/usr/bin/env bash
set -euo pipefail

SOURCE_DIR="${1:-/opt/ha-enabot}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
TARGET="$SOURCE_DIR/ebo/ebo_mcp.py"

if [[ ! -f "$TARGET" || ! -f "$SOURCE_DIR/docker-compose.yml" ]]; then
  echo "Expected a ha-enabot checkout at: $SOURCE_DIR" >&2
  exit 1
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
cp -- "$TARGET" "$TARGET.backup-$STAMP"
install -m 0644 "$REPO_DIR/patches/ebo_mcp.py" "$TARGET"

python3 -m py_compile "$TARGET"
echo "Installed extended ebo_mcp.py; backup: $TARGET.backup-$STAMP"

BRIDGE="$SOURCE_DIR/ebo/ebo_bridge.py"
BRIDGE_PATCH="$REPO_DIR/patches/bridge-air2.patch"
if [[ -f "$BRIDGE_PATCH" && -f "$BRIDGE" ]]; then
  if ! grep -q '_standby' "$BRIDGE"; then
    cp -- "$BRIDGE" "$BRIDGE.backup-$STAMP"
    if (cd "$SOURCE_DIR" && patch -p1 --forward < "$BRIDGE_PATCH"); then
      python3 -m py_compile "$BRIDGE"
      echo "Applied bridge-air2.patch; backup: $BRIDGE.backup-$STAMP"
    else
      echo "WARNING: bridge-air2.patch did not apply cleanly — restoring backup." >&2
      cp -- "$BRIDGE.backup-$STAMP" "$BRIDGE"
    fi
  else
    echo "Bridge already has standby guards — skipping bridge-air2.patch."
  fi
fi

if ! grep -Eq '^[[:space:]]*build:[[:space:]]*\./ebo' "$SOURCE_DIR/docker-compose.yml"; then
  echo "WARNING: docker-compose.yml is still using only the published image." >&2
  echo "Enable 'build: ./ebo' and disable the 'image:' line, or Docker will ignore this local patch." >&2
fi
echo "Next: cd '$SOURCE_DIR' && docker compose up -d --build ebo-engine"
