#!/usr/bin/env bash
# =============================================================================
# config.sh — "Config": reads and writes settings persisted in Docker/.env.
#
# Public API:
#   config::ensure_file                 creates .env from .env.example if absent
#   config::get <KEY> [default]         prints the value (or default when empty)
#   config::set <KEY> <value> [file]    creates or replaces KEY=value (no write
#                                       when the value is already the same)
#   config::unset <KEY> [file]          removes every KEY= line
#   config::read_only                   true while a query command runs (ps, logs...):
#                                       nothing is written to .env (see compose::persist)
#   config::apply_resource_profile <low|medium|high|custom>
#   config::check_memory_fit            warns when a JVM heap does not fit its container limit
# =============================================================================

# Set by query commands (ps, logs, health, shell...) before calling dc.
LR_CONFIG_READ_ONLY="${LR_CONFIG_READ_ONLY:-false}"

config::read_only() {
  [ "${LR_CONFIG_READ_ONLY}" = true ]
}

config::ensure_file() {
  [ -f "${ENV_FILE}" ] && return 0
  if [ -f "${ENV_EXAMPLE}" ]; then
    cp "${ENV_EXAMPLE}" "${ENV_FILE}"
  else
    touch "${ENV_FILE}"
  fi
}

config::get() {
  local key="$1"
  local default_value="${2:-}"
  local value=""

  if [ -f "${ENV_FILE}" ]; then
    # Last occurrence wins; surrounding whitespace and quotes are stripped.
    value="$(awk -v k="${key}" '
      $0 ~ "^[[:space:]]*"k"[[:space:]]*=" { idx = index($0, "="); v = substr($0, idx + 1) }
      END {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
        gsub(/^"|"$/, "", v)
        gsub(/^'\''|'\''$/, "", v)
        print v
      }' "${ENV_FILE}" || true)"
  fi

  printf "%s\n" "${value:-${default_value}}"
}

config::set() {
  local key="$1"
  local value="$2"
  local file="${3:-$ENV_FILE}"

  config::ensure_file

  # Same value already stored: do not rewrite the file (no mtime change, no
  # race with another reader).
  if [ "${file}" = "${ENV_FILE}" ] && grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}" \
     && [ "$(config::get "${key}")" = "${value}" ]; then
    return 0
  fi

  if grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}"; then
    sed -E "s|^([[:space:]]*${key}[[:space:]]*=).*$|\1${value}|g" "${file}" > "${file}.tmp"
    mv "${file}.tmp" "${file}"
  else
    printf "%s=%s\n" "${key}" "${value}" >> "${file}"
  fi
}

config::unset() {
  local key="$1"
  local file="${2:-$ENV_FILE}"
  [ -f "${file}" ] || return 0
  grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}" || return 0
  grep -Ev "^[[:space:]]*${key}[[:space:]]*=" "${file}" > "${file}.tmp" || true
  mv "${file}.tmp" "${file}"
}

# Keys of a profile file (KEY=value lines, comments ignored).
_config::profile_keys() {
  sed -nE 's/^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=.*/\1/p' "$1"
}

# Copies every KEY=value of Docker/profiles/<profile>.env into .env. Keys set by
# another preset but absent from this one are removed, so compose falls back to
# its default instead of keeping a value of the previous preset.
config::apply_resource_profile() {
  local profile="$1"
  local profile_file="${SCRIPT_DIR}/profiles/${profile}.env"

  if [ ! -f "${profile_file}" ]; then
    ui::error "Error: Profile file ${profile_file} not found."
    return 1
  fi

  ui::info "Applying resource profile: ${profile}..."

  local wanted other key
  wanted="$(_config::profile_keys "${profile_file}")"
  for other in "${SCRIPT_DIR}"/profiles/*.env; do
    [ "${other}" = "${profile_file}" ] && continue
    for key in $(_config::profile_keys "${other}"); do
      printf '%s\n' "${wanted}" | grep -Fxq "${key}" || config::unset "${key}"
    done
  done

  local line
  while IFS= read -r line || [ -n "$line" ]; do
    [[ "$line" =~ ^#.*$ ]] && continue
    [[ -z "$line" ]] && continue
    [[ "$line" == *"="* ]] || continue
    config::set "${line%%=*}" "${line#*=}"
  done < "${profile_file}"

  config::set "LR_RESOURCE_PROFILE" "${profile}"
  config::check_memory_fit || true
}

# _config::to_mb <size>   "2g" / "1536M" / "512m" → megabytes (empty when unknown)
_config::to_mb() {
  local v
  v="$(text::lower "$1")"
  case "${v}" in
    *g) echo $(( ${v%g} * 1024 )) ;;
    *m) echo "${v%m}" ;;
    *)  echo "" ;;
  esac
}

# A JVM heap close to (or above) the container limit ends in OOM kills: heap +
# metaspace + threads + off-heap must fit. Warns (does not fail) when the heap
# exceeds 75% of the limit. Defaults mirror docker-compose.yml.
config::check_memory_fit() {
  local row name heap_key heap_default mem_key mem_default heap mem heap_mb mem_mb ok=0
  for row in "Solr LR_SOLR_HEAP 2g LR_MEM_SOLR 2G" "Elasticsearch LR_ELASTIC_HEAP 1g LR_MEM_ELASTIC 2G"; do
    read -r name heap_key heap_default mem_key mem_default <<< "${row}"
    heap="$(config::get "${heap_key}" "${heap_default}")"
    mem="$(config::get "${mem_key}" "${mem_default}")"
    heap_mb="$(_config::to_mb "${heap}")"
    mem_mb="$(_config::to_mb "${mem}")"
    [[ "${heap_mb}" =~ ^[0-9]+$ && "${mem_mb}" =~ ^[0-9]+$ ]] || continue
    if [ $(( heap_mb * 4 )) -gt $(( mem_mb * 3 )) ]; then
      ui::warn "⚠️  ${name}: heap ${heap} (${heap_key}) does not fit the container limit ${mem} (${mem_key}); keep the heap at most 75% of the limit."
      ok=1
    fi
  done
  return "${ok}"
}
