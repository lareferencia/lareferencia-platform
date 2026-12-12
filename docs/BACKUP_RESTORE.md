# Docker backups and recovery

Choose a plan based on what you need to recover. These commands apply to the
[standard Docker installation](../Docker/README.md#docker-upgrade-and-backup-guide).
A full Docker snapshot is separate from a Harvester network snapshot.

| Plan | What it saves | Service impact |
| --- | --- | --- |
| Database dump | Compressed PostgreSQL dump and a MariaDB dump if `vufind-db` is running | Applications stay online |
| Full snapshot | Database dumps, source checkout, configuration and local data, including local indexes | Stops running writers during the snapshot and attempts to restart them on exit |

Both plans require PostgreSQL to be running. If you need VuFind data, check
that `vufind-db` is running before starting. Back up external Solr separately.
Choose a writable destination outside the checkout. Restrict access to the
backups because they can contain credentials and repository data.

## Database dumps

Run from the platform root. The default destination is
`/var/backups/<checkout-directory-name>`. To create a one-time dump elsewhere, run

```bash
./Docker/docker.sh backup-db /srv/backups/lareferencia
```

Look for `db_YYYYMMDD_HHMMSS/RESTORE.txt`, `postgres_lrharvester.sql.gz`
and, when applicable, `mysql_vufind.sql.gz`. A failed dump removes the
incomplete directory created by that run.

To schedule daily dumps and check the schedule, run

```bash
./Docker/docker.sh backup-db --schedule /srv/backups/lareferencia
./Docker/docker.sh backup-db --status
```

Use `./Docker/docker.sh backup-db --unschedule` to disable only the database
schedule. The full snapshot plan is managed separately.

## Full snapshots

Run `./Docker/docker.sh wizard` and select **Data & Databases → System Backup
→ Full Backup Plan**. Choose a destination and whether to schedule daily runs
or start a backup immediately. The same menu offers **Database Dump Now**
and **Daily Database Dumps**.

A full snapshot creates `YYYYMMDD_HHMM/restore.sh` and
`lareferencia_snapshot_YYYYMMDD_HHMM.tar.gz` in the same folder. The archive
uses SQL exports for the databases and excludes build targets. After a run,
check `./Docker/docker.sh ps` to confirm that the expected services resumed.

## Scheduling and retention

Daily jobs use cron or a systemd user timer at a minute between 03:00 and
03:59. An inactive timer will not run. If the current crontab cannot be read,
resolve the reported error before retrying. Check `.cron_db_backup.log` for
scheduled dumps and `.cron_backup.log` for scheduled full snapshots.

- A run stops if the timestamped directory already exists. Retry in a new
  second for a dump or a new minute for a snapshot.
- Scheduled database dumps and the full snapshot script prune expired backups
  after a successful run. A one-time `backup-db` command skips pruning.
- The seven-day policy checks directory modification time, the timestamped
  name and the checkout path and plan recorded in `.lr-backup`. Manual exports,
  unmarked backups and backups from other checkouts remain untouched. Review
  these separately, especially after moving an installation.

## Restore and verify

**Test recovery on an isolated host first.** Imports can replace existing
database objects. Check the target database, Compose project, ports, mounts
and external service URLs before connecting to any live systems.

For a **database dump**, check the compressed files with `gzip -t`. Follow
the import instructions in `RESTORE.txt` from the target platform root, using
absolute paths to the dump files. Verify the import output and compare known
records and counts against the source.

For a **full snapshot**, copy its archive and matching `restore.sh` to an
empty directory on the isolated host. Review the archived configuration and
check the archive before running the script from that directory.

```bash
tar -tzf lareferencia_snapshot_YYYYMMDD_HHMM.tar.gz
bash restore.sh
```

Replace the timestamp with the actual archive name. The script extracts the
checkout, starts the databases, imports available SQL files and starts the
stack. **The script can print a completion message after an import failed.**
Review the import output, check database contents directly and confirm that
the applications can read the expected data before relying on the restore.
