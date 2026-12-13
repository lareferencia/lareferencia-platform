#!/usr/bin/env bash
# =============================================================================
# wizard/main.sh — View: main menu of the interactive wizard.
#
# The wizard directory only renders screens, collects input and calls the
# services in lib/*.sh (model) or docker.sh commands (controller). No rules,
# file writes, SQL or docker calls live here.
#
# The menu is built as two parallel arrays (label → handler function), so
# reading _wizard::build_menu tells you everything the wizard can do.
# =============================================================================

MENU_LABELS=()
MENU_HANDLERS=()

# Label conventions: English, Title Case, one emoji per label (unique inside
# its menu: tests pick options by that prefix), submenus end with " ›" plus a
# preview of their items, and lowercase hints go in parentheses. Labels must
# not contain commas (`gum choose --selected` splits on commas).

_menu::add() {
  MENU_LABELS+=("$1")
  MENU_HANDLERS+=("$2")
}

_menu::back() { :; }   # marker handler: leaves the current menu

_wizard::build_menu() {
  MENU_LABELS=()
  MENU_HANDLERS=()
  _menu::add "🚀 Start Platform"                   _action::start
  _menu::add "🔄 Rebuild & Start Platform"         _action::rebuild
  _menu::add "🛑 Stop Platform (keeps containers)" _action::stop
  _menu::add "📝 View Logs (follow)"               _action::logs
  _menu::add "💻 Open Container Shell"             wizard::shell_screen
  _menu::add "📦 Manage Modules"                   wizard::modules_screen
  _menu::add "⚙️ Settings › (prefix · ports · build · resources · solr)"     wizard::settings_menu
  _menu::add "🗄️ Data & Databases › (backup · postgres · solr · init-db · users)$(_wizard::data_attention)" \
                                                   wizard::data_menu
  _menu::add "🧰 Maintenance › (tear down · prune images · reset data)"     wizard::maintenance_menu
  _menu::add "🚪 Exit"                             _action::exit
}

# Upgrades live inside "Data & Databases": flag them on the main menu.
_wizard::data_attention() {
  if pg::upgrade_available || { solr::is_local && [ -n "$(solr::pending_cores)" ]; }; then
    printf ' [Upgrade]'
  fi
}

_wizard::build_settings_menu() {
  local cache="Off" concurrency="Sequential" solr="Internal"
  settings::build_cache_enabled    && cache="On"
  settings::parallel_build_enabled && concurrency="Parallel"
  [ -n "$(settings::external_solr)" ] && solr="External"

  MENU_LABELS=()
  MENU_HANDLERS=()
  _menu::add "🏷️ Service Prefix: [$(settings::service_prefix)]"     wizard::change_service_prefix
  _menu::add "🔌 Port Offset: [$(settings::port_offset)]"           wizard::change_port_offset
  _menu::add "🧩 Build Profile: [$(settings::build_profile)]"       wizard::change_build_profile
  _menu::add "🏗️ Build Cache: [${cache}]"                           wizard::toggle_build_cache
  _menu::add "🔀 Build Concurrency: [${concurrency}]"               wizard::toggle_build_concurrency
  _menu::add "⚡ Resource Profile: [$(settings::resource_profile)]" wizard::change_resource_profile
  _menu::add "📡 Solr Server: [${solr}]"                            wizard::configure_external_solr
  _menu::add "🔙 Back"                                              _menu::back
}

_wizard::build_data_menu() {
  MENU_LABELS=()
  MENU_HANDLERS=()
  _menu::add "💾 System Backup"                    wizard::backup_screen
  _menu::add "$(wizard::postgres_menu_label)"      wizard::postgres_screen
  _menu::add "$(wizard::solr_menu_label)"          wizard::solr_screen
  _menu::add "🛠️ Run Database Migrations (init-db)" _action::init_db
  if compose::is_running harvester; then
    _menu::add "👥 Manage Harvester Users"         wizard::users_screen
  else
    _menu::add "👥 Manage Harvester Users (requires the harvester running)" _wizard::users_unavailable
  fi
  _menu::add "🔙 Back"                             _menu::back
}

_wizard::build_maintenance_menu() {
  MENU_LABELS=()
  MENU_HANDLERS=()
  _menu::add "🧹 Tear Down Platform (removes containers)" _action::teardown
  _menu::add "🗑️ Prune Old La Referencia Images"          _action::prune
  _menu::add "💣 Reset All Data"                         _action::reset_data
  _menu::add "🔙 Back"                                   _menu::back
}

_wizard::users_unavailable() {
  wizard::flash warn "👥 Start the platform with the harvester module first (🚀 Start Platform)."
}

