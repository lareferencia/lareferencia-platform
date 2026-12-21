# Workflow: Actions, Scheduling and Engines

**Status:** current · **Last verified:** 2026-12-16

Operational reference for how network actions are defined, configured, scheduled and executed.
Decision records: [`WORKERS_TASKS_ACTIONS_ANALYSIS.md`](archive/WORKERS_TASKS_ACTIONS_ANALYSIS.md) and
[`IMPLEMENTACION_CONFIGURACION_ACCIONES_2026-08-27.md`](archive/IMPLEMENTACION_CONFIGURACION_ACCIONES_2026-08-27.md).

## Snapshot and XML cleanup

Run `NETWORK_CLEAN_ACTION` before `METADATA_ORPHAN_CLEANUP_ACTION`. Both protect the last valid and last harvested snapshots per network. Historical totals remain available in the Dashboard after older diagnostics are retired. XML cleanup is disabled by default. See the [retention policy and Shell migration](METADATA_CLEANUP.md).

## Action definitions (beans)

Actions are declared as `NetworkAction` beans in XML under `config/beans/`, grouped by concern and
profile: `harvesting.actions.xml`, `validation.actions.xml`, `xoai.actions.xml`,
`index.elastic.actions.xml`, `index.frontend.actions.xml`, `index.frontend.thesis.xml`,
`index.rcaap.actions.xml`, `cleaning.actions.xml`, `dark.actions.xml`, `entity.actions.xml`,
`network.actions.xml`, `project.actions.xml`, `historic.actions.xml`. Each action binds a **prototype** worker bean (e.g. `validationWorker`,
`darkStageWorker`, `entityExtractionWorker`).

The standard distribution loads `actions.xml`. The historical bundles
`actions.dc.xml`, `actions.dev.xml` and `actions.rcaap.xml` require installation-specific
resources, including `fulltext.actions.xml`. The development bundle also references
`rcaap.index.actions.xml` and `netindex.actions.xml`. These files are absent from
the standard distribution. UI labels are localized separately.

### Manual removal

To withdraw a source from an index, enable the removal action and run it explicitly
for that source. The scheduled workflow and **Run all actions** skip it. This applies
to Frontend, Thesis, both semantic indexes, XOAI, RCAAP, network profile removal
and custom indexing profiles. Full rebuilds and incremental publications still
remove documents as part of normal indexing.

Deleting the source itself also requires an explicit request. This applies to
`NETWORK_DELETE_ACTION` and the Flowable process `networkDelete`. Deleting a source
removes its data, while withdrawing it from an index keeps the harvested records.
Routine snapshot cleanup remains schedulable. If a legacy cleanup worker has
`deleteEntireNetwork=true` after applying saved settings, the scheduler skips
that whole action and logs the source and action name. Other actions continue.
Review the worker settings before running the skipped action manually.

On upgrade, the scheduler ignores old removal schedules. Admin and XLSX exports
show scheduling as disabled. No SQL migration rewrites the stored flags.
The API rejects `scheduleEnabled=true` for a manual action with `ACTION_MANUAL_ONLY`.
When importing an older XLSX, validation identifies the row, source acronym and
action that requests a prohibited schedule. Set `scheduleEnabled` to `false` for
that action in `actionsJson` and validate again. No sources are saved while any
row is invalid.

For custom XML, any explicit `UNINDEX` step makes the whole action manual.
If a custom action uses nonstandard names for both the action and its workers, set
`manualOnly` to `true` on its `NetworkAction` bean.

### Frontend indexing and removal

With the standard legacy engine, set `solrUrl` once in the Admin worker settings for
`frontendIndexer`. The initial value comes from `frontend.solr.url`. Both actions use
the current settings when submitted. A queued job keeps its own copy.

The original Frontend uses the RC6 settings and does not accept an XOAI filter.
To publish a subset, duplicate Frontend in Admin, choose a separate collection
and enter a filter on the copy. The original keeps its existing settings.

| Action | Operation | Effect |
|---|---|---|
| `FRONTEND_INDEXING_ACTION` | `INDEX` | Publishes the network using the existing full or incremental policy. |
| `FRONTEND_DELETE_ACTION` | `UNINDEX` | Removes this network from Solr, commits and verifies that no matching documents remain. |

