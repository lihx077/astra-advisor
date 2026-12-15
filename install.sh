#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SOURCE_PLUGIN_DIR="${SCRIPT_DIR}/plugin"
TARGET_DIR="${1:-${HOME}/.gemini/config/plugins/astra-advisor}"
SKIP_DOCTOR="${SKIP_DOCTOR:-0}"
PRESERVE_RULES="${PRESERVE_RULES:-0}"
MIGRATE_LEGACY="${MIGRATE_LEGACY:-0}"

RELEASE_FILES=(
  "plugin.json"
  "README.md"
  "rules/AGENTS.md"
  "skills/astra-advisor/SKILL.md"
  "skills/astra-advisor/scripts/ask_astra.py"
  "skills/astra-advisor/scripts/test_ask_astra.py"
  "skills/astra-advisor/scripts/schemas/review_score.schema.json"
  "skills/astra-advisor/scripts/schemas/advise_unblock.schema.json"
)

REQUIRED_FILES=(
  "plugin.json"
  "rules/AGENTS.md"
  "skills/astra-advisor/SKILL.md"
  "skills/astra-advisor/scripts/ask_astra.py"
  "skills/astra-advisor/scripts/schemas/review_score.schema.json"
  "skills/astra-advisor/scripts/schemas/advise_unblock.schema.json"
)

for rel in "${REQUIRED_FILES[@]}"; do
  if [[ ! -f "${SOURCE_PLUGIN_DIR}/${rel}" ]]; then
    echo "Error: source plugin bundle is incomplete (missing plugin/${rel})" >&2
    exit 1
  fi
done

find_python310() {
  for cand in python3 python; do
    if command -v "${cand}" >/dev/null 2>&1; then
      if "${cand}" -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)" >/dev/null 2>&1; then
        command -v "${cand}"
        return 0
      fi
    fi
  done
  return 1
}

PY_BIN="$(find_python310 || true)"
if [[ -z "${PY_BIN}" ]]; then
  echo "Error: Python 3.10+ is required on PATH before installing astra-advisor." >&2
  exit 1
fi

NORM_TARGET="$("${PY_BIN}" -c "import os, sys; p = os.path.abspath(os.path.expanduser(sys.argv[1])).rstrip('/'); print(p or '/')" "${TARGET_DIR}")"
NORM_HOME="$("${PY_BIN}" -c "import os; print(os.path.abspath(os.path.expanduser('~')).rstrip('/') or '/')")"

if [[ -z "${NORM_TARGET}" || "${NORM_TARGET}" == "/" || "${NORM_TARGET}" == "${NORM_HOME}" ]]; then
  echo "Error: refusing unsafe target path: ${NORM_TARGET}" >&2
  exit 1
fi

check_no_source_overlap() {
  "${PY_BIN}" -c "
import os, sys
repo = os.path.realpath(sys.argv[1])
target_raw = sys.argv[2]
target_real = os.path.realpath(target_raw)

def nearest_existing(p):
    cur = p
    while cur and not os.path.exists(cur):
        parent = os.path.dirname(cur)
        if not parent or parent == cur:
            break
        cur = parent
    return cur

def same_or_ancestor(a, b):
    a_norm = os.path.normcase(os.path.realpath(a))
    b_norm = os.path.normcase(os.path.realpath(b))
    if a_norm == b_norm or b_norm.startswith(a_norm + os.sep):
        return True
    # Case-insensitive fallback check even on macOS APFS/HFS+ where normcase is identity
    if a_norm.lower() == b_norm.lower() or b_norm.lower().startswith(a_norm.lower() + os.sep):
        # Verify whether nearest existing ancestor shares inode with repo or repo ancestor
        ne = nearest_existing(b)
        if os.path.exists(a) and os.path.exists(ne):
            cur = ne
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
    ne_b = nearest_existing(b)
    if os.path.exists(a) and os.path.exists(ne_b):
        cur = ne_b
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
    print(f'Error: refusing target path overlapping source repository: {target_raw}', file=sys.stderr)
    raise SystemExit(1)
" "${SCRIPT_DIR}" "$1"
}

