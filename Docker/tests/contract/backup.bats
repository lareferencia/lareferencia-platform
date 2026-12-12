#!/usr/bin/env bats
# backup-db: database dumps only, now, without stopping services.

load ../helpers/sandbox

setup_file() { sandbox::build_template; }
setup() {
  sandbox::create
  DEST="${BATS_TEST_TMPDIR}/backups dir"     # with a space on purpose
}

dump_dir() { find "${DEST}" -mindepth 1 -maxdepth 1 -type d -name 'db_*'; }

@test "backup-db: PostgreSQL + VuFind running → two gzip dumps + RESTORE.txt" {
  export FAKE_RUNNING="postgres vufind-db solr"
  docker_sh backup-db "${DEST}"
  assert_success
  assert_output_contains "Database dump saved to: ${DEST}/db_"

  local dir
  dir="$(dump_dir)"
  [ "$(gzip -cd "${dir}/postgres_lrharvester.sql.gz")" = "-- fake PostgreSQL dump" ]
  [ "$(gzip -cd "${dir}/mysql_vufind.sql.gz")" = "-- fake MySQL dump" ]
  grep -q "psql -U lrharvester -d lrharvester" "${dir}/RESTORE.txt"
  assert_snapshot backup-db
}

@test "backup-db: does not stop or restart any service" {
  export FAKE_RUNNING="postgres vufind-db"
  docker_sh backup-db "${DEST}"
  assert_success
  refute_called " stop "
  refute_called " start "
  refute_called " up "
}

@test "backup-db: VuFind not running → only PostgreSQL, and says so" {
  export FAKE_RUNNING="postgres"
  docker_sh backup-db "${DEST}"
  assert_success
  assert_output_contains "Skipping VuFind database"
  local dir
  dir="$(dump_dir)"
  [ -f "${dir}/postgres_lrharvester.sql.gz" ]
  [ ! -e "${dir}/mysql_vufind.sql.gz" ]
}

@test "backup-db: PostgreSQL not running → fails, nothing created" {
  export FAKE_RUNNING="vufind-db"
  docker_sh backup-db "${DEST}"
  assert_failure
  assert_output_contains "PostgreSQL is not running"
  [ -z "$(dump_dir)" ]
  refute_called "pg_dump"
}

@test "backup-db: pg_dump fails → fails and removes the incomplete folder" {
  export FAKE_RUNNING="postgres vufind-db" FAKE_FAIL="pg_dump"
  docker_sh backup-db "${DEST}"
  assert_failure
  assert_output_contains "PostgreSQL dump failed"
  [ -z "$(dump_dir)" ]
}

@test "backup-db: mariadb-dump fails → fails and removes the incomplete folder" {
  export FAKE_RUNNING="postgres vufind-db" FAKE_FAIL="mariadb-dump"
  docker_sh backup-db "${DEST}"
  assert_failure
  assert_output_contains "VuFind dump failed"
  [ -z "$(dump_dir)" ]
}

@test "backup-db: destination not writable → fails before dumping" {
  export FAKE_RUNNING="postgres"
  mkdir -p "${DEST}" && chmod 500 "${DEST}"
  docker_sh backup-db "${DEST}/sub"
  chmod 700 "${DEST}"
  assert_failure
  assert_output_contains "destination is not writable"
  refute_called "pg_dump"
}

@test "backup-db: does not touch the daily backup plan" {
  export FAKE_RUNNING="postgres"
  docker_sh backup-db "${DEST}"
  assert_success
  [ ! -e "${SANDBOX_ROOT}/.system_backup.sh" ]
}

# --- backup-db --schedule: daily database dumps only -------------------------------------

crontab_file() { echo "${BATS_TEST_TMPDIR}/crontab"; }
db_script() { echo "${SANDBOX_ROOT}/.db_backup.sh"; }

@test "backup-db --schedule: one crontab line running .db_backup.sh daily at 03:xx" {
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  assert_output_contains "Daily database dump scheduled (cron) at 03:"
  assert_output_contains "into: ${DEST}"

  [ -x "$(db_script)" ]
  [ "$(wc -l < "$(crontab_file)")" -eq 1 ]
  grep -Eq '^[0-9]+ 3 \* \* \* cd .* && bash .*/\.db_backup\.sh >> .*\.cron_db_backup\.log 2>&1$' "$(crontab_file)"
  # Only scheduled: nothing dumped now, services untouched.
  refute_called "pg_dump"
  [ -z "$(dump_dir)" ]
}