Both use fresh instances of `frontendIndexerWorker`. Removal invalidates the incremental
baseline for the frontend and any configured semantic publishers sharing its collection.
The next publication can then rebuild the network. The harvested records stay in storage.

#### Upgrading an installation

Deploy the updated `config/beans/index.frontend.actions.xml` with the core library and
restart the harvester. No database migration is needed. The catalogue retains both action
keys, permissions and order. Only indexing can run on a schedule for this pair.

If the active `frontendDeleteWorker` configuration has a different `solrUrl`,
`solrNetworkIDField` or `serialLaneId`, the harvester logs the differing property names
and keeps using that worker for removal. Check the intended destination before changing
either configuration. To consolidate, align those settings and refresh the action catalogue.
The old row becomes unavailable. Later changes to `frontendIndexer` apply to both actions.

In Admin, open **Actions → Worker configurations** and use the trash icon on an
unavailable worker to remove its saved settings. Confirm only if you no longer need
those values, including for a rollback. A rediscovered worker uses any legacy settings
provided by the action or falls back to its defaults.
This operation leaves actions, indexing profiles, harvested records and Solr documents
intact. Active workers and indexing profiles never offer this option.

#### Custom actions

Existing `workers` lists and their `workerConfigurations` continue to work. A new action
can instead declare an ordered `steps` list. Each `WorkerStep` references a shared
`WorkerConfigurationDescriptor` and an operation implemented by an `OperationAwareWorker`.
The descriptor's `operationProperties` lists legacy switches controlled by the step.
For the frontend these are `executeDeletion` and `executeIndexing`. They remain available
in name-only XML. The separate deletion bean is still available for custom XML and Flowable.

### Thesis portal

The standard legacy catalogue declares `THESIS_INDEXING_ACTION` and `THESIS_DELETE_ACTION`
in `index.frontend.thesis.xml`. Both start disabled on first discovery. They share the
`frontendIndexerWorker` prototype and use the `thesisIndexer` configuration. The snapshot
history key remains `thesisIndexerWorker`, independent of `frontendIndexerWorker`.

1. Provision a separate Solr collection with the schema used by the selected VuFind crosswalk.
   The model and Docker settings use `/solr/thesis` for `thesis.solr.url`. This setting
   seeds the initial URL. It does not create the collection.
2. In Admin, open the application actions and edit the thesis indexing worker parameters.
   Verify the URL, crosswalk and filter. Use distinct physical collections even when proxies
   or aliases provide different URLs. The URL check cannot resolve aliases.
