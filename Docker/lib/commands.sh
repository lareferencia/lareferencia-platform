#!/usr/bin/env bash
# =============================================================================
# commands.sh — One function per CLI command (`./Docker/docker.sh <command>`).
#
# This is the command-line controller/view: it parses arguments, prints and
# delegates the work to the services in lib/*.sh.
#
# docker.sh maps the command name to a `command::<name>` function using the
# COMMANDS table at the bottom of this file. Adding a command = writing the
# function + one line in the table.
# =============================================================================

# --- help ---------------------------------------------------------------------------

command::help() {
  cat <<USAGE
Usage: ./Docker/docker.sh <command> [options]

Core Commands:
  wizard               Start the interactive assistant (RECOMMENDED)
  up [--build]         Start active modules
  down                 Stop and remove containers
  start/stop/restart   Manage existing containers
  build [service...]   Compile sources and build images
  ps / logs / health   Monitoring
  modules <on|off>     Enable/disable modules (vufind, elastic, watch, oai)
  res <profile>        Apply resource profile (low, medium, high, custom)
  init-db              Migrate database
  postgres <action>    PostgreSQL major version: status | upgrade | rollback | remove-legacy
  solr stage           Copy the Solr cores from their modules into Docker/solr (no container change)
  solr update-config   Stage + apply the core configuration to Solr, keeping the index
  solr verify          Check modules == staging == configuration installed in Solr
  solr migrate         Install pending incompatible schemas with an empty index (then reindex)
  solr status          Staged sources, pending schema migrations and reindexes
  prune                Reclaim disk space: images of previous La Referencia builds
  reset-data           Clean Docker/data
  backup-db [dir]      Dump the databases now (gzip) into <dir>/db_<date>/
  backup-db --schedule [dir]   Daily database-only dump at 03:xx (keeps 7 days)
  backup-db --unschedule       Disable the daily database-only dump
  backup-db --status           Show the daily database-only dump schedule
  backup-prune <db|snapshot> <dir> [days]
                       Remove expired backups of THIS installation (used by the plans)
  shell <service>      Start a bash shell in a running container
  lrshell-interactive  Start interactive session in the shell container
  dc <args>            Run docker compose with this instance's environment

Options for 'up':
  --build              Compile sources and rebuild images first
  --no-cache           Build images without Docker cache
  --pull-modules       Pull updates for the Java workspace modules
  --prefix=<name>      Set SERVICE_PREFIX
  --offset=<n>         Set SERVICES_PORT_OFFSET
  --module <m>         Start only module <m> (repeatable)
  --vufind --elastic --watch --oai   Shortcuts for --module <m>
  <service...>         Start only these compose services

Variables in Docker/.env:
  SERVICE_PREFIX       Instance isolation
  SERVICES_PORT_OFFSET Port shifting
  LR_BUILD_PROFILE     Maven profile (ibict, rcaap, lareferencia)
USAGE
}

# --- wizard ---------------------------------------------------------------------------

command::wizard() {
  wizard::require_docker
  config::ensure_file
  compose::export_service_prefix
  wizard::main
}

# --- up ---------------------------------------------------------------------------------
#
#   1. parse options               → UP_* variables
#   2. choose services             → SELECTED_SERVICES / SELECTED_PROFILES
#   3. prepare host (VuFind checkout, volumes)
#   4. build when asked or when images are missing (also runs init-db)
#   5. docker compose up

_up::parse_args() {
  UP_BUILD=false
  UP_NO_CACHE=false
  UP_PULL_MODULES=false
  UP_EXPLICIT_VUFIND=false   # user explicitly asked for a VuFind service
  UP_MODULES=()
  UP_SERVICES=()

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --build)        UP_BUILD=true ;;
      --no-cache)     UP_NO_CACHE=true ;;
      --pull-modules) UP_PULL_MODULES=true ;;
      --prefix=*)     config::set SERVICE_PREFIX "${1#*=}" ;;
      --offset=*)     settings::set_port_offset "${1#*=}" || exit 1 ;;
      --module)       shift; UP_MODULES+=("$1") ;;
      --vufind)       UP_MODULES+=(vufind) ;;
      --elastic)      UP_MODULES+=(elastic) ;;
      --watch)        UP_MODULES+=(watch) ;;
      --oai)          UP_MODULES+=(oai) ;;
      *)              UP_SERVICES+=("$1") ;;
    esac
    shift
  done
}