@test "backup-db --schedule: does not create or schedule the full backup plan" {
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  [ ! -e "${SANDBOX_ROOT}/.system_backup.sh" ]
  ! grep -q "system_backup" "$(crontab_file)"
}

@test "backup-db --schedule twice: replaces its line, keeps the full plan and other jobs" {
  cat > "$(crontab_file)" << CRON
0 1 * * * /usr/bin/other-job
7 3 * * * cd ${SANDBOX_ROOT} && bash .system_backup.sh >> ${SANDBOX_ROOT}/.cron_backup.log 2>&1
CRON
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  docker_sh backup-db --schedule "${DEST}"
  assert_success

  [ "$(grep -c "db_backup.sh" "$(crontab_file)")" -eq 1 ]
  grep -qF "/usr/bin/other-job" "$(crontab_file)"
  grep -qF "bash .system_backup.sh" "$(crontab_file)"
}

@test "backup-db --unschedule: removes only the database line" {
  docker_sh backup-db --schedule "${DEST}"
  echo "7 3 * * * cd ${SANDBOX_ROOT} && bash .system_backup.sh >> x.log 2>&1" >> "$(crontab_file)"
  docker_sh backup-db --unschedule
  assert_success
  assert_output_contains "Daily database dump disabled."
  ! grep -q "db_backup.sh" "$(crontab_file)"
  grep -qF "bash .system_backup.sh" "$(crontab_file)"
}

@test "backup-db --status: disabled, then enabled with time and destination" {
  docker_sh backup-db --status
  assert_success
  assert_output_contains "Daily database dump: disabled"

  docker_sh backup-db --schedule "${DEST}"
  docker_sh backup-db --status
  assert_success
  assert_output_contains "Daily database dump: enabled (cron 03:"
  assert_output_contains "into: ${DEST}"
}

@test "backup-db --schedule: destination not writable → fails, nothing scheduled" {
  mkdir -p "${DEST}" && chmod 500 "${DEST}"
  docker_sh backup-db --schedule "${DEST}/sub"
  chmod 700 "${DEST}"
  assert_failure
  assert_output_contains "destination is not writable"
  [ ! -e "$(db_script)" ]
  [ ! -s "$(crontab_file)" ]
}

@test "backup-db: unknown option → usage" {
  docker_sh backup-db --bogus
  assert_failure
  assert_output_contains "Usage: ./Docker/docker.sh backup-db"
}

# old_backup <name> [kind] [installation]: expired folder in $DEST; with a kind,
# it carries the ownership marker (installation defaults to this sandbox).
old_backup() {
  mkdir -p "${DEST}/$1"
  if [ -n "${2:-}" ]; then
    printf 'installation=%s\nkind=%s\n' "${3:-${SANDBOX_ROOT}}" "$2" > "${DEST}/$1/.lr-backup"
  fi
  touch -t 202001010300 "${DEST}/$1"
}

@test ".db_backup.sh: dumps the databases and prunes only old db_* folders" {
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  old_backup db_20200101_030000 db
  old_backup 20200101_0300 snapshot
  mkdir -p "${DEST}/db_recent"

  export FAKE_RUNNING="postgres vufind-db"
  run _sandbox::run_env bash "$(db_script)"
  assert_success
  assert_output_contains "Database dump saved to: ${DEST}/db_"

  [ ! -e "${DEST}/db_20200101_030000" ]   # old database dump: pruned
  [ -d "${DEST}/20200101_0300" ]          # full-plan snapshot: never touched
  [ -d "${DEST}/db_recent" ]
  [ -n "$(find "${DEST}" -name postgres_lrharvester.sql.gz)" ]
  refute_called " stop "
}

@test ".db_backup.sh: failed dump → fails and keeps the old dumps" {
  docker_sh backup-db --schedule "${DEST}"
  old_backup db_20200101_030000 db

  export FAKE_RUNNING="postgres" FAKE_FAIL="pg_dump"
  run _sandbox::run_env bash "$(db_script)"
  assert_failure
  [ -d "${DEST}/db_20200101_030000" ]
}

