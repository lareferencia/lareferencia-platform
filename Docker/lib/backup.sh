#!/usr/bin/env bash
# =============================================================================
# backup.sh — "Backup": full-state backup of the platform.
#
# Generates <repo>/.system_backup.sh (git sources, configs, volumes, database
# dumps + an autonomous restore.sh copied from Docker/lib/templates/restore.sh)
# and schedules it daily at 03:xx via crontab or a systemd user timer.
# A second, independent plan schedules only the database dumps (.db_backup.sh).
#
# Public API:
#   backup::missing_requirements       prints one line per missing requirement
#   backup::default_destination
#   backup::prepare_destination <dir>  creates it; fails when not writable
#   backup::write_script <dir>
#   backup::schedule_daily             prints "<method> 03:<MM>" (cron|systemd);
#                                      fails (reason on stderr) when not installed
#   backup::unschedule
#   backup::run                        runs .system_backup.sh now
#   backup::dump_databases <dir>       database dumps only (now, services keep
#                                      running) into <dir>/db_<date>/
#   backup::latest_db_dump <dir>       newest db_<date> folder in <dir>
#
#   Scheduled database dumps only (independent of the full plan):
#   backup::db_schedule_missing_requirements
#   backup::write_db_script <dir>      writes .db_backup.sh
#   backup::schedule_db_daily          prints "<method> 03:<MM>" (cron|systemd);
#                                      fails (reason on stderr) when not installed
#   backup::unschedule_db
#   backup::db_schedule_status         prints "<method> 03:<MM> [inactive]" or nothing
#   backup::db_schedule_destination    destination saved in .db_backup.sh
#   backup::upgrade_legacy_scripts     rewrites generated scripts with the old retention
#   backup::prune <db|snapshot> <dir> <days>
#                                      removes expired backups of THIS installation only
# =============================================================================

BACKUP_SCRIPT="${ROOT_DIR}/.system_backup.sh"
BACKUP_LOG="${ROOT_DIR}/.cron_backup.log"
BACKUP_SYSTEMD_DIR="${HOME}/.config/systemd/user"

# Services stopped during the full backup: everything that writes into the
# bind-mounted data except the databases (dumped live).
BACKUP_WRITER_SERVICES="harvester entity-rest oai-pmh solr elasticsearch vufind-web vufind-scss-watch"

# VuFind database dump. The credentials stay in the container
# (MARIADB_ROOT_PASSWORD), not in scripts or in the backup.
BACKUP_MARIADB_DUMP="sh -c 'exec mariadb-dump --single-transaction -uroot -p\"\$MARIADB_ROOT_PASSWORD\" vufind'"
BACKUP_MARIADB_RESTORE="sh -c 'exec mariadb -uroot -p\"\$MARIADB_ROOT_PASSWORD\" vufind'"

backup::missing_requirements() {
  local cmd
  for cmd in tar docker; do
    cmd::exists "${cmd}" || echo "'${cmd}' is required but not installed."
  done
  if ! cmd::exists crontab && ! cmd::exists systemctl; then
    echo "Either 'crontab' or 'systemctl' is required for scheduling backups."
  fi
  system::compose_available || echo "'docker compose' or 'docker-compose' is required but not installed."
  return 0
}

# --- Ownership of the backups (retention) --------------------------------------------------
#
# A destination can be shared: both plans of this installation, other
# installations (the default destination only uses the checkout's basename) and
# folders made by hand. Every backup folder carries a marker; retention removes
# only folders with the exact generated name AND a marker of this installation
# and kind. Folders without a marker (made by hand, or by an older version of
# this script) are never removed.

BACKUP_MARKER=".lr-backup"
BACKUP_KEEP_DAYS=7

# backup::marker_content <kind>   content of the marker of a new backup
backup::marker_content() {
  printf 'installation=%s\nkind=%s\n' "${ROOT_DIR}" "$1"
}

# Exact names produced by the plans: db_YYYYmmdd_HHMMSS / YYYYmmdd_HHMM.
_backup::name_pattern() {
  case "$1" in
    db)       echo '^db_[0-9]{8}_[0-9]{6}$' ;;
    snapshot) echo '^[0-9]{8}_[0-9]{4}$' ;;
    *) return 1 ;;
  esac
}

