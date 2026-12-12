#!/usr/bin/env bash
# =============================================================================
# wizard/backup.sh — View: "System Backup" screen (logic in lib/backup.sh).
#
#   🗄️  Database dump only      dumps now, services keep running, no schedule
#   🗓️  Daily database dumps    schedules only the database dumps (03:xx)
#   📦 Full backup plan         sources + configs + volumes + dumps, daily schedule
#
# The two daily plans are independent: enabling or disabling one never
# changes the other.
# =============================================================================

_backup_view::error() {
  gum style --foreground 204 "❌ Error: $*"
}

# _backup_view::schedule <schedule function> <what>
# Runs the scheduler and reports the outcome; returns 1 when nothing was scheduled
# (the scheduler already printed why on stderr).
_backup_view::schedule() {
  local schedule method time
  if ! schedule="$("$1")"; then
    _backup_view::error "The ${2} was NOT scheduled (see the message above)."
    return 1
  fi
  read -r method time <<< "${schedule}"
  case "${method}" in
    cron)    gum style --foreground 114 "✅ Cron job successfully configured for: ${time} AM" ;;
    systemd) gum style --foreground 114 "✅ Systemd timer successfully configured for: ${time} AM" ;;
  esac
}

# Asks for the destination folder. Sets BACKUP_VIEW_DEST; returns 1 when the
# user aborted or the folder is not writable (message already shown).
_backup_view::ask_destination() {
  BACKUP_VIEW_DEST=""
  echo "Where should the backups be saved?"
  local dest_dir
  dest_dir=$(gum input --placeholder "Destination path" --value "$(backup::default_destination)") || true
  if [ -z "${dest_dir}" ]; then
    echo "Aborted."
    sleep 1
    return 1
  fi

  if ! backup::prepare_destination "${dest_dir}"; then
    echo
    _backup_view::error "The current user does not have write permissions for '${dest_dir}'."
    gum style --foreground 245 "Please grant permissions (e.g. sudo mkdir -p ${dest_dir} && sudo chown \$(whoami) ${dest_dir}) or choose another path."
    ui::pause "Press Enter to return..."
    return 1
  fi
  BACKUP_VIEW_DEST="${dest_dir}"
}

# --- Database dump only --------------------------------------------------------------

_backup_view::database_dump() {
  echo
  gum style --foreground 245 \
    "Dumps the databases right now, without stopping any service:" \
    "  • PostgreSQL (harvester)" \
    "  • VuFind MySQL (when vufind-db is running)" \
    "Files are gzip-compressed into <destination>/db_<date>/ with a RESTORE.txt." \
    "The daily schedules are not changed."
  echo

  if ! compose::is_running postgres; then
    _backup_view::error "PostgreSQL is not running. Start the platform first (🚀 Start Platform)."
    ui::pause "Press Enter to return..."
    return 0
  fi

  _backup_view::ask_destination || return 0
  local dest_dir="${BACKUP_VIEW_DEST}"

  echo
  if wizard::run_command "Database Dump" backup-db "${dest_dir}"; then
    local saved
    saved="$(backup::latest_db_dump "${dest_dir}")"
    echo
    if [ -n "${saved}" ] && [ -d "${saved}" ]; then
      gum style --foreground 114 "✅ Database dump saved to: ${saved}"
      ls -lh "${saved}" | tail -n +2
      gum style --foreground 245 "How to restore: ${saved}/RESTORE.txt"
    else
      gum style --foreground 114 "✅ Database dump saved in: ${dest_dir}"
    fi
  fi
  echo
  ui::pause "Press Enter to return to main menu..."
}

# --- Daily database dumps (schedule) ---------------------------------------------------

_backup_view::show_db_schedule() {
  local schedule method time state
  schedule="$(backup::db_schedule_status)" || {
    _backup_view::error "Cannot determine the current backup schedule."
    return 1
  }
  read -r method time state <<< "${schedule}"
  if [ "${state}" = inactive ]; then
    gum style --foreground 204 "Current status: INACTIVE (${method} timer for ${time} AM is installed but not enabled/running: it will not run)"
  elif [ -n "${schedule}" ]; then
    gum style --foreground 114 "Current status: enabled (${method}, daily at ${time} AM) → $(backup::db_schedule_destination)"
  else
    gum style --foreground 222 "Current status: disabled"
  fi
}