# --- wizard: 💾 System Backup → 🗓️ Daily database dumps only ----------------------------

@test "wizard daily database dumps: shows the option and the current status" {
  wizard "🗄️" "💾" "🗓" no
  grep -qF "choose: 🗓️  Daily Database Dumps" "${GUM_LOG}"
  grep -qF "confirm: Enable the daily database dump? → no" "${GUM_LOG}"
  assert_output_contains "Current status: disabled"
  assert_output_contains "Daily database dump is disabled."
}

@test "wizard daily database dumps: answering no disables only the database schedule" {
  docker_sh backup-db --schedule "${DEST}"
  echo "7 3 * * * cd ${SANDBOX_ROOT} && bash .system_backup.sh >> x.log 2>&1" >> "$(crontab_file)"

  wizard "🗄️" "💾" "🗓" no
  assert_output_contains "Current status: enabled (cron, daily at 03:"
  ! grep -q "db_backup.sh" "$(crontab_file)"
  grep -qF "bash .system_backup.sh" "$(crontab_file)"
}

# --- scheduling failures are reported (cron / systemd) ---------------------------------

systemd_dir() { echo "${BATS_TEST_TMPDIR}/home/.config/systemd/user"; }

@test "backup-db --schedule: crontab fails → nonzero exit, error shown, no success message" {
  export FAKE_CRONTAB_FAIL=42
  docker_sh backup-db --schedule "${DEST}"
  assert_failure
  assert_output_contains "crontab could not install the job (exit 42)"
  assert_output_contains "the daily database dump was NOT scheduled"
  refute_output_contains "Daily database dump scheduled"
}

@test "backup-db --schedule (systemd): enable fails → nonzero exit, units removed" {
  export LR_BACKUP_SCHEDULER=systemd FAKE_SYSTEMCTL_FAIL="enable"
  docker_sh backup-db --schedule "${DEST}"
  assert_failure
  assert_output_contains "systemd could not enable"
  refute_output_contains "Daily database dump scheduled"
  [ -z "$(ls -A "$(systemd_dir)" 2>/dev/null)" ]
}

@test "backup-db --schedule (systemd): success → enabled timer, status says enabled" {
  export LR_BACKUP_SCHEDULER=systemd
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  assert_output_contains "Daily database dump scheduled (systemd) at 03:"
  docker_sh backup-db --status
  assert_output_contains "Daily database dump: enabled (systemd 03:"
}

@test "backup-db --status (systemd): timer installed but inactive → reported as INACTIVE" {
  export LR_BACKUP_SCHEDULER=systemd
  docker_sh backup-db --schedule "${DEST}"
  assert_success
  export FAKE_TIMER_INACTIVE=1
  docker_sh backup-db --status
  assert_success
  assert_output_contains "Daily database dump: INACTIVE (systemd timer installed for 03:"
  refute_output_contains "Daily database dump: enabled"
}

@test "wizard daily database dumps: crontab fails → failure reported, no success message" {
  export FAKE_CRONTAB_FAIL=42 FAKE_GUM_INPUT="${DEST}"
  wizard "🗄️" "💾" "🗓" yes
  assert_output_contains "crontab could not install the job (exit 42)"
  assert_output_contains "❌ Error: The daily database dump was NOT scheduled"
  refute_output_contains "successfully configured"
}

@test "wizard full backup plan: crontab fails → failure reported, no success message" {
  export FAKE_CRONTAB_FAIL=42 FAKE_GUM_INPUT="${DEST}"
  wizard "🗄️" "💾" "📦" yes yes no
  assert_output_contains "❌ Error: The daily automatic backup was NOT scheduled"
  refute_output_contains "successfully configured"
}

@test "wizard daily database dumps: inactive systemd timer → status shows INACTIVE" {
  export LR_BACKUP_SCHEDULER=systemd
  docker_sh backup-db --schedule "${DEST}"
  export FAKE_TIMER_INACTIVE=1
  wizard "🗄️" "💾" "🗓" no
  assert_output_contains "Current status: INACTIVE (systemd timer for 03:"
}

# --- retention: only expired backups of THIS installation ---------------------------------

