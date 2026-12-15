#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TARGET_DIR="${1:-${HOME}/.gemini/config/plugins/astra-advisor}"
ALLOW_LEGACY="${ALLOW_LEGACY:-0}"

PY_BIN="$(command -v python3 || command -v python || true)"
if [[ -z "${PY_BIN}" ]]; then
  echo "Error: Python 3 is required to verify plugin ownership before uninstalling." >&2
  exit 1
fi

NORM_TARGET="$("${PY_BIN}" -c "import os, sys; p = os.path.abspath(os.path.expanduser(sys.argv[1])).rstrip('/'); print(p or '/')" "${TARGET_DIR}")"
NORM_HOME="$("${PY_BIN}" -c "import os; print(os.path.abspath(os.path.expanduser('~')).rstrip('/') or '/')")"

if [[ -z "${NORM_TARGET}" || "${NORM_TARGET}" == "/" || "${NORM_TARGET}" == "${NORM_HOME}" ]]; then
  echo "Error: refusing unsafe uninstall path: ${NORM_TARGET}" >&2
  exit 1
fi

# Bidirectional source repository overlap check using realpath + os.path.samefile (macOS case-insensitive safe)
"${PY_BIN}" -c "
import os, sys
repo = os.path.realpath(sys.argv[1])
target_raw = sys.argv[2]
target_real = os.path.realpath(target_raw)

def same_or_ancestor(a, b):
    a_norm = os.path.normcase(os.path.realpath(a))
    b_norm = os.path.normcase(os.path.realpath(b))
    if a_norm == b_norm or b_norm.startswith(a_norm + os.sep):
        return True
    if os.path.exists(a) and os.path.exists(b):
        cur = b
        while True:
            try:
                if os.path.samefile(a, cur):
                    return True
            except OSError:
                pass
            parent = os.path.dirname(cur)
            if not parent or parent == cur:
                break
            cur = parent
    return False

if same_or_ancestor(repo, target_real) or same_or_ancestor(target_real, repo):
    print(f'Error: refusing uninstall path overlapping source repository: {target_raw}', file=sys.stderr)
    raise SystemExit(1)
" "${SCRIPT_DIR}" "${NORM_TARGET}"

"${PY_BIN}" -c "
import os, sys
p = sys.argv[1]
while True:
    if os.path.lexists(p) and os.path.islink(p):
        print(f'Error: refusing path with symlink ancestor: {p}', file=sys.stderr)
        raise SystemExit(1)
    parent = os.path.dirname(p)
    if not parent or parent == p:
        break
    p = parent
" "${NORM_TARGET}"

if [[ ! -e "${NORM_TARGET}" && ! -L "${NORM_TARGET}" ]]; then
  echo "[uninstall] Plugin not installed at: ${NORM_TARGET}"
  exit 0
fi

if [[ ! -d "${NORM_TARGET}" || ! -f "${NORM_TARGET}/plugin.json" ]]; then
  echo "Error: refusing to remove non-plugin directory: ${NORM_TARGET}" >&2
  exit 1
fi

PNAME="$("${PY_BIN}" -c "import json, sys; print(json.load(open(sys.argv[1], encoding='utf-8')).get('name', ''))" "${NORM_TARGET}/plugin.json" 2>/dev/null || true)"
if [[ "${PNAME}" != "astra-advisor" ]]; then
  echo "Error: refusing to remove directory owned by another plugin ('${PNAME}'): ${NORM_TARGET}" >&2
  exit 1
fi

MARKER_OK=0
if [[ -f "${NORM_TARGET}/.astra-advisor-managed" ]]; then
  MARKER_VAL="$(tr -d '\r\n' < "${NORM_TARGET}/.astra-advisor-managed")"
  if [[ "${MARKER_VAL}" == "managed-by=astra-advisor-installer" ]]; then
    MARKER_OK=1
  fi
fi

if [[ "${MARKER_OK}" != "1" ]]; then
  if [[ "${ALLOW_LEGACY}" != "1" || ! -f "${NORM_TARGET}/skills/astra-advisor/scripts/ask_astra.py" ]]; then
    echo "Error: refusing to remove directory without valid .astra-advisor-managed marker (set ALLOW_LEGACY=1 only for pre-marker installs): ${NORM_TARGET}" >&2
    exit 1
  fi
fi

PARENT_DIR="$(dirname "${NORM_TARGET}")"
LOCK_DIR="${PARENT_DIR}/.astra-advisor.install.lock"
LOCK_HELD=0
if [[ -d "${PARENT_DIR}" ]]; then
  LOCK_WAIT=0
  while ! mkdir "${LOCK_DIR}" 2>/dev/null; do
    LOCK_WAIT=$((LOCK_WAIT + 1))
    if [[ "${LOCK_WAIT}" -ge 150 ]]; then
      echo "Error: timed out waiting for exclusive install lock: ${LOCK_DIR}" >&2
      exit 1
    fi
    sleep 0.1
  done
  LOCK_HELD=1
  trap 'if [[ "${LOCK_HELD}" == "1" ]]; then rmdir "${LOCK_DIR}" 2>/dev/null || true; fi' EXIT
fi

rm -rf "${NORM_TARGET}"
echo "[uninstall] Removed verified astra-advisor plugin directory: ${NORM_TARGET}"