_backup_view::database_schedule() {
  echo
  gum style --foreground 245 \
    "Schedules ONLY the database dumps, once a day at a random time (03:xx AM):" \
    "  • PostgreSQL (harvester)" \
    "  • VuFind MySQL (when vufind-db is running)" \
    "Services keep running. Dumps older than ${BACKUP_DB_KEEP_DAYS} days are removed." \
    "The full backup plan (📦) is not changed."
  echo
  _backup_view::show_db_schedule || { ui::pause "Press Enter to return..."; return 0; }
  echo

  if ! gum confirm "Enable the daily database dump?"; then
    if backup::unschedule_db; then
      gum style --foreground 222 "⚠️ Daily database dump is disabled."
    else
      _backup_view::error "Could not disable the daily database dump."
    fi
    echo
    ui::pause "Press Enter to return to main menu..."
    return 0
  fi

  local missing line
  missing="$(backup::db_schedule_missing_requirements)"
  if [ -n "${missing}" ]; then
    while IFS= read -r line; do _backup_view::error "${line}"; done <<< "${missing}"
    ui::pause "Press Enter to return..."
    return 0
  fi

  _backup_view::ask_destination || return 0
  local dest_dir="${BACKUP_VIEW_DEST}"

  echo
  ui::info "Generating database backup script (.db_backup.sh)..."
  backup::write_db_script "${dest_dir}"

  _backup_view::schedule backup::schedule_db_daily "daily database dump" || {
    echo
    ui::pause "Press Enter to return to main menu..."
    return 0
  }
  gum style --foreground 245 "Destination: ${dest_dir}" "Log: ${BACKUP_DB_LOG}"

  echo
  if compose::is_running postgres && gum confirm "Execute the first database dump right now?"; then
    echo
    wizard::run_command "Database Dump" backup-db "${dest_dir}" || true
  fi

  echo
  ui::pause "Press Enter to return to main menu..."
}

# --- Full backup plan ------------------------------------------------------------------

_backup_view::full_plan() {
  echo
  gum style --foreground 245 "This module configures a full backup of your LA Referencia environment,"
  gum style --foreground 245 "including Source Code (Git), DB Dumps, Indices, and configs."
  gum style --foreground 245 "Target build directories are safely excluded."
  echo

  gum confirm "Do you want to configure the backup plan?" || return 0

  local missing line
  missing="$(backup::missing_requirements)"
  if [ -n "${missing}" ]; then
    while IFS= read -r line; do _backup_view::error "${line}"; done <<< "${missing}"
    ui::pause "Press Enter to return..."
    return 0
  fi

  _backup_view::ask_destination || return 0
  local dest_dir="${BACKUP_VIEW_DEST}"

  local daily=false
  echo
  gum confirm "Enable automatic daily backup via Cron at a random time (03:xx AM)?" && daily=true

  echo
  ui::info "Generating system backup script (.system_backup.sh)..."
  backup::write_script "${dest_dir}"

  if [ "${daily}" = true ]; then
    _backup_view::schedule backup::schedule_daily "daily automatic backup" || true
  else
    if backup::unschedule; then
      gum style --foreground 222 "⚠️ Daily automatic backup is disabled."
    else
      _backup_view::error "Could not disable the daily automatic backup."
    fi
  fi

  echo
  if gum confirm "Execute the first backup right now?"; then
    echo -e "\n${C_CYAN}Running full backup... (this may take a while)${C_RESET}"
    if backup::run; then
      gum style --foreground 114 "✅ Backup complete! Dest: ${dest_dir}"
    else
      _backup_view::error "Full backup failed. Check the messages above."
    fi
  fi

  echo
  ui::pause "Press Enter to return to main menu..."
}

# --- Screen ------------------------------------------------------------------------------

WIZARD_BACKUP_DB_OPTION="🗄️  Database Dump Now (PostgreSQL + VuFind)"
WIZARD_BACKUP_DB_SCHEDULE_OPTION="🗓️  Daily Database Dumps (PostgreSQL + VuFind schedule)"
WIZARD_BACKUP_FULL_OPTION="📦 Full Backup Plan (sources + configs + volumes + dumps + daily schedule)"

wizard::backup_screen() {
  ui::clear_screen
  ui::title "💾 System Backup"
  echo

  local choice
  choice=$(gum choose "${WIZARD_BACKUP_DB_OPTION}" "${WIZARD_BACKUP_DB_SCHEDULE_OPTION}" \
    "${WIZARD_BACKUP_FULL_OPTION}" "🔙 Back") || return 0
  case "${choice}" in
    "${WIZARD_BACKUP_DB_OPTION}")   _backup_view::database_dump ;;
    "${WIZARD_BACKUP_DB_SCHEDULE_OPTION}") _backup_view::database_schedule ;;
    "${WIZARD_BACKUP_FULL_OPTION}") _backup_view::full_plan ;;
    *) return 0 ;;
  esac
}