# _backup::owned <dir> <kind>   true when <dir> was made by this installation's <kind> plan
_backup::owned() {
  local marker="$1/${BACKUP_MARKER}"
  [ -f "${marker}" ] \
    && grep -Fxq -- "installation=${ROOT_DIR}" "${marker}" \
    && grep -Fxq -- "kind=$2" "${marker}"
}

backup::prune() {
  local kind="$1" dest="$2" days="$3" pattern dir name legacy=0
  pattern="$(_backup::name_pattern "${kind}")" || { echo "Error: unknown backup kind: ${kind}" >&2; return 1; }
  [[ "${days}" =~ ^[0-9]+$ ]] || { echo "Error: invalid number of days: ${days}" >&2; return 1; }
  [ -d "${dest}" ] || return 0

  echo "Cleaning old ${kind} backups of this installation (keeping ${days} days)..."
  while IFS= read -r -d '' dir; do
    name="$(basename "${dir}")"
    [[ "${name}" =~ ${pattern} ]] || continue
    if [ ! -f "${dir}/${BACKUP_MARKER}" ]; then
      legacy=$((legacy + 1))
      continue
    fi
    _backup::owned "${dir}" "${kind}" || continue
    rm -rf "${dir}" && echo "Removed: ${dir}"
  done < <(find -H "${dest}" -mindepth 1 -maxdepth 1 -type d -mtime +"${days}" -print0)

  if [ "${legacy}" -gt 0 ]; then
    echo "Kept ${legacy} expired ${kind} backup(s) without an ownership marker (${BACKUP_MARKER}):"
    echo "made by hand or by an older version; remove them by hand if they belong to this installation."
  fi
  return 0
}

backup::default_destination() {
  echo "/var/backups/$(basename "${ROOT_DIR}")"
}

backup::prepare_destination() {
  mkdir -p "$1" 2>/dev/null && [ -w "$1" ]
}

