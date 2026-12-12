#!/usr/bin/env bash
# =============================================================================
# data.sh — "DataStore": host directories bind-mounted into the containers.
#
# Public API:
#   data::ensure_volume_directories    creates elasticsearch dirs owned by its user
#   data::check_owner                  fails when Docker/volume belongs to another
#                                      compose project (never writes the marker)
#   data::claim_instance               Docker/volume belongs to ONE compose project:
#                                      fails when another project already uses it
#   data::reset_paths                  lists dirs (relative to ROOT_DIR) wiped by reset
#   data::vufind_runtime_path          VuFind runtime dir inside the VuFind checkout
#   data::clean                        wipes data::reset_paths (keeps tracked files)
#                                      and data::vufind_runtime_path
#   data::reset_all                    containers + data + cloned modules
#                                      (modules with local work are kept)
# =============================================================================

# Elasticsearch runs as uid 1000 / gid 0 (official image).
ES_UID=1000
ES_GID=0
INSTANCE_MARKER="${VOLUME_DIR}/.lr-instance"

# The directories are given to the Elasticsearch user instead of being made
# world-writable; nothing to do while the elastic module is not used.
data::ensure_volume_directories() {
  local es_dir="${VOLUME_DIR}/elasticsearch"
  mkdir -p "${es_dir}/data" "${es_dir}/log" 2>/dev/null || true

  module::is_on elastic || selection::has elasticsearch || return 0
  cmd::exists docker || return 0
  # Already owned by the Elasticsearch user: nothing to fix.
  [ -z "$(find "${es_dir}" ! -uid "${ES_UID}" -print -quit 2>/dev/null || echo x)" ] && return 0

  docker run --rm -v "${VOLUME_DIR}:/vol" alpine \
    sh -c "mkdir -p /vol/elasticsearch/data /vol/elasticsearch/log && chown -R ${ES_UID}:${ES_GID} /vol/elasticsearch && chmod -R u+rwX,g+rwX,o-w /vol/elasticsearch" 2>/dev/null || true
}

# The bind mounts of docker-compose.yml are fixed paths under Docker/volume:
# two compose projects of the same checkout (another SERVICE_PREFIX) would share
# databases and indexes. The first project that starts owns the data; another
# one is refused until the owner is changed on purpose.
data::instance_owner() {
  [ -f "${INSTANCE_MARKER}" ] || return 0
  head -n 1 "${INSTANCE_MARKER}" 2>/dev/null || true
}

data::check_owner() {
  compose::export_service_prefix
  local owner
  owner="$(data::instance_owner)"

  if [ -n "${owner}" ] && [ "${owner}" != "${COMPOSE_PROJECT_NAME}" ]; then
    ui::error "❌ The data in ${VOLUME_DIR#"${ROOT_DIR}/"} belongs to compose project '${owner}',"
    ui::error "   but this command runs as project '${COMPOSE_PROJECT_NAME}' (SERVICE_PREFIX changed?)."
    ui::error "   Two projects must not share databases and indexes. Either:"
    ui::error "   - restore SERVICE_PREFIX so the project is '${owner}' again, or"
    ui::error "   - stop project '${owner}' (docker compose -p ${owner} down) and hand the data over:"
    ui::error "       rm ${INSTANCE_MARKER#"${ROOT_DIR}/"}"
    ui::error "   A separate installation needs its own checkout (its own Docker/volume)."
    return 1
  fi
}

data::claim_instance() {
  data::check_owner || return 1
  if [ -z "$(data::instance_owner)" ]; then
    mkdir -p "${VOLUME_DIR}"
    printf '%s\n' "${COMPOSE_PROJECT_NAME}" > "${INSTANCE_MARKER}"
  fi
}

data::reset_paths() {
  local rel_data="${DATA_DIR#${ROOT_DIR}/}"
  local rel_volume="${VOLUME_DIR#${ROOT_DIR}/}"
  printf "%s\n" \
    "${rel_data}" \
    "${rel_volume}/postgres" \
    "${rel_volume}/solr" \
    "${rel_volume}/elasticsearch" \
    "${rel_volume}/lareferencia" \
    "${rel_volume}/vufind" \
    "${rel_volume}/vufind-db"
}

# vufind-web mounts the VuFind checkout and, inside it, local/docker/{config,cache,...}.
# On Linux the Docker daemon creates those mountpoints as root and the entrypoint
# (root) writes .installed and httpd-vufind.conf there: nothing in it is part of
# the VuFind checkout, and the host user cannot delete it without fixing
# permissions first. A stale .installed would also skip the VuFind setup after
# Docker/volume/vufind was wiped.
data::vufind_runtime_path() {
  echo "${VUFIND_DIR#${ROOT_DIR}/}/local/docker"
}