_up::select_services() {
  selection::clear

  if [ "${#UP_SERVICES[@]}" -gt 0 ]; then
    selection::add_services "${UP_SERVICES[@]}"
    selection::needs_vufind && UP_EXPLICIT_VUFIND=true
    return 0
  fi

  # No explicit services: requested modules, or every enabled module.
  local modules=() m
  if [ "${#UP_MODULES[@]}" -gt 0 ]; then
    for m in "${UP_MODULES[@]}"; do
      module::validate "${m}"
      list::contains "${m}" ${modules[@]+"${modules[@]}"} || modules+=("${m}")
    done
  else
    for m in $(module::enabled); do modules+=("${m}"); done
  fi

  local resolved=()
  for m in $(module::with_dependencies ${modules[@]+"${modules[@]}"}); do resolved+=("${m}"); done

  selection::add_modules ${resolved[@]+"${resolved[@]}"}

  if list::contains vufind ${resolved[@]+"${resolved[@]}"} || list::contains watch ${resolved[@]+"${resolved[@]}"}; then
    UP_EXPLICIT_VUFIND=true
  fi
  return 0
}

command::up() {
  _up::parse_args "$@"
  pg::ensure_compatible   # compose would start postgres (directly or as a dependency)
  _up::select_services
  selection::drop_vufind_if_not_cloned "${UP_EXPLICIT_VUFIND}"
  # Before anything is built, stopped or recreated.
  compose::check_host_conflicts ${SELECTED_SERVICES[@]+"${SELECTED_SERVICES[@]}"} || exit 1
  data::claim_instance || exit 1

  vufind::ensure_for_selection
  data::ensure_volume_directories

  if [ "${UP_BUILD}" = false ] && ! build::images_exist; then
    ui::warn "⚠️  First-time run or missing Docker images detected. Forcing initial build..."
    UP_BUILD=true
    UP_PULL_MODULES=true
  fi

  local up_args=(up -d --remove-orphans)
  if [ "${UP_BUILD}" = true ]; then
    workspace::ensure_java_modules "${UP_PULL_MODULES}"
    build::all "${UP_NO_CACHE}"
    db::init
    up_args+=(--force-recreate --build)
  elif selection::has solr; then
    solr::ensure_staged
  fi

  system::retry_on_network_error selection::run "${up_args[@]}"
}

# --- down -------------------------------------------------------------------------------
#   down [v] [compose args...]     "v" also removes named volumes

command::down() {
  # Every profile, so containers of disabled modules are removed too.
  local profiles=() m
  for m in $(module::all); do profiles+=("$(module::cli_profile "${m}")"); done

  local down_args=(down --remove-orphans)
  if [ "${1:-}" = "v" ]; then
    down_args+=(--volumes)
    shift
  fi

  compose::run_with_profiles "${profiles[@]}" -- "${down_args[@]}" "$@"
}

# --- start / stop / restart -----------------------------------------------------------
#   <action> [service...]          default: services of every enabled module

_lifecycle::select() {
  selection::from_args_or_enabled "$@"
  local explicit=false
  [ "$#" -gt 0 ] && selection::needs_vufind && explicit=true
  selection::drop_vufind_if_not_cloned "${explicit}"
  vufind::ensure_for_selection
}

# Only when postgres itself is targeted (the nightly backup restarts solr & co.
# without touching postgres, and must keep working).
_lifecycle::guard_postgres() {
  if selection::has postgres; then
    pg::ensure_compatible
  fi
  return 0
}

# Solr bind-mounts its core templates: never (re)start it without them.
_lifecycle::ensure_solr_staged() {
  if selection::has solr; then
    solr::ensure_staged
  fi
  return 0
}

command::start() {
  _lifecycle::select "$@"
  data::claim_instance || exit 1
  _lifecycle::guard_postgres
  data::ensure_volume_directories
  _lifecycle::ensure_solr_staged
  selection::run start
}

command::stop() {
  _lifecycle::select "$@"
  selection::run stop
}

command::restart() {
  _lifecycle::select "$@"
  data::claim_instance || exit 1
  _lifecycle::guard_postgres
  data::ensure_volume_directories
  _lifecycle::ensure_solr_staged
  selection::run restart
}