# Writes .system_backup.sh. The content below is a template: `\$` escapes
# survive into the generated script, unescaped variables are expanded now.
# The restore.sh shipped with each snapshot is copied at backup time from
# Docker/lib/templates/restore.sh (edit that file to change it).
backup::write_script() {
  local dest_dir="$1"
  # Written aside and moved into place: cron may be running the old one (bash
  # reads a script while it runs; a new inode leaves that run untouched).
  cat << EOF > "${BACKUP_SCRIPT}.new"
#!/usr/bin/env bash
# Auto-generated full-state backup script for LA Referencia
#
# Every service that writes into the bind-mounted data (applications, indexers)
# is stopped BEFORE the dumps and the archive, so files and dumps describe the
# same moment; the databases keep running for the dumps. Only the services that
# were running are started again, also when the backup fails (trap).
set -e

PROJECT_DIR="${ROOT_DIR}"
DEST_DIR="${dest_dir}"
DATE=\$(date +"%Y%m%d_%H%M")
BACKUP_PATH="\$DEST_DIR/\$DATE"
SNAPSHOT_NAME="lareferencia_snapshot_\$DATE.tar.gz"
RESTORE_TEMPLATE="\$PROJECT_DIR/Docker/lib/templates/restore.sh"
WRITERS="${BACKUP_WRITER_SERVICES}"

# The destination can be shared. Reserve a new snapshot before stopping writers.
mkdir -p "\$DEST_DIR"
mkdir "\$BACKUP_PATH" || exit 1
printf 'installation=%s\\nkind=snapshot\\n' "\$PROJECT_DIR" > "\$BACKUP_PATH/${BACKUP_MARKER}"
cd "\$PROJECT_DIR"

RUNNING="\$(./Docker/docker.sh dc ps --status running --services 2>/dev/null || true)"
PAUSED=""
for service in \$WRITERS; do
  if printf '%s\n' "\$RUNNING" | grep -Fxq "\$service"; then
    PAUSED="\$PAUSED \$service"
  fi
done

cleanup() {
  rm -f "\$BACKUP_PATH/postgres_dump.sql" "\$BACKUP_PATH/mysql_vufind_dump.sql"
  if [ -n "\$PAUSED" ]; then
    echo "Resuming services:\$PAUSED"
    ./Docker/docker.sh start \$PAUSED || echo "Warning: could not restart:\$PAUSED" >&2
  fi
}
trap cleanup EXIT

echo "1. Generating autonomous restore script..."
if [ ! -f "\$RESTORE_TEMPLATE" ]; then
  echo "Error: restore template not found: \$RESTORE_TEMPLATE" >&2
  exit 1
fi
cp "\$RESTORE_TEMPLATE" "\$BACKUP_PATH/restore.sh"
chmod +x "\$BACKUP_PATH/restore.sh"

echo "2. Stopping writers:\${PAUSED:- (none running)}"
if [ -n "\$PAUSED" ]; then
  ./Docker/docker.sh stop \$PAUSED
fi

echo "3. Exporting Database Dumps..."
if ! printf '%s\n' "\$RUNNING" | grep -Fxq postgres; then
  echo "Error: PostgreSQL is not running; no consistent backup is possible." >&2
  exit 1
fi
./Docker/docker.sh dc exec -T postgres pg_dump --clean --if-exists -U ${DB_USER} ${DB_NAME} > "\$BACKUP_PATH/postgres_dump.sql"
[ -s "\$BACKUP_PATH/postgres_dump.sql" ] || { echo "Error: empty PostgreSQL dump" >&2; exit 1; }
: > "\$BACKUP_PATH/mysql_vufind_dump.sql"
if printf '%s\n' "\$RUNNING" | grep -Fxq vufind-db; then
  ./Docker/docker.sh dc exec -T vufind-db ${BACKUP_MARIADB_DUMP} > "\$BACKUP_PATH/mysql_vufind_dump.sql"
  [ -s "\$BACKUP_PATH/mysql_vufind_dump.sql" ] || { echo "Error: empty VuFind dump" >&2; exit 1; }
fi

echo "4. Packaging absolute snapshot (Git, Configs, Volumes)..."
if command -v docker >/dev/null 2>&1; then
  docker run --rm -v "\$PROJECT_DIR/Docker/volume:/volume" -v "\$PROJECT_DIR/Docker/data:/data" alpine sh -c "find /volume /data \\( -path '*/postgres' -o -path '*/vufind/data/db' -o -path '*/vufind-db' \\) -prune -o -exec chmod ugo+rX {} + 2>/dev/null || true" 2>/dev/null || true
fi
tar_code=0
tar -czf "\$BACKUP_PATH/\$SNAPSHOT_NAME" \\
    --exclude="*/target" \\
    --exclude="./Docker/volume/lareferencia/postgres" \\
    --exclude="./Docker/volume/vufind/data/db" \\
    --exclude="./Docker/volume/vufind-db" \\
    --exclude="./Docker/volume/dev/*/lareferencia/postgres" \\
    --exclude="./Docker/volume/dev/*/vufind/data/db" \\
    --exclude="./.idea" \\
    -C "\$PROJECT_DIR" . \\
    -C "\$BACKUP_PATH" postgres_dump.sql mysql_vufind_dump.sql || tar_code=\$?

# 1 = "file changed as we read it" (e.g. a log of a service left running)
if [ "\$tar_code" -ne 0 ] && [ "\$tar_code" -ne 1 ]; then
  echo "Error: tar failed with exit code \$tar_code" >&2
  exit "\$tar_code"
fi

echo "5. Restarting services..."
# (done by cleanup on exit)

# Only expired snapshots of this installation (see backup::prune).
./Docker/docker.sh backup-prune snapshot "\$DEST_DIR" ${BACKUP_KEEP_DAYS}
EOF
  chmod +x "${BACKUP_SCRIPT}.new"
  mv -f "${BACKUP_SCRIPT}.new" "${BACKUP_SCRIPT}"
}

# --- Scheduling (shared by the full plan and the database-only plan) -------------------
#
# Each plan is one generated script run daily at 03:<random minute>:
#   cron     one crontab line, identified by the script path
#   systemd  <unit>.service + <unit>.timer (user units), when crontab is missing

# The crontab line holds the script path as `printf %q` writes it: that
# spelling identifies the plan's line (and only this installation's).
_backup::cron_marker() {
  printf 'bash %q ' "$1"
}

# Line written by older versions of the full plan (relative script name).
_backup::cron_legacy_marker() {
  echo "cd ${ROOT_DIR} && bash .system_backup.sh"
}

