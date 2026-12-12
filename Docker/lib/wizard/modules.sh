#!/usr/bin/env bash
# =============================================================================
# wizard/modules.sh — View: "Manage Modules" multi-select (rules in lib/modules.sh).
# =============================================================================

wizard::modules_screen() {
  ui::clear_screen
  _wizard::draw_overview

  local m pre_selected=()
  for m in "${MODULES_OPTIONAL[@]}"; do
    module::is_on "${m}" && pre_selected+=("${m}")
  done

  ui::title "📦 Manage Modules"
  echo -e "${C_GRAY}The 'core' module (postgres database) is always active.${C_RESET}\n"

  local gum_args=(--no-limit)
  if [ "${#pre_selected[@]}" -gt 0 ]; then
    gum_args+=(--selected="$(list::join , "${pre_selected[@]}")")
  fi

  # Esc must leave the modules untouched: an empty selection confirmed with
  # Enter (exit 0) turns every optional module off, Esc (exit != 0) does not.
  local choices
  if ! choices=$(gum choose "${gum_args[@]}" \
    --header="Space: toggle • Enter: save • Esc: cancel" \
    --item.foreground 245 --selected.foreground 114 --cursor.foreground 80 \
    "${MODULES_OPTIONAL[@]}"); then
    wizard::flash warn "Modules unchanged."
    return 0
  fi

  # shellcheck disable=SC2086 # one module per word
  module::apply_selection ${choices}

  local enabled=() m
  for m in "${MODULES_OPTIONAL[@]}"; do module::is_on "${m}" && enabled+=("${m}"); done
  wizard::flash ok "✅ Modules saved: core ${enabled[*]}"
}
