#!/usr/bin/env bash
# =============================================================================
# wizard/settings.sh — View: dialogs that edit settings (rules in lib/settings.sh).
# =============================================================================

wizard::toggle_build_cache()       { settings::toggle_build_cache; }
wizard::toggle_build_concurrency() { settings::toggle_parallel_build; }

# _settings_view::ask <header> <current-value> <setter-fn> <success-message-prefix>
#   Asks for a value until the setter accepts it (its errors stay on screen
#   above the next prompt). Empty input or Esc leaves the setting unchanged.
_settings_view::ask() {
  local header="$1" value="$2" setter="$3" done_msg="$4"
  while true; do
    value=$(gum input --header "${header}" --value "${value}") || value=""
    [ -n "${value}" ] || return 0
    if "${setter}" "${value}"; then
      wizard::flash ok "✅ ${done_msg}: ${value}"
      return 0
    fi
    echo
  done
}

_settings_view::set_service_prefix() {
  settings::set_service_prefix "$1" && return 0
  ui::error "❌ Invalid prefix '$1': use lowercase letters, digits, hyphens or underscores."
  return 1
}

# Some settings cannot change while containers exist. Returns 1 if the user
# prefers to keep the platform running.
_settings_view::stop_platform_first() {
  local what="$1"
  compose::any_running || return 0
  gum style --foreground 222 "⚠️  Containers are currently running."
  gum confirm "Do you want to stop them now to change the ${what}?" || return 1
  wizard::run_command "Stopping Platform" down || true
}

wizard::change_service_prefix() {
  _settings_view::stop_platform_first "service prefix" || return 0

  _settings_view::ask "Service Prefix (lowercase letters, digits, - and _):" \
    "$(settings::service_prefix)" _settings_view::set_service_prefix "Service prefix set to"
}

wizard::change_port_offset() {
  _settings_view::stop_platform_first "port offset" || return 0

  _settings_view::ask "Port Offset (0 or a multiple of 1000):" \
    "$(settings::port_offset)" settings::set_port_offset "Port offset set to"
}

wizard::change_build_profile() {
  local value
  value=$(gum choose --header="🧩 Build Profile" --selected="$(settings::build_profile)" \
    "${SETTINGS_BUILD_PROFILES[@]}") || true
  [ -n "${value}" ] || return 0
  settings::set_build_profile "${value}" && wizard::flash ok "✅ Build profile set to: ${value}"
  return 0
}

_settings_view::custom_resources() {
  local entries=() s mem cpu current_mem current_cpu
  for s in "${SETTINGS_RESOURCE_SERVICES[@]}"; do
    current_mem="$(settings::resource_limit MEM "${s}")"
    current_cpu="$(settings::resource_limit CPU "${s}")"

    echo -e "\n${C_BOLD}${C_MAGENTA}⚙️  Configuring ${s}${C_RESET}"
    mem=$(gum input --header "Memory Limit (e.g. 2G or 512M):" --value "${current_mem}") || true
    cpu=$(gum input --header "CPU Limit (e.g. 1.0 or 0.5):" --value "${current_cpu}") || true
    entries+=("${s}|${mem:-$current_mem}|${cpu:-$current_cpu}")
  done
  settings::save_custom_resources "${entries[@]}"
}

wizard::change_resource_profile() {
  local choice
  choice=$(gum choose --header="⚡ Resource Profile" --selected="$(settings::resource_profile)" \
    "${SETTINGS_RESOURCE_PROFILES[@]}") || true
  case "${choice}" in
    "")     return 0 ;;
    custom) _settings_view::custom_resources ;;
    *)      settings::apply_resource_profile "${choice}" ;;
  esac
  wizard::flash ok "✅ Resource profile set to: ${choice}"
}

wizard::configure_external_solr() {
  local value
  value=$(gum input --header "External Solr URL (leave empty to use the internal Docker Solr):" \
    --placeholder "http://solr.example.org:8983/solr" \
    --value "$(settings::external_solr)") || return 0   # Esc: unchanged
  settings::set_external_solr "${value}"
  if [ -n "${value}" ]; then
    wizard::flash ok "📡 External Solr configured: ${value}"
  else
    wizard::flash ok "🟢 Using the internal Docker Solr."
  fi
}
