#!/usr/bin/env bash
# Build, download, deploy, or restore the Strata Material You single-file status monitor.
# Works both inside a cloned repository and as a standalone single-file script.
#
# Usage:
#   ./apply.sh [options]
#
# Options:
#   -b, --build             Rebuild dist/index.html locally via npm run build
#   -d, --download          Download index.html from GitHub Releases and deploy
#   -v, --version <tag>     GitHub Release tag to download (default: latest)
#       --repo <owner/repo> GitHub repository (default: EdgeAtZero/StrataWeb)
#   -r, --restore           Restore original Strata index.html from backup
#   -t, --target-dir <dir>  Path to Strata's control/serve/web directory
#                           (or set STRATA_WEB_DIR environment variable)
#   -h, --help              Show this help message

set -euo pipefail

# Support both normal script execution and piped `curl ... | bash`
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else
  ROOT=""
fi

IS_REPO=0
if [[ -n "$ROOT" && -f "$ROOT/package.json" ]]; then
  IS_REPO=1
fi

DIST_HTML="${ROOT:+$ROOT/dist/index.html}"
BACKUP_DIR="${ROOT:+$ROOT/backup}"
if [[ -z "$BACKUP_DIR" ]]; then
  BACKUP_DIR="$HOME/.strataweb/backup"
fi

BUILD=0
DOWNLOAD=0
RESTORE=0
VERSION="latest"
REPO="EdgeAtZero/StrataWeb"
TARGET_DIR="${STRATA_WEB_DIR:-}"