check_no_source_overlap "${NORM_TARGET}"

check_no_symlink_ancestors() {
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
" "$1"
}

check_no_symlink_ancestors "${NORM_TARGET}"

verify_existing_ownership() {
  local dir="$1"
  if [[ ! -d "${dir}" ]]; then
    echo "Error: target exists and is not a directory: ${dir}" >&2
    exit 1
  fi
  if [[ ! -f "${dir}/plugin.json" ]]; then
    echo "Error: refusing to replace non-plugin directory (missing plugin.json): ${dir}" >&2
    exit 1
  fi
  local pname
  pname="$("${PY_BIN}" -c "import json, sys; print(json.load(open(sys.argv[1], encoding='utf-8')).get('name', ''))" "${dir}/plugin.json" 2>/dev/null || true)"
  if [[ "${pname}" != "astra-advisor" ]]; then
    echo "Error: refusing to replace directory owned by another plugin ('${pname}'): ${dir}" >&2
    exit 1
  fi
  local marker_ok=0
  if [[ -f "${dir}/.astra-advisor-managed" ]]; then
    local marker_val
    marker_val="$(tr -d '\r\n' < "${dir}/.astra-advisor-managed")"
    if [[ "${marker_val}" == "managed-by=astra-advisor-installer" ]]; then
      marker_ok=1
    fi
  fi
  if [[ "${marker_ok}" != "1" ]]; then
    if [[ "${MIGRATE_LEGACY}" == "1" && -f "${dir}/skills/astra-advisor/scripts/ask_astra.py" ]]; then
      echo "[install] Migrating pre-marker legacy installation (MIGRATE_LEGACY=1)..."
    else
      echo "Error: refusing to replace directory without valid .astra-advisor-managed marker (set MIGRATE_LEGACY=1 only for pre-marker installs): ${dir}" >&2
      exit 1
    fi
  fi
}

PARENT_DIR="$(dirname "${NORM_TARGET}")"
mkdir -p "${PARENT_DIR}"
check_no_symlink_ancestors "${PARENT_DIR}"
check_no_source_overlap "${NORM_TARGET}"

# Kernel-managed flock on FD 9 (automatically released on process exit/crash, zero stale lock dirs)
LOCK_FILE="${PARENT_DIR}/.astra-advisor.install.lock"
exec 9>"${LOCK_FILE}"
"${PY_BIN}" -c "
import fcntl, sys, time
deadline = time.monotonic() + 15.0
while True:
    try:
        fcntl.flock(9, fcntl.LOCK_EX | fcntl.LOCK_NB)
        break
    except BlockingIOError:
        if time.monotonic() >= deadline:
            print('Error: timed out waiting for exclusive install lock', file=sys.stderr)
            raise SystemExit(1)
        time.sleep(0.1)
"

NONCE="$("${PY_BIN}" -c "import secrets; print(secrets.token_hex(4))")"
STAGE_DIR="${PARENT_DIR}/.astra-advisor.staging.${NONCE}"
BACKUP_DIR="${PARENT_DIR}/.astra-advisor.backup.${NONCE}"
TRANSACTION_DONE=0

cleanup_on_exit() {
  local rc=$?
  if [[ -d "${STAGE_DIR}" ]]; then
    rm -rf "${STAGE_DIR}" 2>/dev/null || true
  fi
  if [[ "${TRANSACTION_DONE}" != "1" && -d "${BACKUP_DIR}" && ! -e "${NORM_TARGET}" ]]; then
    echo "[install] Rolling back previous installation..." >&2
    mv "${BACKUP_DIR}" "${NORM_TARGET}" || true
  fi
  exec 9>&- 2>/dev/null || true
  exit "${rc}"
}
trap cleanup_on_exit EXIT