# Only an explicit "no crontab" response means the first job can be installed.
# Keep diagnostics out of the table even when crontab succeeds with a warning.
_backup::cron_read() {
  local errors table message rc=0
  errors="$(mktemp)" || return 1
  table="$(LC_ALL=C crontab -l 2>"${errors}")" || rc=$?
  message="$(cat "${errors}")"
  rm -f "${errors}"
  if [ "${rc}" -eq 0 ]; then
    printf '%s' "${table}"
    return 0
  fi
  if [ "${rc}" -eq 1 ] && [ -z "${table}" ] && [[ "${message}" =~ ^(crontab:\ )?no\ crontab\ for\ [^[:space:]]+$ ]]; then
    return 0
  fi
  echo "Error: cannot read the current crontab (exit ${rc}). ${message}" >&2
  return "${rc}"
}

# _backup::cron_without <script>   current crontab minus the plan's lines
_backup::cron_without() {
  local table
  table="$(_backup::cron_read)" || return 1
  local patterns=(-e "$(_backup::cron_marker "$1")")
  [ "$1" = "${BACKUP_SCRIPT}" ] && patterns+=(-e "$(_backup::cron_legacy_marker)")
  # grep returns 1 when the plan was the only job.
  grep -F -v "${patterns[@]}" <<< "${table}" || [ "$?" -eq 1 ]
}

# _backup::cron_install <minute> <script> <log>   replaces the plan's line;
# fails (with crontab's exit status) when crontab refuses the new table.
_backup::cron_install() {
  local minute="$1" script="$2" log="$3" job current rc=0
  job="${minute} 3 * * * cd $(printf '%q' "${ROOT_DIR}") && $(_backup::cron_marker "${script}")>> $(printf '%q' "${log}") 2>&1"
  current="$(_backup::cron_without "${script}")" || return 1
  { if [ -n "${current}" ]; then printf '%s\n' "${current}"; fi; echo "${job}"; } | crontab - || rc=$?
  if [ "${rc}" -ne 0 ]; then
    echo "Error: crontab could not install the job (exit ${rc})." >&2
    return "${rc}"
  fi
}

# _backup::cron_remove <script>
_backup::cron_remove() {
  # Starting crontab before a successful read could install an empty table.
  local current
  current="$(_backup::cron_without "$1")" || return 1
  { if [ -n "${current}" ]; then printf '%s\n' "${current}"; fi; } | crontab -
}

# _backup::systemd_install <unit> <description> <minute> <script> <log>
_backup::systemd_install() {
  local unit="$1" description="$2" minute="$3" script="$4" log="$5"
  mkdir -p "${BACKUP_SYSTEMD_DIR}" || return 1
  cat << SYSTEMD_SVC > "${BACKUP_SYSTEMD_DIR}/${unit}.service" || return 1
[Unit]
Description=${description}

[Service]
Type=oneshot
ExecStart=/bin/bash "${script}"
WorkingDirectory=${ROOT_DIR}
StandardOutput=append:${log}
StandardError=append:${log}
SYSTEMD_SVC

  cat << SYSTEMD_TMR > "${BACKUP_SYSTEMD_DIR}/${unit}.timer" || return 1
[Unit]
Description=Runs ${description} Daily

[Timer]
OnCalendar=*-*-* 03:${minute}:00
Persistent=true

[Install]
WantedBy=timers.target
SYSTEMD_TMR

  # A timer that systemd did not load or start never runs: undo and fail.
  if ! systemctl --user daemon-reload || ! systemctl --user enable --now "${unit}.timer"; then
    echo "Error: systemd could not enable ${unit}.timer (is there a user session? see the message above)." >&2
    _backup::systemd_remove "${unit}"
    return 1
  fi
  loginctl enable-linger "$(whoami)" 2>/dev/null || true
}

# _backup::systemd_timer_active <unit>   true when the timer is enabled and running
_backup::systemd_timer_active() {
  systemctl --user is-enabled --quiet "$1.timer" >/dev/null 2>&1 \
    && systemctl --user is-active --quiet "$1.timer" >/dev/null 2>&1
}

# _backup::systemd_remove <unit>
_backup::systemd_remove() {
  local unit="$1"
  systemctl --user disable --now "${unit}.timer" 2>/dev/null || true
  rm -f "${BACKUP_SYSTEMD_DIR}/${unit}.service" "${BACKUP_SYSTEMD_DIR}/${unit}.timer"
  systemctl --user daemon-reload 2>/dev/null || true
}