# --- build ---------------------------------------------------------------------------------
#   build [service...]             default: services of every enabled module
#   - frontends + Java when harvester is selected
#   - Java only when another Java service is selected

command::build() {
  _lifecycle::select "$@"
  workspace::ensure_java_modules false

  if selection::is_empty || selection::has solr; then
    solr::stage
  fi

  if selection::is_empty || selection::has harvester; then
    build::components
  elif selection::has_java_service; then
    build::java
  fi

  system::retry_on_network_error selection::run build
  images::cleanup_after_build
}

# --- simple pass-through commands ------------------------------------------------------------

command::dc()   { dc "$@"; }
command::ps()   { dc ps; }
command::logs() { dc logs "$@"; }
command::pull() { system::retry_on_network_error dc pull vufind-db postgres elasticsearch vufind-scss-watch; }
command::prune() { images::prune_all; }

command::health() {
  dc ps   # also exports LR_PORT_* for the checks below
  echo -e "\nEndpoints:"
  local check name port
  for check in "VuFind:${LR_PORT_VUFIND_WEB:-8080}" \
               "Harvester:${LR_PORT_HARVESTER:-8090}" \
               "Entity REST:${LR_PORT_ENTITY_REST:-8094}" \
               "OAI PMH:${LR_PORT_OAI:-8096}"; do
    name="${check%%:*}"
    port="${check##*:}"
    curl -fsS -o /dev/null -w "${name}: http://localhost:${port} -> %{http_code}\n" "http://localhost:${port}/" || true
  done
}

command::shell() {
  local service="${1:-}"
  if [ -z "${service}" ]; then
    echo "Usage: shell <service>"
    exit 1
  fi
  dc exec "${service}" bash
}

# --- database / lrshell ----------------------------------------------------------------------

command::init_db() {
  data::claim_instance || exit 1
  pg::ensure_compatible
  workspace::ensure_java_modules
  db::init "$@"
}

command::lrshell_interactive() {
  data::claim_instance || exit 1
  pg::ensure_compatible
  workspace::ensure_java_modules
  db::start_infrastructure
  lrshell::run_interactive "$@"
}

# --- reset-data [--yes] -----------------------------------------------------------------------

_reset::print_paths() {
  local p
  for p in $(data::reset_paths) "$(data::vufind_runtime_path)"; do
    echo -e "  - ${p}"
  done
}

command::reset_data() {
  # Refused before the confirmation: nothing may be stopped or deleted when
  # Docker/volume belongs to another compose project.
  data::check_owner || exit 1
  if [ "${1:-}" != "--yes" ]; then
    echo -e "${C_RED}⚠️  DANGER ZONE: SURGICAL RESET${C_RESET}"
    echo -e "This will remove the Compose containers for project: ${C_YELLOW}${COMPOSE_PROJECT_NAME}${C_RESET}"
    echo -e "And permanently delete data ONLY in these specific directories:"
    _reset::print_paths
    echo -e "\nOther directories (like dev or backups) will remain untouched."
    local confirmation
    read -r -p "Type RESET to confirm: " confirmation
    [ "${confirmation}" = "RESET" ] || exit 1
  fi
  data::reset_all || exit 1
}

# --- modules [status [m] | on <m> | off <m>] ----------------------------------------------------

_modules::print_status() {
  local running module service
  running="$(compose::running_services)"

  echo -e "${C_CYAN}${C_BOLD}📦 Platform Modules:${C_RESET}"
  for module in $(module::all); do
    local state color=$C_GRAY icon="⚪"
    state="$(module::state "${module}")"
    [ "${state}" = "on" ] && { color=$C_GREEN; icon="🟢"; }
    printf "  %-10s [${color}%-3s${C_RESET}] %s\n" "${module}" "${state}" "${icon}"

    for service in $(module::services "${module}"); do
      local status="${C_GRAY}off${C_RESET}" status_icon="⭕"
      if printf "%s\n" "${running}" | grep -Fxq "${service}"; then
        status="${C_GREEN}running${C_RESET}"
        status_icon="⚡"
      fi
      printf "    └─ %-15s [${status_icon}${status}]\n" "${service}"
    done
  done
}