data::clean() {
  local paths=() p vufind_runtime
  for p in $(data::reset_paths); do paths+=("${p}"); done
  vufind_runtime="$(data::vufind_runtime_path)"

  echo "--- Surgically cleaning data in explicitly mapped directories ---"

  if cmd::exists docker && [ "$(id -u)" != 0 ]; then
    echo "Giving data directories back to the host user using Docker..."
    local targets=""
    for p in "${paths[@]}" "${vufind_runtime}"; do targets="${targets} /workspace/${p}"; done
    # Files written by containers (postgres, solr, root...) become the host
    # user's, so they can be deleted without making anything world-writable.
    docker run --rm -v "${ROOT_DIR}:/workspace" alpine sh -c \
      "chown -R $(id -u):$(id -g) ${targets} 2>/dev/null" || true
  fi

  if git::is_repo "${ROOT_DIR}"; then
    git -C "${ROOT_DIR}" clean -fdx -- "${paths[@]}"
  else
    for p in "${paths[@]}"; do
      # Empty the directory but keep it (and its .gitkeep).
      [ -d "${ROOT_DIR}/${p}" ] && find "${ROOT_DIR}/${p}" -mindepth 1 ! -name '.gitkeep' -exec rm -rf {} + 2>/dev/null || true
    done
  fi

  # Not covered by git clean: it lives in the VuFind checkout (a separate repository).
  rm -rf "${ROOT_DIR:?}/${vufind_runtime}" 2>/dev/null \
    || ui::warn "Could not remove ${vufind_runtime} (owned by root?): sudo rm -rf ${ROOT_DIR}/${vufind_runtime}"

  # No data left: the next project to start owns Docker/volume.
  rm -f "${INSTANCE_MARKER}"
}

# True when <module> is a git checkout of its own holding work that exists
# nowhere else: uncommitted changes, stashes, or commits (on a branch or on the
# current, possibly detached, HEAD) not on any remote branch or tag.
# A directory that is not a checkout of its own (an interrupted clone) has none.
data::module_has_local_work() {
  local dir="${ROOT_DIR}/$1" top
  top="$(git -C "${dir}" rev-parse --show-toplevel 2>/dev/null || true)"
  [ -n "${top}" ] || return 1
  [ "$(cd "${top}" && pwd -P)" = "$(cd "${dir}" && pwd -P)" ] || return 1
  git -C "${dir}" rev-parse --verify --quiet HEAD >/dev/null 2>&1 || return 1

  [ -n "$(git -C "${dir}" status --porcelain 2>/dev/null)" ] && return 0
  [ -n "$(git -C "${dir}" stash list 2>/dev/null | head -n 1)" ] && return 0
  # HEAD too: githelper leaves the modules on a detached HEAD, where a new
  # commit belongs to no branch. Remote tags count as published (tag installs).
  [ -n "$(git -C "${dir}" log --oneline HEAD --branches --not --remotes --tags -n 1 2>/dev/null)" ] && return 0
  return 1
}

# Full surgical reset: containers/volumes, mapped data and cloned modules.
data::reset_all() {
  # Checked before anything is stopped or deleted: the data (and its marker)
  # of another project must survive a reset run under the wrong SERVICE_PREFIX.
  data::check_owner || return 1

  echo "--- Loading cloned workspace modules from workspace.ini ---"
  local modules=() m listing
  listing="$(workspace::cloned_modules)" || exit 1
  local kept=()
  while IFS= read -r m; do
    [ -n "${m}" ] || continue
    if data::module_has_local_work "${m}"; then
      kept+=("${m}")
    else
      modules+=("${m}")
    fi
  done <<< "${listing}"

  echo "--- Stopping and removing all containers, networks and volumes ---"
  "${DOCKER_SH}" down v || true

  data::clean

  echo "--- Removing cloned workspace modules ---"
  workspace::remove_modules ${modules[@]+"${modules[@]}"}

  if [ "${#kept[@]}" -gt 0 ]; then
    ui::warn "⚠️  Kept modules with local work (uncommitted changes, stashes or unpushed commits):"
    for m in "${kept[@]}"; do ui::warn "   - ${m}"; done
    ui::warn "   Push or save that work, then delete them by hand if needed."
  fi
}