# Scheduler used: crontab when present, else a systemd user timer.
# LR_BACKUP_SCHEDULER=cron|systemd forces one (auto by default).
_backup::scheduler() {
  case "${LR_BACKUP_SCHEDULER:-auto}" in
    cron)    cmd::exists crontab && echo cron ;;
    systemd) cmd::exists systemctl && echo systemd ;;
    *)
      if cmd::exists crontab; then echo cron
      elif cmd::exists systemctl; then echo systemd
      fi ;;
  esac
  return 0
}

# _backup::schedule <unit> <description> <script> <log>
# Schedules the daily run at a random minute after 03:00; prints "<method> 03:<MM>"
# only when it was installed. Fails (reason on stderr) otherwise: runs inside
# $(...), where set -e does not apply, so every step is checked by hand.
_backup::schedule() {
  local unit="$1" description="$2" script="$3" log="$4" minute
  minute="$(printf '%02d' $((RANDOM % 60)))"
  case "$(_backup::scheduler)" in
    cron)
      _backup::cron_install "${minute}" "${script}" "${log}" || return 1
      echo "cron 03:${minute}" ;;
    systemd)
      _backup::systemd_install "${unit}" "${description}" "${minute}" "${script}" "${log}" || return 1
      echo "systemd 03:${minute}" ;;
    *)
      echo "Error: neither 'crontab' nor 'systemctl' is available to schedule backups." >&2
      return 1 ;;
  esac
}

# _backup::unschedule <unit> <script>
_backup::unschedule() {
  if cmd::exists crontab; then
    _backup::cron_remove "$2" || return 1
  fi
  if cmd::exists systemctl; then
    _backup::systemd_remove "$1"
  fi
  return 0
}