command::modules() {
  local action="${1:-status}"
  [ "$#" -gt 0 ] && shift
  local module="${1:-}"

  case "${action}" in
    status)
      if [ -z "${module}" ]; then
        _modules::print_status
      else
        module::validate "${module}"
        echo -e "${C_BOLD}${module}${C_RESET}: $(module::state "${module}")"
      fi
      ;;
    on)
      module::validate "${module}" && module::set_state "${module}" on && echo "Module ${module} activated."
      ;;
    off)
      module::validate "${module}" && module::set_state "${module}" off && echo "Module ${module} deactivated."
      ;;
  esac
}

# --- postgres [status | upgrade | rollback | remove-legacy] [--yes] -----------------------------

# Asks the user to type a word unless --yes was given.
_postgres::confirm() {
  local word="$1" flag="$2" answer
  [ "${flag}" = "--yes" ] && return 0
  read -r -p "Type ${word} to confirm: " answer
  [ "${answer}" = "${word}" ]
}

command::postgres() {
  local action="${1:-status}"
  local flag="${2:-}"

  case "${action}" in
    status)
      pg::describe
      ;;
    upgrade)
      _postgres::confirm UPGRADE "${flag}" || exit 1
      pg::upgrade
      ;;
    rollback)
      ui::warn "Rollback restores the data as it was BEFORE the migration."
      ui::warn "Changes made afterwards stay only in the set-aside PostgreSQL directory."
      _postgres::confirm ROLLBACK "${flag}" || exit 1
      pg::rollback
      ;;
    remove-legacy)
      local legacy
      legacy="$(pg::legacy_dir)"
      [ -n "${legacy}" ] || { echo "There is no preserved PostgreSQL cluster to remove."; exit 1; }
      echo -e "  ${C_RED}DELETE:${C_RESET} ${PG_DATA_ROOT}/${legacy}"
      echo -e "  ${C_GREEN}KEEP:${C_RESET}   ${PG_DATA_ROOT}/data"
      _postgres::confirm DELETE "${flag}" || exit 1
      pg::remove_legacy
      ;;
    *)
      echo "Usage: ./Docker/docker.sh postgres [status|upgrade|rollback|remove-legacy] [--yes]" >&2
      exit 1
      ;;
  esac
}

# --- backup-db [destination] | --schedule [destination] | --unschedule | --status ----------------
#
# The schedule is independent of the full backup plan (wizard → 💾 System Backup).

_backup_db::schedule() {
  local dest="${1:-$(backup::default_destination)}" missing method time
  missing="$(backup::db_schedule_missing_requirements)"
  if [ -n "${missing}" ]; then
    sed 's/^/Error: /' <<< "${missing}" >&2
    return 1
  fi
  if ! backup::prepare_destination "${dest}"; then
    echo "Error: destination is not writable: ${dest}" >&2
    return 1
  fi
  backup::write_db_script "${dest}"
  local schedule
  if ! schedule="$(backup::schedule_db_daily)"; then
    echo "Error: the daily database dump was NOT scheduled." >&2
    return 1
  fi
  read -r method time <<< "${schedule}"
  echo "Daily database dump scheduled (${method}) at ${time} into: ${dest}"
  echo "Old dumps (db_<date>) are removed after ${BACKUP_DB_KEEP_DAYS} days. Log: ${BACKUP_DB_LOG}"
}

_backup_db::status() {
  local schedule method time state
  schedule="$(backup::db_schedule_status)" || return 1
  read -r method time state <<< "${schedule}"
  if [ "${state}" = inactive ]; then
    echo "Daily database dump: INACTIVE (${method} timer installed for ${time} but not enabled/running: it will not run) into: $(backup::db_schedule_destination)"
    echo "Check it with: systemctl --user status $(_backup::db_unit).timer, or schedule it again (--schedule)."
  elif [ -n "${schedule}" ]; then
    echo "Daily database dump: enabled (${method} ${time}) into: $(backup::db_schedule_destination)"
  else
    echo "Daily database dump: disabled"
  fi
}

command::backup_db() {
  case "${1:-}" in
    --schedule)   shift; _backup_db::schedule "$@" ;;
    --unschedule) backup::unschedule_db || return 1; echo "Daily database dump disabled." ;;
    --status)     _backup_db::status ;;
    -*)
      echo "Usage: ./Docker/docker.sh backup-db [dir] | --schedule [dir] | --unschedule | --status" >&2
      exit 1
      ;;
    *) backup::dump_databases "${1:-$(backup::default_destination)}" ;;
  esac
}