# Prints the handler registered for a label.
_wizard::handler_for() {
  local i
  for i in "${!MENU_LABELS[@]}"; do
    if [ "${MENU_LABELS[$i]}" = "$1" ]; then
      echo "${MENU_HANDLERS[$i]}"
      return 0
    fi
  done
  return 1
}

# Prints the current label of a handler (labels change, e.g. "Build Cache: [On]").
_wizard::label_for() {
  local i
  for i in "${!MENU_HANDLERS[@]}"; do
    if [ "${MENU_HANDLERS[$i]}" = "$1" ]; then
      echo "${MENU_LABELS[$i]}"
      return 0
    fi
  done
  return 1
}

# --- Flash messages ----------------------------------------------------------------
# A one-line result shown at the top of the next menu screen, instead of a
# message that disappears after a `sleep`.

WIZARD_FLASH=""

# wizard::flash <ok|warn|error> <message>
wizard::flash() {
  local color
  case "$1" in
    ok)    color=114 ;;
    warn)  color=222 ;;
    *)     color=204 ;;
  esac
  WIZARD_FLASH="$(gum style --foreground "${color}" --bold "$2")"
}

_wizard::show_flash() {
  [ -n "${WIZARD_FLASH}" ] || return 0
  printf '%s\n\n' "${WIZARD_FLASH}"
  WIZARD_FLASH=""
}

# --- Screen header ---------------------------------------------------------------

# Banner + configuration line: the fixed part of every wizard screen.
_wizard::draw_overview() {
  local c1 c2 c3
  IFS='|' read -r c1 c2 c3 <<< "$(wizard::dependency_badges)"

  ui::banner \
    "🐳 LA REFERENCIA PLATFORM" \
    "Docker Management Wizard" \
    "Rev: $(git::describe "${ROOT_DIR:-.}")" \
    "" \
    "$(gum join --horizontal --align center "$c1   " "$c2   " "$c3")"

  gum style --foreground 176 "Project: ${COMPOSE_PROJECT_NAME:-lareferencia} | Prefix: $(settings::service_prefix) | Offset: $(settings::port_offset) | Profile: $(settings::build_profile) | Resources: $(settings::resource_profile)"
  echo
}

_wizard::draw_dashboard() {
  _wizard::draw_overview
  wizard::print_module_columns
  echo
}

# _wizard::menu_loop <title> <draw-fn> <build-fn>
#   Shows a menu until the user picks "Back" or presses Esc (returns 0).
#   After an action the cursor stays on the option that was just used.
_wizard::menu_loop() {
  local title="$1" draw_fn="$2" build_fn="$3"
  local last_handler="" choice handler selected

  while true; do
    ui::clear_screen
    "${draw_fn}"
    "${build_fn}"
    _wizard::show_flash

    local args=(--header="${title}" --header.foreground=80 --header.bold
      --item.bold --selected.bold --selected.background 80 --selected.foreground 232
      --cursor.bold --cursor.foreground 80)
    if selected="$(_wizard::label_for "${last_handler}")"; then
      args+=(--selected="${selected}")
    fi

    choice=$(gum choose "${args[@]}" "${MENU_LABELS[@]}") || return 0   # Esc
    handler="$(_wizard::handler_for "${choice}")" || return 0
    [ "${handler}" = _menu::back ] && return 0

    last_handler="${handler}"
    "${handler}" || true
  done
}

wizard::settings_menu() {
  _wizard::menu_loop "⚙️ Settings" _wizard::draw_overview _wizard::build_settings_menu
}

wizard::data_menu() {
  _wizard::menu_loop "🗄️ Data & Databases" _wizard::draw_overview _wizard::build_data_menu
}

wizard::maintenance_menu() {
  _wizard::menu_loop "🧰 Maintenance" _wizard::draw_overview _wizard::build_maintenance_menu
}

# --- Running docker.sh commands --------------------------------------------------------

# wizard::run_command <label> <docker.sh args...>
#   Runs a docker.sh command behind the progress panel.
#   Returns its exit status, or 130 when the user pressed Ctrl+C.
wizard::run_command() {
  local label="$1"
  shift
  local status=0
  PROGRESS_HEADER_FN=_wizard::draw_overview   # keep the wizard banner on top
  local cmd
  cmd="$(printf '%q ' "${DOCKER_SH}" "$@")"   # quoted: arguments may contain spaces
  progress::run "${cmd}" "${label}" || status=$?
  PROGRESS_HEADER_FN=""
  trap _action::exit INT TERM   # progress::run replaces the wizard's trap
  if [ "${status}" -eq 130 ]; then
    echo -e "\n${C_YELLOW}Action cancelled by user.${C_RESET}"
    sleep 0.8
  fi
  return "${status}"
}

