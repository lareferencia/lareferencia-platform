#!/usr/bin/env bash
# =============================================================================
# lock.sh — one docker.sh operation at a time per checkout.
#
# Two operations running together (a cron backup during `up --build`, two
# terminals, the wizard and a CLI call...) race on Docker/.env, target/,
# images, logs and containers. Every command that changes something takes this
# lock; queries (ps, logs, health, status...) do not.
#
# Public API:
#   lock::acquire <label>    waits up to LR_LOCK_WAIT seconds (default 900) for
#                            the lock, then fails. Re-entrant: docker.sh calls
#                            made by the holder (exported LR_LOCK_HELD) pass.
#   lock::release
#
# The lock is a directory (mkdir is atomic everywhere; flock is missing on
# macOS) holding the owner's pid. A lock whose process no longer exists is
# stale and is taken over.
# =============================================================================

LOCK_DIR="${SCRIPT_DIR}/.docker.sh.lock"

_lock::owner_pid() {
  head -n 1 "${LOCK_DIR}/owner" 2>/dev/null | cut -d' ' -f1
}

_lock::try() {
  mkdir "${LOCK_DIR}" 2>/dev/null || return 1
  printf '%s %s\n' "$$" "$1" > "${LOCK_DIR}/owner"
}

lock::acquire() {
  local label="$1"
  [ "${LR_LOCK_HELD:-}" = "${LOCK_DIR}" ] && return 0

  local wait waited=0 pid announced=false
  wait="$(config::get LR_LOCK_WAIT 900)"
  [[ "${wait}" =~ ^[0-9]+$ ]] || wait=900

  until _lock::try "${label}"; do
    pid="$(_lock::owner_pid)"
    if [ -n "${pid}" ] && ! kill -0 "${pid}" 2>/dev/null; then
      # The holder died without releasing it.
      rm -rf "${LOCK_DIR}"
      continue
    fi
    if [ -z "${pid}" ] && [ "${waited}" -ge 2 ]; then
      # Created but never filled (killed between mkdir and write).
      rm -rf "${LOCK_DIR}"
      continue
    fi
    if [ "${waited}" -ge "${wait}" ]; then
      ui::error "❌ Another docker.sh operation is still running: $(cat "${LOCK_DIR}/owner" 2>/dev/null || echo unknown)"
      ui::error "   Try again when it finishes (lock: ${LOCK_DIR#"${ROOT_DIR}/"}; LR_LOCK_WAIT=${wait}s)."
      return 1
    fi
    if [ "${announced}" = false ]; then
      ui::warn "⏳ Waiting for another docker.sh operation to finish: $(cat "${LOCK_DIR}/owner" 2>/dev/null || echo unknown)"
      announced=true
    fi
    sleep 1
    waited=$((waited + 1))
  done

  LR_LOCK_HELD="${LOCK_DIR}"
  export LR_LOCK_HELD
  trap lock::release EXIT
}

lock::release() {
  [ "$(_lock::owner_pid)" = "$$" ] && rm -rf "${LOCK_DIR}"
  return 0
}