@test "backup-db: the new dump carries the ownership marker of this installation" {
  export FAKE_RUNNING="postgres"
  docker_sh backup-db "${DEST}"
  assert_success
  local marker; marker="$(dump_dir)/.lr-backup"
  grep -Fxq "installation=${SANDBOX_ROOT}" "${marker}"
  grep -Fxq "kind=db" "${marker}"
}

@test ".db_backup.sh on a shared destination: prunes only its own expired dumps" {
  docker_sh backup-db --schedule "${DEST}"
  old_backup db_20200101_030000 db                         # ours, expired → pruned
  old_backup db_manual_export                              # made by hand
  old_backup db_20200102_030000 db /srv/other-installation # another installation
  old_backup db_20200103_030000                            # older version: no marker
  old_backup db_20200104_030000 snapshot                   # wrong kind
  old_backup unrelated-folder

  export FAKE_RUNNING="postgres"
  run _sandbox::run_env bash "$(db_script)"
  assert_success

  [ ! -e "${DEST}/db_20200101_030000" ]
  [ -d "${DEST}/db_manual_export" ]
  [ -d "${DEST}/db_20200102_030000" ]
  [ -d "${DEST}/db_20200103_030000" ]
  [ -d "${DEST}/db_20200104_030000" ]
  [ -d "${DEST}/unrelated-folder" ]
  assert_output_contains "Kept 1 expired db backup(s) without an ownership marker"
}

@test "backup-prune snapshot: prunes only expired snapshots of this installation" {
  old_backup 20200101_0300 snapshot                         # ours, expired → pruned
  old_backup 20200102_0300 snapshot /srv/other-installation
  old_backup 20200103_0300                                  # no marker
  old_backup db_20200101_030000 db                          # the other plan's dump
  old_backup db_manual_export
  old_backup unrelated-folder
  mkdir -p "${DEST}/20991231_0300"
  printf 'installation=%s\nkind=snapshot\n' "${SANDBOX_ROOT}" > "${DEST}/20991231_0300/.lr-backup"  # recent

  docker_sh backup-prune snapshot "${DEST}" 7
  assert_success
  [ ! -e "${DEST}/20200101_0300" ]
  [ -d "${DEST}/20200102_0300" ]
  [ -d "${DEST}/20200103_0300" ]
  [ -d "${DEST}/db_20200101_030000" ]
  [ -d "${DEST}/db_manual_export" ]
  [ -d "${DEST}/unrelated-folder" ]
  [ -d "${DEST}/20991231_0300" ]
}

@test "backup-prune: unknown kind or bad days → fails, nothing removed" {
  old_backup 20200101_0300 snapshot
  docker_sh backup-prune everything "${DEST}" 7
  assert_failure
  docker_sh backup-prune snapshot "${DEST}" "-1"
  assert_failure
  [ -d "${DEST}/20200101_0300" ]
}

@test "full plan (.system_backup.sh): marks its snapshot and prunes only its own expired ones" {
  old_backup 20200101_0300 snapshot                         # ours, expired → pruned
  old_backup 20200102_0300 snapshot /srv/other-installation
  old_backup db_20200101_030000 db                          # the database plan's dump
  old_backup db_manual_export
  old_backup unrelated-folder

  export FAKE_RUNNING="postgres" FAKE_GUM_INPUT="${DEST}"
  # configure the plan → destination → no daily schedule → run it now
  wizard "🗄️" "💾" "📦" yes no yes
  grep -q "backup-prune snapshot" "${SANDBOX_ROOT}/.system_backup.sh"
  ! grep -q "rm -rf {}" "${SANDBOX_ROOT}/.system_backup.sh"

  [ ! -e "${DEST}/20200101_0300" ]
  [ -d "${DEST}/20200102_0300" ]
  [ -d "${DEST}/db_20200101_030000" ]
  [ -d "${DEST}/db_manual_export" ]
  [ -d "${DEST}/unrelated-folder" ]
  local snap; snap="$(find "${DEST}" -mindepth 1 -maxdepth 1 -type d -name '2[0-9]*_[0-9]*' ! -name '20200102_0300' | head -n 1)"
  [ -n "${snap}" ] || { echo "${output}"; false; }
  grep -Fxq "installation=${SANDBOX_ROOT}" "${snap}/.lr-backup"
  grep -Fxq "kind=snapshot" "${snap}/.lr-backup"
}