# Full target safety & ownership verification INSIDE exclusive flock
check_no_symlink_ancestors "${NORM_TARGET}"
check_no_source_overlap "${NORM_TARGET}"
HAD_EXISTING=0
if [[ -e "${NORM_TARGET}" ]]; then
  verify_existing_ownership "${NORM_TARGET}"
  HAD_EXISTING=1
fi

echo "[install] Staging release plugin files..."
mkdir -p "${STAGE_DIR}"
for rel in "${RELEASE_FILES[@]}"; do
  if [[ -f "${SOURCE_PLUGIN_DIR}/${rel}" ]]; then
    mkdir -p "${STAGE_DIR}/$(dirname "${rel}")"
    cp "${SOURCE_PLUGIN_DIR}/${rel}" "${STAGE_DIR}/${rel}"
  fi
done
printf 'managed-by=astra-advisor-installer\n' > "${STAGE_DIR}/.astra-advisor-managed"
chmod +x "${STAGE_DIR}/skills/astra-advisor/scripts/ask_astra.py" || true

for rel in "${REQUIRED_FILES[@]}"; do
  if [[ ! -f "${STAGE_DIR}/${rel}" ]]; then
    echo "Error: staged plugin copy failed integrity check (missing ${rel})." >&2
    exit 1
  fi
done

if [[ "${HAD_EXISTING}" == "1" ]]; then
  LEGACY_STATS="${NORM_TARGET}/.usage_stats.jsonl"
  if [[ -f "${LEGACY_STATS}" ]]; then
    if ! "${PY_BIN}" "${STAGE_DIR}/skills/astra-advisor/scripts/ask_astra.py" --migrate-stats-from "${LEGACY_STATS}" >/dev/null; then
      echo "Error: failed to safely migrate legacy usage stats from ${LEGACY_STATS}; aborting upgrade." >&2
      exit 1
    fi
    echo "[install] Safely sanitized & merged legacy usage ledger into user state directory."
  fi

  OLD_RULES="${NORM_TARGET}/rules/AGENTS.md"
  NEW_RULES="${STAGE_DIR}/rules/AGENTS.md"
  if [[ -f "${OLD_RULES}" && -f "${NEW_RULES}" ]] && ! cmp -s "${OLD_RULES}" "${NEW_RULES}"; then
    STAMP="$(date +%Y%m%d_%H%M%S)"
    RULES_BAK="${PARENT_DIR}/astra-advisor.AGENTS.backup.${STAMP}.${NONCE}.md"
    cp "${OLD_RULES}" "${RULES_BAK}"
    if [[ "${PRESERVE_RULES}" == "1" ]]; then
      cp "${OLD_RULES}" "${NEW_RULES}"
      echo "[install] Preserved existing customized rules/AGENTS.md (backup: ${RULES_BAK})"
    else
      echo "[install] Backed up modified rules/AGENTS.md to: ${RULES_BAK}"
    fi
  fi
  echo "[install] Upgrading existing installation safely (with rollback protection)..."
  mv "${NORM_TARGET}" "${BACKUP_DIR}"
else
  echo "[install] Installing plugin to: ${NORM_TARGET}"
fi

mv "${STAGE_DIR}" "${NORM_TARGET}"
rm -rf "${BACKUP_DIR}"
TRANSACTION_DONE=1

echo "[install] Plugin files installed successfully at: ${NORM_TARGET}"

if [[ "${SKIP_DOCTOR}" != "1" ]]; then
  echo "[install] Running zero-quota environment check (--doctor)..."
  if ! "${PY_BIN}" "${NORM_TARGET}/skills/astra-advisor/scripts/ask_astra.py" --doctor; then
    echo "[install] Files are installed, but --doctor reported unresolved runtime prerequisites (see hints above)." >&2
    exit 1
  fi
fi

echo ""
echo "All checks passed! Open Antigravity and verify 'astra-advisor' in Customizations -> Plugins."
