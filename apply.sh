#!/usr/bin/env bash
# Build, deploy, or restore the Strata Material You single-file status monitor.
#
# Usage:
#   ./apply.sh [options]
#
# Options:
#   -b, --build             Rebuild dist/index.html before deploying
#   -r, --restore           Restore original Strata index.html from backup/
#   -t, --target-dir <dir>  Path to Strata's control/serve/web directory
#                           (or set STRATA_WEB_DIR environment variable)
#   -h, --help              Show this help message

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_HTML="$ROOT/dist/index.html"
BACKUP_DIR="$ROOT/backup"
BUILD=0
RESTORE=0
TARGET_DIR="${STRATA_WEB_DIR:-}"

usage() {
  cat <<'EOF'
Usage: ./apply.sh [options]

Options:
  -b, --build             Rebuild dist/index.html before deploying
  -r, --restore           Restore original Strata index.html from backup/
  -t, --target-dir <dir>  Path to Strata's control/serve/web directory
                          (or set STRATA_WEB_DIR environment variable)
  -h, --help              Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -b|--build)
      BUILD=1
      shift
      ;;
    -r|--restore)
      RESTORE=1
      shift
      ;;
    -t|--target-dir)
      if [[ $# -lt 2 ]]; then
        echo "[ERROR] Missing argument for $1" >&2
        exit 1
      fi
      TARGET_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[ERROR] Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$TARGET_DIR" ]]; then
  candidates=()
  if [[ -n "${SCOOP:-}" ]]; then
    candidates+=("$SCOOP/apps/strata/current/control/serve/web")
  fi
  candidates+=(
    "$HOME/scoop/apps/strata/current/control/serve/web"
    "$HOME/.local/share/strata/control/serve/web"
    "/opt/strata/control/serve/web"
    "/usr/local/share/strata/control/serve/web"
  )
  for candidate in "${candidates[@]}"; do
    if [[ -d "$candidate" ]]; then
      TARGET_DIR="$candidate"
      break
    fi
  done
fi

if [[ -z "$TARGET_DIR" || ! -d "$TARGET_DIR" ]]; then
  echo "[ERROR] Strata web directory not found. Pass --target-dir <path> or set STRATA_WEB_DIR." >&2
  exit 1
fi

if [[ "$RESTORE" -eq 1 ]]; then
  ORIG_INDEX="$BACKUP_DIR/index.html"
  if [[ ! -f "$ORIG_INDEX" ]]; then
    echo "[ERROR] Backup file not found in $BACKUP_DIR" >&2
    exit 1
  fi
  cp -f "$ORIG_INDEX" "$TARGET_DIR/index.html"
  echo "[OK] Restored original index.html -> $TARGET_DIR"
  exit 0
fi

if [[ "$BUILD" -eq 1 || ! -f "$DIST_HTML" ]]; then
  echo "[INFO] Building single-file monitor bundle..."
  (cd "$ROOT" && npm run build)
fi

if [[ ! -d "$BACKUP_DIR" ]]; then
  mkdir -p "$BACKUP_DIR"
  if [[ -f "$TARGET_DIR/index.html" ]]; then
    cp -f "$TARGET_DIR/index.html" "$BACKUP_DIR/index.html"
    echo "[INFO] Backed up original index.html to $BACKUP_DIR"
  fi
fi

cp -f "$DIST_HTML" "$TARGET_DIR/index.html"

echo "[OK] Deployed Material You status monitor to:"
echo "     - $TARGET_DIR/index.html"