3. [Review existing source schedules](#initial-source-schedules) before enabling thesis indexing.
   Enable the action and select the sources to include in the scheduled workflow.
   Run a full publication for the first snapshot. Enable the manual removal action only
   if required. It removes all documents of the selected source from the thesis collection.

The default filter evaluates the **published XOAI** of each valid, active record before
the Solr crosswalk. Each comparison requires at least one matching occurrence.

```text
dc.type.driver=='info:eu-repo/semantics/doctoralThesis' OR dc.type.driver=='info:eu-repo/semantics/masterThesis'
```

**Check existing installations before enabling schedules.** If the saved `thesisIndexer`
configuration lacks `filterExpression`, Admin flags the profile. A manual indexing request
fails with `THESIS_FILTER_REQUIRED`. Scheduled runs and **Run all actions** reject the
entire plan before queuing any work if it includes Thesis indexing. This also prevents
harvesting and validation in that plan. Plans without Thesis indexing and the separate
manual **Remove from thesis index** action remain available.

Open **Admin → Application actions → Indexing profiles → Thesis → Parameters**.
Review the suggested filter, edit it if needed and save. To include every valid, active
record, explicitly clear the field and save (`"filterExpression": ""`). Restarting,
refreshing the catalogue or updating only the URL via the API leaves a missing filter
unresolved. Saving the profile does not rerun a rejected plan or republish records.

From RC7, `dc.type.driver` matches both direct values and nested values such as
`dc.type.driver.none` and `dc.type.driver.es`. Use `dc.type.driver:value` to keep
the previous direct-only selection. Existing `dc.type.driver.*` filters still match
descendants only. Run a full publication if this changes which records qualify.

Use `==` for exact values, `=%` for a regular expression matching the whole value,
and `AND`, `OR`, `NOT` or parentheses to combine conditions. A blank expression accepts
all valid records. If legacy XML also defines `contentFiltersByFieldName`, both filters apply.
An incremental run evaluates changed records and removes those that no longer match.
After editing a filter, changing collections or adjusting output settings, the administrator
must run a full publication for each affected source to include unchanged records.
For example, adding master's theses to a doctoral thesis filter requires a full run to
publish existing master's theses. Switching destinations leaves the old collection untouched.

**Upgrade** — deploy the updated action files together. No SQL migration is required.
The historical `index.thesis.actions.xml` remains available for custom
installations. Load only one thesis definition. Before switching from the historical file,
transfer any custom settings to the new profile and check the existing enablement policy.

### Custom indexing profiles

In **Admin → Application actions → Indexing profiles**, select **Create profile** to
start from the frontend schema defaults or **Duplicate** to prefill a profile's
settings. Copies of Frontend start with a blank filter. Copies of Thesis or a
custom profile inherit the source filter. Frontend and Thesis remain system profiles defined in XML.
Their parameters remain editable. This feature uses the legacy engine.

1. Provision a separate Solr collection compatible with the selected crosswalk.
   Use a distinct physical collection. URL comparisons cannot detect Solr aliases
   or different proxy addresses that reach the same collection.
2. Enter a display name, an identifier such as `articles` and the collection URL.
   Identifiers start with a lowercase ASCII letter and contain up to 40 lowercase
   letters, digits or underscores. The identifier stays fixed when you rename a profile.
3. Review the filter. For example, `dc.type.driver=='info:eu-repo/semantics/article'`
   selects articles. A blank filter includes every valid, active record.
4. Save and enable `ARTICLES_INDEXING_ACTION` in the catalogue. Run it manually
   for a source or opt that source into scheduled indexing. Enable
   `ARTICLES_DELETE_ACTION` only when needed. It removes that source's documents
   from the profile's collection and can only run manually.

Both actions start disabled and share one configuration. Duplicating a profile
clears the destination and leaves the original settings, network assignments,
schedules and indexing history in place. The copy gets its own history under
`articlesIndexerWorker`. Disable its actions to retire it.

Run a full publication when creating a profile or changing its selection or output.
The administrator decides when to run it. A profile edit alone does not trigger a rebuild.

**Returning to RC6** — Restore the RC6 application and its matching XML files together,
including the configuration directory persisted by Docker. RC6 keeps the saved
Frontend settings and marks the additional profiles unavailable.

**Earlier RC7 development builds** — Before switching versions, check whether
`application_worker_configuration.configuration` for `frontendIndexer` contains
`filterExpression`. Both RC6 and the current Frontend schema reject that property,
even when empty. Preserve any active expression for use on a separate profile
and resolve the old setting before restarting. Earlier snapshots may already contain
`configurationHash` in their indexing results. RC6 cannot read those results.
This release does not rewrite existing snapshots. Keep a backup before upgrading.

The Admin API accepts `GET` and `POST` on `/api/v5/indexing-profiles` and
`PUT` on `/api/v5/indexing-profiles/articlesIndexer` for custom profiles.
Creation and duplication use the same request shape. Supply a distinct `solrUrl`.
Omitted settings on creation use the descriptor defaults, including an empty filter.
For a new profile based on Frontend, combine the source schema properties with
`definition.copyProperties`. Those extra fields apply only to the new profile.

```json
{
  "identifier": "articles",
  "name": "Research articles",
  "configuration": {
    "solrUrl": "http://solr:8983/solr/articles",
    "filterExpression": "dc.type.driver=='info:eu-repo/semantics/article'"
  }
}
```

On update, both `PUT /api/v5/indexing-profiles/{workerKey}` and
`PUT /api/v5/worker-configurations/{workerKey}` preserve omitted settings for Solr
indexing profiles. The first route still requires the custom profile's `identifier`
and `name`. The worker route also edits system profiles. For example, sending
`{"configuration":{"pageSize":75}}` to `/api/v5/worker-configurations/thesisIndexer`
keeps the saved filter, destination and serial lane. An invalid expression or a JSON
`null` rejects the update without changing the saved settings. The original Frontend
still rejects `filterExpression`, even when empty. Workers outside these profiles
still require a complete replacement configuration.

Profile metadata lives in `application_worker_configuration.definition.profile`.
The two actions use the existing catalogue and network policies. Startup and
catalogue refresh reconstruct their steps from the installed frontend prototype.
Deploy the core, harvester and Admin together. No SQL migration or additional
XML declaration is required.

## Action catalog and per-network configuration (v5)

Defined in `lareferencia-core-lib` and persisted by migration
`lareferencia-shell/src/main/resources/db/migration/V5.0.0.8__Harvester_action_configuration.sql`
(the three tables were consolidated there; there is **no** `V5.0.0.9`/`V5.0.0.10` action migration —
`V5.0.0.9` is the dARK runtime configuration):

| Table | Entity | Purpose |
|---|---|---|
| `application_action` | `ApplicationAction` | Global action catalog (key, worker wiring) |
| `network_action` | `NetworkActionConfiguration` | Per-network config: `enabled`, `scheduleEnabled`, JSONB `configuration`, `updatedBy` |
| `application_worker_configuration` | — | Worker-level parameterization exposed in the Admin UI |

On first creation, the legacy catalogue uses `LegacyActionCatalogDefaults`. It
places `SEMANTIC_DB_INDEXING_ACTION` immediately after `SEMANTIC_INDEXING_ACTION`
and `SEMANTIC_DB_DELETE_ACTION` immediately after `SEMANTIC_DELETE_ACTION`. All four
start disabled. Unknown actions start disabled after the known actions.

For an existing catalogue with a saved order, reconciliation preserves the order,
enabled states and configuration. Newly discovered actions append disabled in
action-key order. Missing actions remain
unavailable in their original positions and recover their policy when rediscovered.

- Workers read options from `NetworkRunningContext.getBooleanActionOption(...)` — e.g. `HarvestingWorker`
  (`FORCE_FULL_HARVESTING`) and `ValidationWorker` (`DETAILED_DIAGNOSE`).
- Scheduled execution is guarded by `WorkflowService.setScheduledProcessGuard(BiConsumer<...>)` so the
  network-level schedule state is honored by both engines.

### Initial source schedules

When a source has no saved policy for a legacy action, the first property in the
action XML controls initial participation in scheduled runs. Later properties
configure the worker. For example, enabling `INDEX_FULLTEXT` alone leaves all
three of these indexing actions unscheduled.

| Portal | Source property that selects the portal | Independent option |
|---|---|---|
| Frontend | `INDEX_FRONTEND` | `INDEX_FULLTEXT` |
| Thesis | `INDEX_THESIS` | `INDEX_FULLTEXT` |
| RCAAP | `INDEX_RCAAP` | `INDEX_FULLTEXT` |

This rule applies to conditional actions with `runOnSchedule=true`. An absent
selector defaults to off. Manual-only actions and actions configured to run
on every schedule keep their existing behavior. For custom XML, check the
property order if several flags previously acted as alternative selectors.

**Upgrade** — Saved per-source choices take precedence, including schedules
previously enabled by full-text indexing. In Admin, review the scheduled actions
for each affected source and clear unintended selections before enabling a portal
globally. No SQL migration or reindexing is required. Changing a schedule leaves
published documents in place.

## Engines

```properties
workflow.engine=legacy   # legacy (TaskManager) | flowable
```

- **legacy** (default, `08-workflow.properties`): `TaskManager` launches workers;
  `launchWorkerWithResult(...)` returns a `WorkerLaunchResult`; `LegacyNetworkActionExecutor`
  runs all actions of a network.
- **flowable**: `WorkflowService` + delegates execute BPMN definitions in `config/processes/`
  (`harvesting`, `validation`, `frontend-indexing`, `xoai-indexing`, `network-processing`,
  `network-clean`, `network-delete` — `*.bpmn20.xml`).

Engine selection is wired with `@ConditionalOnProperty` (`TransactionManagerConfig`,
`INetworkActionExecutor`, `TaskManager`).

## Managing actions

- **API v5**: `GET/PUT /api/v5/networks/{networkId}/actions[/{key}]`, `/api/v5/application-actions`
  (with `/usage`, `/move`, `/refresh`), `/api/v5/worker-configurations`, and
  `POST /api/v5/networks/{id}/commands` (`{actionName, incremental}`).
- **Admin UI**: "Actions" page (application actions + worker parameters) and per-network schedule
  editor (manual/scheduled checkboxes + RJSF-generated configuration form).
- **Shell**: action commands and `config/beans/*actions.xml` definitions; configuration lives outside
  component scans in the shell (see dARK isolation notes in `dark.actions.xml` usage).