# --- backup-prune <db|snapshot> <dir> [days] -------------------------------------------------------

command::backup_prune() {
  if [ "$#" -lt 2 ]; then
    echo "Usage: ./Docker/docker.sh backup-prune <db|snapshot> <dir> [days]" >&2
    exit 1
  fi
  backup::prune "$1" "$2" "${3:-${BACKUP_KEEP_DAYS}}" || exit 1
}

# --- res <profile> ------------------------------------------------------------------------------

command::resource_profile() {
  local profile="${1:-}"
  if [ -z "${profile}" ]; then
    echo "Usage: res <low|medium|high|custom>"
    exit 1
  fi
  config::apply_resource_profile "${profile}"
}

# --- solr [update-config | stage | verify | migrate | status] ---------------------------------------------------

command::solr() {
  local action="${1:-update-config}"
  [ "$#" -gt 0 ] && shift
  case "${action}" in
    update-config) solr::update_config ;;
    stage)         solr::stage ;;
    verify)        solr::verify ;;
    migrate)       solr::migrate ;;
    status)        solr::status ;;
    *)
      echo "Usage: ./Docker/docker.sh solr [update-config|stage|verify|migrate|status]" >&2
      exit 1
      ;;
  esac
}

# =============================================================================
# Command table:  "<name(s) typed by the user> → <function>"
# =============================================================================
COMMANDS=(
  "help -h --help            → command::help"
  "wizard                    → command::wizard"
  "up                        → command::up"
  "down                      → command::down"
  "start                     → command::start"
  "stop                      → command::stop"
  "restart                   → command::restart"
  "build                     → command::build"
  "dc                        → command::dc"
  "pull                      → command::pull"
  "ps                        → command::ps"
  "logs                      → command::logs"
  "health                    → command::health"
  "init-db                   → command::init_db"
  "postgres pg               → command::postgres"
  "lrshell-interactive       → command::lrshell_interactive"
  "prune                     → command::prune"
  "reset-data                → command::reset_data"
  "backup-db                 → command::backup_db"
  "backup-prune              → command::backup_prune"
  "shell                     → command::shell"
  "modules                   → command::modules"
  "resource-profile res      → command::resource_profile"
  "solr                      → command::solr"
)

# Prints the handler function for a command name (fails when unknown).
command::resolve() {
  local name="$1" row aliases handler alias
  for row in "${COMMANDS[@]}"; do
    aliases="${row%%→*}"
    handler="$(text::trim "${row##*→}")"
    for alias in ${aliases}; do
      if [ "${alias}" = "${name}" ]; then
        echo "${handler}"
        return 0
      fi
    done
  done
  return 1
}

# Queries: never write Docker/.env (config::read_only) and take no lock.
_command::is_query() {
  local name="$1" sub="${2:-}"
  case "${name}" in
    help|-h|--help|ps|logs|health|shell) return 0 ;;
    modules)     [ -z "${sub}" ] || [ "${sub}" = status ] ;;
    solr)        [ "${sub}" = status ] || [ "${sub}" = verify ] ;;
    postgres|pg) [ -z "${sub}" ] || [ "${sub}" = status ] ;;
    *) return 1 ;;
  esac
}

# Commands that change state take the lock (lib/core/lock.sh). Exceptions:
# interactive sessions (the wizard locks each action it runs; an open Spring
# Shell must not block the nightly backup) and the raw `dc` pass-through.
_command::needs_lock() {
  case "$1" in
    wizard|lrshell-interactive|dc) return 1 ;;
  esac
  ! _command::is_query "$@"
}

command::dispatch() {
  local name="${1:-help}"
  [ "$#" -gt 0 ] && shift

  local handler
  if ! handler="$(command::resolve "${name}")"; then
    command::help
    exit 1
  fi

  if _command::is_query "${name}" "$@"; then
    LR_CONFIG_READ_ONLY=true
  else
    if _command::needs_lock "${name}" "$@"; then
      lock::acquire "${name} $*" || exit 1
    fi
    # Not in queries: they never write (LR_CONFIG_READ_ONLY).
    backup::upgrade_legacy_scripts
  fi
  "${handler}" "$@"
}
