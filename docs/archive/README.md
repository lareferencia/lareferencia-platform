# Documentation archive

These records describe earlier implementations, design decisions and verification runs. Commands may assume obsolete schemas, local fixtures or old ports. Start with the [current guides](../DOCUMENTATION_INDEX.md) for deployment and upgrades.

## Verification procedures and evidence

- [Harvesting, cancellation and batch actions](verification/ADMIN_UI_OPERACIONES.md)
- [Browser checks of navigation, reports and historical metadata](verification/ADMIN_UI_VERIFICACION.md)
- [Solr indexing of a historical snapshot](verification/ADMIN_UI_INDEXACION.md)
- [Historical and filtered validation reports](verification/DASHBOARD_ETAPA_2_EVIDENCIAS.md)
- [dARK CSV and usage widget checks](verification/DASHBOARD_DARK_DOCKER.md)

## Plans, analyses and release records

- [RC4 integration report](RELEASE_5.0.0_RC4.md)
- [Earlier Angular integration checklist for local authentication and API v5](DASHBOARD_V5_MIGRATION.md)
- [React migration plan and implementation record](DASHBOARD_PLAN_MIGRACION_REACT.md)
- [Dashboard integration handoff](DASHBOARD_PLAN_CONSOLIDACION.md)
- [Configuration cleanup proposal on hold](CONFIG_CLEANUP_PROPOSAL.md)
- [Angular feature baseline for the React migration](DASHBOARD_ANALISIS_ANGULAR.md)
- [Technical baseline by module revision](DASHBOARD_CONTEXTO_TECNICO.md)
- [Findings from the earlier validation interface](DASHBOARD_FALENCIAS_VALIDACION.md)
- [TaskManager queue analysis](ANALISIS_TASKMANAGER_ENCOLAMIENTO_CORE_LIB.md)
- [dARK authentication design and implementation record](DARK_MINTER_AUTHENTICATION_PLAN.md)
- [Proposal for parallel validation](FUTURE_VALIDATOR_TRANSFORMER_PARALLELIZATION.md)
- [Merge design record; function is now `merge_dirty_entities_and_relations()` (implemented)](ANALISIS_MERGE_ENTIDADES.md)
- [§2/§3 resolved in code; inventory kept as reference](ANALISIS_SYNCHRONIZED.md)
- [Transaction architecture; "recommended configuration" is not applied anywhere](ARQUITECTURA_TRANSACCIONAL.md)
- [Implemented; read-only transactions close with `rollback()`](REFACTORING_TRANSACCIONAL.md)
- [Historical implementation record; its frontend path references predate React-only static](DYNAMIC_SCHEMA_REFACTORING.md)
- [Incremental processing already implemented](WORKERS_TASKS_ACTIONS_ANALYSIS.md)
- [Migrations consolidated in `V5.0.0.8`](IMPLEMENTACION_CONFIGURACION_ACCIONES_2026-08-27.md)
- [Historical file-based auth mechanism (removed; superseded by `AUTHENTICATION.md`)](AUTENTICACION_FILE_BASED.md)
- [Historical documentation plan snapshot — its authentication and legacy-UI findings were superseded on 2026-09-29](PROPUESTA_ACTUALIZACION_DOCUMENTACION_2026-09-23.md)
- [Manual dARK operations plan](DARK_ISSUES_PLAN_CONTEXT.md)
- [Admin and API development backlog](HARVESTER_ADMIN_WEB_V5_BACKLOG.md)
- [Solr 9.11 upgrade design](solr_9_11_upgrade_plan.html)
- [Docker improvement backlog](DOCKER_IMPROVEMENTS.md)

## Earlier archive

| Document | Reason | Replaced by |
|---|---|---|
| [ANALISIS_INDEXACION_MULTITHREAD.md](ANALISIS_INDEXACION_MULTITHREAD.md) | Describes the buffer→distributor→writers pipeline removed in commit `1b894e7` (2025-11-09) | [ENTITY_INDEXING_ARCHITECTURE.md](../ENTITY_INDEXING_ARCHITECTURE.md) |
| [ARQUITECTURA_CATALOGO_SQLITE.md](ARQUITECTURA_CATALOGO_SQLITE.md) | Pre-incremental catalog schema; superseded by the incremental implementation (commit `7cf2a01`, 2026-09-04) | [ISSUE_INCREMENTAL_RECORD_PROCESSING.md](../ISSUE_INCREMENTAL_RECORD_PROCESSING.md) |
| [ANALISIS_REDUNDANCIA_VALIDACION.md](ANALISIS_REDUNDANCIA_VALIDACION.md) | Its central claim ("no incremental state machine") was superseded on 2026-09-04 | [ISSUE_INCREMENTAL_RECORD_PROCESSING.md](../ISSUE_INCREMENTAL_RECORD_PROCESSING.md) |
| [ANALISIS_OPTIMIZACION_TRANSACCIONAL_READONLY.md](ANALISIS_OPTIMIZACION_TRANSACCIONAL_READONLY.md) | Proposal already implemented in code (read-only `REQUIRES_NEW` transactions) | [REFACTORING_TRANSACCIONAL.md](REFACTORING_TRANSACCIONAL.md) |
| [HARVESTER_ADMIN_WEB_V5_TECHNICAL_PLAN.md](HARVESTER_ADMIN_WEB_V5_TECHNICAL_PLAN.md) | Plan executed: React admin web + `/api/v5` merged to `main` (2026-08→09) | [HARVESTER_ADMIN_WEB_V5_BACKLOG.md](HARVESTER_ADMIN_WEB_V5_BACKLOG.md) |
| [changelog.md](changelog.md) | Historical changelog through version 4.2.3 | [Platform changelog](../../CHANGELOG.md) |
| [PACKAGE_MIGRATION_GUIDE.md](PACKAGE_MIGRATION_GUIDE.md) | Content merged into `REFACTORING_PACKAGE_STRUCTURE.md` (package list verified against `core-lib`) on 2026-09-23 | [REFACTORING_PACKAGE_STRUCTURE.md](../REFACTORING_PACKAGE_STRUCTURE.md) |