usage() {
  cat <<'EOF'
Usage: ./apply.sh [options]

Options:
  -b, --build             Rebuild dist/index.html locally via npm run build
  -d, --download          Download index.html from GitHub Releases and deploy
  -v, --version <tag>     GitHub Release tag to download (default: latest)
      --repo <owner/repo> GitHub repository (default: EdgeAtZero/StrataWeb)
  -r, --restore           Restore original Strata index.html from backup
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
    -d|--download)
      DOWNLOAD=1
      shift
      ;;
    -v|--version)
      if [[ $# -lt 2 ]]; then
        echo "[ERROR] Missing argument for $1" >&2
        exit 1
      fi
      VERSION="$2"
      shift 2
      ;;
    --repo)
      if [[ $# -lt 2 ]]; then
        echo "[ERROR] Missing argument for $1" >&2
        exit 1
      fi
      REPO="$2"
      shift 2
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

find_strata_web_dir() {
  local candidates=()

  # 1. Resolve from `strata` on PATH (including symlinks & Windows .cmd/.bat wrappers)
  if command -v strata >/dev/null 2>&1; then
    local bin_path bin_dir shim_target
    bin_path="$(command -v strata)"
    if command -v readlink >/dev/null 2>&1; then
      bin_path="$(readlink -f "$bin_path" 2>/dev/null || echo "$bin_path")"
    fi
    if [[ -f "$bin_path" && ( "$bin_path" == *.cmd || "$bin_path" == *.bat ) ]]; then
      shim_target="$(grep -Eo '[A-Za-z]:\\[^"'\''\r\n]+strata\.(cmd|exe|bat)' "$bin_path" 2>/dev/null | head -n 1 || true)"
      if [[ -n "$shim_target" ]]; then
        if command -v cygpath >/dev/null 2>&1; then
          bin_path="$(cygpath -u "$shim_target")"
        else
          bin_path="$shim_target"
        fi
      fi
    fi
    bin_dir="$(dirname "$bin_path")"
    candidates+=(
      "$bin_dir/../serve/web"
      "$bin_dir/../../control/serve/web"
      "$bin_dir/control/serve/web"
    )
  fi

  # 2. macOS app bundle & Homebrew
  candidates+=(
    "/Applications/Strata.app/Contents/Resources/control/serve/web"
    "$HOME/Applications/Strata.app/Contents/Resources/control/serve/web"
    "/opt/homebrew/opt/strata/libexec/control/serve/web"
    "/opt/homebrew/share/strata/control/serve/web"
    "/usr/local/opt/strata/libexec/control/serve/web"
  )

  # 3. Linux standard install paths
  candidates+=(
    "$HOME/.local/share/strata/control/serve/web"
    "$HOME/.local/opt/strata/control/serve/web"
    "/opt/strata/control/serve/web"
    "/usr/local/share/strata/control/serve/web"
    "/usr/share/strata/control/serve/web"
  )

  # 4. Windows (Git Bash / MSYS2): standard installer, Scoop, Chocolatey
  if [[ -n "${LOCALAPPDATA:-}" ]]; then
    candidates+=(
      "$LOCALAPPDATA/Programs/Strata/control/serve/web"
      "$LOCALAPPDATA/Strata/control/serve/web"
    )
  fi
  if [[ -n "${PROGRAMFILES:-}" ]]; then
    candidates+=("$PROGRAMFILES/Strata/control/serve/web")
  fi
  if [[ -n "${SCOOP:-}" ]]; then
    candidates+=("$SCOOP/apps/strata/current/control/serve/web")
  fi
  if [[ -n "${SCOOP_GLOBAL:-}" ]]; then
    candidates+=("$SCOOP_GLOBAL/apps/strata/current/control/serve/web")
  fi
  candidates+=("$HOME/scoop/apps/strata/current/control/serve/web")
  if [[ -n "${ChocolateyInstall:-}" ]]; then
    candidates+=(
      "$ChocolateyInstall/lib/strata/tools/control/serve/web"
      "$ChocolateyInstall/lib/strata/control/serve/web"
    )
  fi

  local dir
  for dir in "${candidates[@]}"; do
    if [[ -d "$dir" ]]; then
      (cd "$dir" && pwd)
      return 0
    fi
  done
  return 1
}

download_release_html() {
  local out_path="$1"
  local url
  if [[ "$VERSION" == "latest" ]]; then
    url="https://github.com/$REPO/releases/latest/download/index.html"
  else
    url="https://github.com/$REPO/releases/download/$VERSION/index.html"
  fi

  echo "[INFO] Downloading index.html ($VERSION) from GitHub Releases..."
  echo "       $url"

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -A "StrataWeb-Deploy" "$url" -o "$out_path"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$out_path" --user-agent="StrataWeb-Deploy" "$url"
  else
    echo "[ERROR] Neither curl nor wget is available to download from GitHub." >&2
    exit 1
  fi

  if ! head -n 5 "$out_path" | grep -Eqi '<!doctype[[:space:]]+html|<html'; then
    rm -f "$out_path"
    echo "[ERROR] Downloaded file does not appear to be valid HTML. Make sure Release '$VERSION' has an 'index.html' asset attached." >&2
    exit 1
  fi
}

if [[ -z "$TARGET_DIR" ]]; then
  TARGET_DIR="$(find_strata_web_dir || true)"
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

TEMP_FILE=""
cleanup() {
  if [[ -n "$TEMP_FILE" && -f "$TEMP_FILE" ]]; then
    rm -f "$TEMP_FILE"
  fi
}
trap cleanup EXIT

SOURCE_HTML=""

if [[ "$BUILD" -eq 1 ]]; then
  if [[ "$IS_REPO" -ne 1 ]]; then
    echo "[ERROR] --build requires a cloned StrataWeb repository with package.json." >&2
    exit 1
  fi
  echo "[INFO] Building single-file monitor bundle..."
  (cd "$ROOT" && npm run build)
  SOURCE_HTML="$DIST_HTML"
elif [[ "$DOWNLOAD" -eq 1 || -z "$DIST_HTML" || ! -f "$DIST_HTML" ]]; then
  if [[ "$IS_REPO" -eq 1 && "$DOWNLOAD" -eq 0 ]]; then
    echo "[INFO] dist/index.html not found; building locally..."
    (cd "$ROOT" && npm run build)
    SOURCE_HTML="$DIST_HTML"
  else
    TEMP_FILE="$(mktemp "${TMPDIR:-/tmp}/strataweb.XXXXXX.html")"
    download_release_html "$TEMP_FILE"
    SOURCE_HTML="$TEMP_FILE"
  fi
else
  SOURCE_HTML="$DIST_HTML"
fi

if [[ ! -d "$BACKUP_DIR" ]]; then
  mkdir -p "$BACKUP_DIR"
  if [[ -f "$TARGET_DIR/index.html" ]]; then
    cp -f "$TARGET_DIR/index.html" "$BACKUP_DIR/index.html"
    echo "[INFO] Backed up original index.html to $BACKUP_DIR"
  fi
fi

cp -f "$SOURCE_HTML" "$TARGET_DIR/index.html"

echo "[OK] Deployed Material You status monitor to:"
echo "     - $TARGET_DIR/index.html"