# Same as wizard::run_command, then waits for Enter (unless cancelled).
_wizard::run_and_pause() {
  local status=0
  wizard::run_command "$@" || status=$?
  [ "${status}" -eq 130 ] && return 130
  gum input --placeholder "Press Enter to continue..." > /dev/null 2>&1 || true
  return "${status}"
}

# --- Actions ------------------------------------------------------------------------

# Starts the platform, then runs the Solr migration chosen in the preflight.
_wizard::start_and_pause() {
  local status=0
  wizard::run_command "$@" || status=$?
  [ "${status}" -eq 130 ] && return 130
  if [ "${status}" -eq 0 ]; then
    wizard::solr_after_start || status=$?
  else
    WIZARD_SOLR_MIGRATE=false
  fi
  gum input --placeholder "Press Enter to continue..." > /dev/null 2>&1 || true
  return "${status}"
}

_action::start() {
  wizard::postgres_preflight || return 0
  wizard::solr_preflight || return 0
  echo -e "\n${C_GREEN}🚀 Starting the platform...${C_RESET}"
  users::remove_default_admin
  _wizard::start_and_pause "Platform Start" up
}

_action::rebuild() {
  wizard::postgres_preflight || return 0
  wizard::solr_preflight || return 0
  echo -e "\n${C_GREEN}🔄 Rebuilding and starting the platform...${C_RESET}"
  users::remove_default_admin
  local args=(up --build --pull-modules)
  settings::build_cache_enabled || args+=(--no-cache)
  _wizard::start_and_pause "Platform Rebuild & Start" "${args[@]}"
}

_action::stop() {
  echo -e "\n${C_RED}🛑 Stopping the platform (preserving containers)...${C_RESET}"
  _wizard::run_and_pause "Stopping Platform" stop
}

_action::teardown() {
  echo
  gum confirm "Remove all containers of ${COMPOSE_PROJECT_NAME}? (data directories are kept)" || return 0
  echo -e "\n${C_RED}🧹 Tearing down the platform (removing containers)...${C_RESET}"
  _wizard::run_and_pause "Teardown Platform" down
}

_action::init_db() {
  wizard::postgres_preflight || return 0
  echo -e "\n${C_MAGENTA}🛠️  Running database migrations...${C_RESET}"
  _wizard::run_and_pause "Database Migrations" init-db
}

_action::logs() {
  echo -e "\n${C_CYAN}📝 Showing logs (Ctrl+C to stop)...${C_RESET}"
  trap ':' INT                  # Ctrl+C stops the logs, not the wizard
  "${DOCKER_SH}" logs -f || true
  trap _action::exit INT TERM
  ui::pause "Logs stopped. Press Enter to return to menu..."
}

_action::prune() {
  images::prune_all
  ui::pause "Prune completed. Press Enter to continue..."
}

_action::reset_data() {
  echo
  if ! data::check_owner; then
    ui::pause "Reset refused: nothing was deleted. Press Enter to continue..."
    return 0
  fi
  gum style --foreground 204 --border double --border-foreground 204 --padding "0 1" \
    "⚠️  Danger Zone: all data and all containers will be permanently deleted"
  echo -e "${C_YELLOW}This will remove ALL Compose containers for project:${C_RESET} ${COMPOSE_PROJECT_NAME}"
  echo -e "${C_YELLOW}And permanently delete data ONLY in these specific directories:${C_RESET}"
  local p
  for p in $(data::reset_paths) "$(data::vufind_runtime_path)"; do echo -e "  - ${p}"; done
  echo -e "${C_YELLOW}And any generated/cloned workspace modules.${C_RESET}\n"

  local typed
  typed=$(gum input --header "Type the project name (${COMPOSE_PROJECT_NAME}) to confirm:" \
    --placeholder "${COMPOSE_PROJECT_NAME}") || true
  if [ "${typed}" != "${COMPOSE_PROJECT_NAME}" ]; then
    wizard::flash warn "Reset cancelled: nothing was deleted."
    return 0
  fi

  if "${DOCKER_SH}" reset-data --yes; then
    ui::pause "System reset completed. Press Enter to continue..."
  else
    ui::pause "System reset failed. Press Enter to continue..."
  fi
}

_action::exit() {
  ui::show_cursor
  echo -e "\n${C_CYAN}Goodbye! 👋${C_RESET}"
  exit 0
}

# --- Main loop -----------------------------------------------------------------------

wizard::main() {
  printf "\033]0;Lareferencia Docker Wizard\007"   # terminal title
  trap _action::exit INT TERM

  # Once per session: offer to delete the old PostgreSQL cluster after the
  # retention period (LR_PG_LEGACY_RETENTION_SECONDS).
  wizard::offer_legacy_removal || true

  _wizard::menu_loop "⚡ Select Action" _wizard::draw_dashboard _wizard::build_menu
  _action::exit
}