# _backup::schedule_status <unit> <script>
# prints "<method> 03:<MM>", "systemd 03:<MM> inactive" (timer file present but
# not enabled/running: it will not fire) or nothing
_backup::schedule_status() {
  local unit="$1" script="$2" line minute table
  if cmd::exists crontab; then
    table="$(_backup::cron_read)" || return 1
    line="$(grep -F -- "$(_backup::cron_marker "${script}")" <<< "${table}" | head -n 1 || true)"
    if [ -n "${line}" ]; then
      minute="$(printf '%02d' "$((10#$(awk '{print $1}' <<< "${line}")))")"
      echo "cron 03:${minute}"
      return 0
    fi
  fi
  if [ -f "${BACKUP_SYSTEMD_DIR}/${unit}.timer" ]; then
    line="$(grep -E '^OnCalendar=' "${BACKUP_SYSTEMD_DIR}/${unit}.timer" | head -n 1)"
    line="systemd $(sed -E 's/.* ([0-9]{2}:[0-9]{2}):[0-9]{2}$/\1/' <<< "${line}")"
    if _backup::systemd_timer_active "${unit}"; then
      echo "${line}"
    else
      echo "${line} inactive"
    fi
  fi
  return 0
}

# Full plan: .system_backup.sh daily.
backup::schedule_daily() {
  _backup::schedule lareferencia-backup "LA Referencia Backup" "${BACKUP_SCRIPT}" "${BACKUP_LOG}"
}

backup::unschedule() {
  _backup::unschedule lareferencia-backup "${BACKUP_SCRIPT}"
}

backup::run() {
  bash "${BACKUP_SCRIPT}"
}

# --- Database dumps only --------------------------------------------------------------
#
#   <dir>/db_<YYYYmmdd_HHMMSS>/
#     postgres_lrharvester.sql.gz    harvester database (required)
#     mysql_vufind.sql.gz            VuFind database (when vufind-db is running)
#     RESTORE.txt                    how to restore each file
#
# Unlike the full backup, any failed dump fails the whole operation and the
# incomplete folder is removed (an empty dump must never look like a backup).

BACKUP_DB_PREFIX="db_"

# _backup::dump_to <file.gz> <command...>   runs the command, gzips its stdout
_backup::dump_to() {
  local file="$1"
  shift
  "$@" | gzip > "${file}" || return 1
  # gzip of nothing is still a valid (tiny) file: require real content.
  [ -n "$(gzip -cd "${file}" 2>/dev/null | head -c 1)" ] || { echo "Error: empty dump: ${file}" >&2; return 1; }
}

_backup::write_db_restore_notes() {
  cat > "$1/RESTORE.txt" << NOTES
LA Referencia — database dump of $(date "+%Y-%m-%d %H:%M")
Run from the project directory ($(basename "${ROOT_DIR}")) with the containers running.

PostgreSQL (harvester) — replaces the current database objects:
  gunzip -c postgres_lrharvester.sql.gz | ./Docker/docker.sh dc exec -T postgres psql -U ${DB_USER} -d ${DB_NAME}

VuFind (MySQL), if mysql_vufind.sql.gz is present:
  gunzip -c mysql_vufind.sql.gz | ./Docker/docker.sh dc exec -T vufind-db ${BACKUP_MARIADB_RESTORE}
NOTES
}

_backup::dump_harvester() {
  local dir="$1"
  echo "Dumping PostgreSQL database '${DB_NAME}'..."
  if ! _backup::dump_to "${dir}/postgres_lrharvester.sql.gz" \
      dc exec -T postgres pg_dump --clean --if-exists -U "${DB_USER}" "${DB_NAME}"; then
    echo "Error: PostgreSQL dump failed (nothing was kept)." >&2
    return 1
  fi
}

_backup::dump_vufind() {
  local dir="$1" running="$2"
  if printf '%s\n' "${running}" | grep -Fxq vufind-db; then
    echo "Dumping VuFind database (MySQL)..."
    if ! _backup::dump_to "${dir}/mysql_vufind.sql.gz" \
        dc exec -T vufind-db sh -c 'exec mariadb-dump --single-transaction -uroot -p"$MARIADB_ROOT_PASSWORD" vufind'; then
      echo "Error: VuFind dump failed (nothing was kept)." >&2
      return 1
    fi
  else
    echo "Skipping VuFind database (vufind-db is not running)."
  fi
}

backup::dump_databases() {
  local root="$1" dir running
  if ! backup::prepare_destination "${root}"; then
    echo "Error: destination is not writable: ${root}" >&2
    return 1
  fi

  running="$(compose::running_services)"
  if ! printf '%s\n' "${running}" | grep -Fxq postgres; then
    echo "Error: PostgreSQL is not running. Start the platform first." >&2
    return 1
  fi

  dir="${root}/${BACKUP_DB_PREFIX}$(date +%Y%m%d_%H%M%S)"
  # Only a directory created by this run is safe to remove on a dump failure.
  mkdir "${dir}" || return 1

  _backup::dump_harvester "${dir}" || { rm -rf "${dir}"; return 1; }
  _backup::dump_vufind "${dir}" "${running}" || { rm -rf "${dir}"; return 1; }

  _backup::write_db_restore_notes "${dir}"
  backup::marker_content db > "${dir}/${BACKUP_MARKER}"
  echo "Database dump saved to: ${dir}"
}

backup::latest_db_dump() {
  find -H "$1" -mindepth 1 -maxdepth 1 -type d -name "${BACKUP_DB_PREFIX}*" 2>/dev/null | sort | tail -n 1
}

# --- Scheduled database dumps only ---------------------------------------------------------
#
# Independent of the full plan: its own script, log, cron line and systemd
# units, so either plan can be enabled or disabled without touching the other.
# Each run = `docker.sh backup-db <dir>` (services keep running), then removes
# db_<date> folders of this installation older than BACKUP_DB_KEEP_DAYS (never
# other folders of the destination). Old dumps are only pruned after a good dump.

BACKUP_DB_SCRIPT="${ROOT_DIR}/.db_backup.sh"
BACKUP_DB_LOG="${ROOT_DIR}/.cron_db_backup.log"
BACKUP_DB_KEEP_DAYS="${BACKUP_KEEP_DAYS}"

# One unit per installation: several checkouts on the same host must not
# overwrite each other's timer.
_backup::db_unit() {
  echo "lareferencia-db-backup-$(hash::short "${ROOT_DIR}")"
}

# Prints one line per missing requirement of the scheduled dump.
backup::db_schedule_missing_requirements() {
  cmd::exists docker || echo "'docker' is required but not installed."
  cmd::exists gzip || echo "'gzip' is required but not installed."
  if ! cmd::exists crontab && ! cmd::exists systemctl; then
    echo "Either 'crontab' or 'systemctl' is required for scheduling backups."
  fi
  system::compose_available || echo "'docker compose' or 'docker-compose' is required but not installed."
  return 0
}

# backup::write_db_script <dir>   writes .db_backup.sh (values quoted with %q)
backup::write_db_script() {
  local dest_dir="$1"
  {
    echo '#!/usr/bin/env bash'
    echo '# Auto-generated database-only backup script for LA Referencia'
    echo '# (PostgreSQL + VuFind MySQL dumps; services keep running).'
    echo 'set -euo pipefail'
    echo
    echo '# cron runs with a minimal PATH: make docker reachable.'
    echo 'export PATH="${PATH:-/usr/bin:/bin}:/usr/local/bin:/opt/homebrew/bin"'
    printf 'PROJECT_DIR=%q\n' "${ROOT_DIR}"
    printf 'DEST_DIR=%q\n' "${dest_dir}"
    printf 'KEEP_DAYS=%q\n' "${BACKUP_DB_KEEP_DAYS}"
    cat << 'EOF'

echo "=== Database dump: $(date '+%Y-%m-%d %H:%M:%S') ==="
cd "${PROJECT_DIR}"
./Docker/docker.sh backup-db "${DEST_DIR}"

# Only expired dumps of this installation (see backup::prune).
./Docker/docker.sh backup-prune db "${DEST_DIR}" "${KEEP_DAYS}"
EOF
  } > "${BACKUP_DB_SCRIPT}.new"
  chmod +x "${BACKUP_DB_SCRIPT}.new"
  mv -f "${BACKUP_DB_SCRIPT}.new" "${BACKUP_DB_SCRIPT}"
}

# Prints "<method> 03:<MM>".
backup::schedule_db_daily() {
  _backup::schedule "$(_backup::db_unit)" "LA Referencia Database Backup" "${BACKUP_DB_SCRIPT}" "${BACKUP_DB_LOG}"
}

backup::unschedule_db() {
  _backup::unschedule "$(_backup::db_unit)" "${BACKUP_DB_SCRIPT}"
}

# Prints "<method> 03:<MM>" when the database-only plan is scheduled, else nothing.
backup::db_schedule_status() {
  _backup::schedule_status "$(_backup::db_unit)" "${BACKUP_DB_SCRIPT}"
}

# Destination configured in .db_backup.sh (empty when never configured).
backup::db_schedule_destination() {
  [ -f "${BACKUP_DB_SCRIPT}" ] || return 0
  (
    eval "$(grep -E '^DEST_DIR=' "${BACKUP_DB_SCRIPT}" | head -n 1)"
    printf '%s\n' "${DEST_DIR:-}"
  )
}

# --- Scripts generated by an older version --------------------------------------------------
#
# Older .system_backup.sh / .db_backup.sh pruned with `find ... -exec rm -rf {}`:
# any folder of the destination (or any db_*), whoever made it. They are
# rewritten with the same destination (the schedule points at the script path,
# so it does not change).

_backup::script_is_legacy() {
  [ -f "$1" ] && grep -Fq 'rm -rf {}' "$1" && ! grep -Fq 'backup-prune' "$1"
}

# Destination saved in .system_backup.sh (DEST_DIR="<path>"; empty when none).
backup::system_script_destination() {
  [ -f "${BACKUP_SCRIPT}" ] || return 0
  sed -n 's/^DEST_DIR="\(.*\)"$/\1/p' "${BACKUP_SCRIPT}" | head -n 1
}

backup::upgrade_legacy_scripts() {
  local dest
  if _backup::script_is_legacy "${BACKUP_DB_SCRIPT}"; then
    dest="$(backup::db_schedule_destination)"
    if [ -n "${dest}" ] && backup::write_db_script "${dest}"; then
      ui::warn "Updated ${BACKUP_DB_SCRIPT#"${ROOT_DIR}/"}: retention now removes only this installation's expired dumps." >&2
    else
      ui::warn "${BACKUP_DB_SCRIPT#"${ROOT_DIR}/"} uses the old retention (may delete other folders of the destination): schedule it again (backup-db --schedule)." >&2
    fi
  fi
  if _backup::script_is_legacy "${BACKUP_SCRIPT}"; then
    dest="$(backup::system_script_destination)"
    if [ -n "${dest}" ] && backup::write_script "${dest}"; then
      ui::warn "Updated ${BACKUP_SCRIPT#"${ROOT_DIR}/"}: retention now removes only this installation's expired snapshots." >&2
    else
      ui::warn "${BACKUP_SCRIPT#"${ROOT_DIR}/"} uses the old retention (may delete other folders of the destination): configure the full backup plan again (wizard)." >&2
    fi
  fi
  return 0
}
