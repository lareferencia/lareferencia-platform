# Incremental Processing Developer Manual

**Status:** current · **Last verified:** 2026-12-12

## Purpose and implemented scope

This manual replaces the original issue proposal. It documents the behavior implemented in the current source tree for full and incremental harvesting, validation, and Solr indexing. Each snapshot has its own catalog, validation database and manifest. Historical detail may be retired under the [snapshot retention policy](METADATA_CLEANUP.md).

The catalog delta is immutable snapshot evidence, not a consumable work queue. Multiple indexers and retries can therefore read the same delta independently without changing it.

Pipeline:

    Harvesting
      catalog.db: change_type N / U / D / NULL
            |
            v
    Validation
      validation.db: result + change_type
      validation-manifest.json: validator fingerprint + scope
            |
            +--> IndexerWorker
            +--> SemanticIndexerWorker
                  FULL: delete network and rebuild
                  INCREMENTAL: process change_type IS NOT NULL

The parent is the snapshot recorded as previousSnapshotId, not the most recently indexed snapshot.

## Component map

| Component | Implemented responsibility |
|---|---|
| HarvestingWorker | Full/incremental OAI-PMH window, parent selection and snapshot lifecycle. |
| CatalogDatabaseManager | Catalog copy, schema migration and change_type reset. |
| OAIRecordCatalogRepository | N/U/D/NULL classification, upserts, tombstones and delta queries. |
| IOAIRecord / ValidationRecord | Backward-compatible transport of change_type. |
| ValidationDatabaseManager | Validation schema migration, parent copy and inherited-marker reset. |
| RecordValidationRepository | Validation UPSERT and tombstone creation. |
| ValidationRecordPaginator | Full pagination or change-only pagination. |
| ValidationWorker | Parent reuse, changed-record validation and manifest scope. |
| ValidatorFingerprint / ValidationManifestStore | Validator fingerprint and FULL/INCREMENTAL manifest. |
| IRecordFingerprintHelper / PrefixedRecordFingerprintHelper | Solr identity resolution and stable numeric ID. |
| BaseIndexerWorker | Checks the parent result and the current attempt history for each worker. |
| IndexerWorker | Publishes eligible documents and removes incremental exclusions. |
| FullUnindexerWorker | Invalidates affected results before deleting and verifying the network. |
| SemanticIndexerWorker | Same contract plus embedding enrichment for valid UPSERTs. |
| Spring XML worker definitions | Explicit solrRecordIDValue per transformation. |

## Lifecycle corrections (2026-10-04)

An empty incremental validation is a successful new validation: the child owns a copy of the parent's complete results, retains its active/valid/transformed totals, writes an `INCREMENTAL` completion manifest, and finishes as `VALID`.

Validation preparation uses the same statistics service instance for initialization, observations and finalization. It removes old destination results only for full validation, opens the copied database before applying tombstones, and never deletes a reused copy. Final counters are reconstructed from all active SQLite rows, including inherited rows. Revalidated rows replace their previous detailed observations.

`VALIDATING`, `VALIDATION_FINISHED_ERROR` and `VALIDATION_STOPPED` are appended to `SnapshotStatus`, preserving existing ordinal values. A snapshot becomes `VALID` only after successful result finalization and manifest publication. Failed or cancelled validation can be retried on its harvested catalog; it is never eligible as a completed parent. The API includes these states in its running/error/stopped filters. A requested full validation never reuses parent results.

The pipeline fingerprint includes the validator, both transformations in execution order, network metadata used by transformations and detailed diagnose mode. The old completion manifest is invalidated before work starts; a new one is published only on success. Legacy validator-only fingerprints cause a full validation once.

Identify is advisory: handled request/parsing failures and unexpected runtime exceptions are logged and fall back to second granularity. Missing, blank or unsupported granularity values use the same fallback; whitespace around supported OAI granularities is normalized. Cancellation during Identify stops preparation without starting ListRecords. A subsequent ListRecords rejection still fails harvesting.

Harvesting now discovers provider granularity by default, records UTC start times, retains provider deletion datestamps, reconciles final size from active catalog rows and preserves failures across pages and sets. Empty sets do not finalize a snapshot before other sets finish. Cancellation produces `HARVESTING_STOPPED`; storage or missing-metadata errors prevent success. An inherited active record rejected by prevalidation becomes a tombstone in the child.

Completed harvests write `harvesting-configuration.json`, identifying the source, sets, metadata formats, prevalidator and UTC clock convention. Changed or missing provenance forces full harvesting. Therefore the first incremental harvest after upgrading an older installation establishes a full baseline. Missing parent catalogs are explicit errors rather than silently creating incomplete incremental snapshots.

Catalog and validation copies use SQLite `VACUUM INTO`, which includes committed WAL contents and leaves the parent unchanged.

Regression tests: `IncrementalValidationLifecycleTest`, `HarvestingLifecycleTest`, `OAIHarvestResponseTest`, `HarvestingConfigurationStoreTest`, `SQLiteSnapshotCopyTest`, `ValidatorFingerprintServiceTest`, and `OAIRecordCatalogRepositoryIncrementalTest` in core-lib.

## 1. Harvesting

### On-disk layout

For a network and snapshot, PathUtils derives a snapshot directory below store.basepath. The relevant files are catalog/catalog.db, validation/validation.db, validation/validation-manifest.json, and metadata-store files addressed by their metadata hash. This flow uses SQLite and filesystem storage; it does not use a Parquet backend.

HarvestingWorker creates the snapshot and records metadata through ISnapshotStore. It starts in full mode by default. The action option FORCE_FULL_HARVESTING overrides an incremental request.

For an incremental action it calls findLastGoodKnownSnapshot. If no parent exists, it logs the reason and falls back to full. With a parent it reads the parent start datestamp, rounds it to the configured OAI-PMH granularity, and passes the resulting from value to IHarvester. The new snapshot stores previousSnapshotId, lastIncrementalDatestamp, and inherited size.

Full harvesting initializes an empty SQLite catalog and requests the complete source. Incremental harvesting copies the parent catalog, clears inherited change_type values, and applies only records and deleted headers returned by the OAI-PMH window. An empty incremental harvest is still successful: the copied catalog remains the complete snapshot and all rows have change_type=NULL.

For every event the worker stores XML in IMetadataStore, upserts OAIRecord through OAIRecordCatalogRepository, and updates progress. Final size is reconciled from active catalog rows. It closes the catalog and marks the snapshot finished, failed or stopped. stop() signals both harvester and worker; cleanup is performed by the main run lifecycle.

### Action orchestration

The action layer passes the incremental boolean to workers. LegacyNetworkActionExecutor resolves the configured worker bean, applies effective action configuration, calls setIncremental, assigns NetworkRunningContext, and submits it to the task manager. FlowableNetworkActionExecutor passes the same value as a BPMN process variable; BaseWorkerDelegate applies it before invoking the worker. The worker logic is therefore independent of the orchestration engine, while legacy remains the default deployment choice.

## 2. Catalog delta

The oai_record table has nullable change_type with a check constraint allowing only N, U, D, or NULL. Index idx_change_type supports changed-only queries.

| Value | Meaning |
|---|---|
| N | New record in this catalog. |
| U | Active record whose metadata changed, or deleted record restored to active. |
| D | OAI-PMH deletion/tombstone. |
| NULL | Inherited or repeated with the same metadata hash. |

No validation status, index status, retry state, or destination-specific state is stored in the catalog.

CatalogDatabaseManager copies the parent database before harvesting. It checks PRAGMA table_info(oai_record), adds the column when absent, creates the index if needed, and clears inherited markers in the new copy. The parent is never modified and migration is idempotent. Legacy catalogs generate a warning; only the new copy is migrated.

OAIRecordCatalogRepository compares original_metadata_hash and deleted during each upsert:

| Incoming event | Previous row | Stored result |
|---|---|---|
| Metadata | Identifier absent | Active row with N. |
| Metadata | Active, hash differs | Update with U. |
| Metadata | Active, same hash | Update datestamp; keep NULL. |
| Metadata | Previously deleted | Restore deleted=0; set U. |
| Deleted header | Active | Set deleted=1; set D. |
| Deleted header | Already deleted in parent | Keep NULL. |
| Deleted header | Identifier absent | Insert tombstone with D. |

If a row was marked N or U earlier in the same harvest and is repeated with identical metadata, its existing mark is retained. The implementation uses identifier-based upsert rather than INSERT OR REPLACE so that the previous row can be compared.

## 3. Validation database

record_validation contains nullable change_type with the same N/U/D constraint and index idx_rv_change_type. ValidationRecord carries the field. IOAIRecord.getChangeType() is a default method returning NULL, preserving behavior for non-catalog implementations.

The fixed columns are identifier_hash (primary key), identifier, datestamp, is_valid, is_transformed, published_metadata_hash, deleted, and change_type. Rule results are represented by dynamic rule_<ruleId> BOOLEAN columns; detailed rule occurrences remain in the separate occurrence table when the validator requests them.

ValidationWorker attempts to copy the parent validation.db. ValidationDatabaseManager migrates an old copy when needed and clears inherited markers; the parent remains immutable.

When reuse is not possible, the worker opens the snapshot catalog and streams every non-deleted OAIRecord. It loads original metadata from the filesystem store, runs the configured transformer and validator, and persists the complete result set. This is the full-validation path and is independent of catalog change markers.

- N and U are revalidated and written through an UPSERT; their marker is preserved.
- D creates or updates a tombstone with deleted=1, is_valid=0, is_transformed=0, and change_type=D. markDeletedRecord creates the row when no parent validation row exists.
- NULL retains the inherited validation result and is not revalidated.

RecordValidationRepository upserts by identifier_hash, updates dynamic rule_* columns, binds change_type from the source record, and inserts a minimal tombstone when required.

ValidationRecordPaginator has changedOnly mode. Count and page SQL use WHERE change_type IS NOT NULL in that mode; full mode reads every validation row. Indexers enable this mode only after the manifest confirms incremental scope.

Validation counters query active rows with deleted=0. Tombstones remain invalid for indexing, but are excluded from active, valid, transformed, and per-rule totals. Revalidated active observations use deleted=false and retain their source change_type.

## 4. Validator manifest and fingerprint

ValidatorFingerprint identifies the complete validation pipeline and includes root-level scope. A current manifest has formatVersion 2, algorithm SHA-256, canonicalizer validation-pipeline-v2, hash, and scope. Scope is FULL or INCREMENTAL.

ValidationWorker computes the fingerprint during preparation and writes the completion manifest only after results and final totals have been persisted. INCREMENTAL is written only when a parent exists, its manifest is readable, fingerprints match, and the validation copy succeeds. A requested full run, changed fingerprint, missing parent or manifest, copy failure, or unverifiable condition produces FULL.

Historical manifests containing only the fingerprint still deserialize because scope is optional, but missing scope is unsafe and forces full validation. A warning tells operators to regenerate validation with an explicit scope.

## 5. Solr identity contract and configuration

solrRecordIDField remains the Solr field used in DELETE queries. solrRecordIDValue was added to both indexer workers because the value depends on the XSLT and core; it is never inferred from the field name.

| solrRecordIDValue | Resolved value |
|---|---|
| fingerprint | Existing textual fingerprint, networkAcronym_md5. |
| record_id | Positive Long derived from that fingerprint. |
| identifier | OAI identifier. |

Frontend uses `id` with `fingerprint`. Both upserts and deletes use the network acronym and the stored catalog hash. The OAI-PMH provider uses `item.handle` with `identifier`. The two remaining identity formats are resolved by `IRecordFingerprintHelper`. A changed source identifier represents a different record. There is no rename tracking. The old identifier needs its own deletion or a full rebuild from a snapshot that excludes it.

Example worker properties:

    <property name="solrRecordIDField" value="id"/>
    <property name="solrRecordIDValue" value="fingerprint"/>

An old incremental bean without solrRecordIDValue logs a warning and falls back to full indexing. Changing an XSLT or identity field requires reviewing both properties and performing a full rebuild.

## 6. Stable numeric record_id

The XSLT record_id parameter is no longer generated from snapshotId plus a counter. PrefixedRecordFingerprintHelper computes the existing textual fingerprint, applies XXHash64, and normalizes it with:

    long positive = hash & Long.MAX_VALUE;

The result is deterministic for the same identifier and network, invariant under metadata-only changes, sensitive to identifier/network changes, and always in [0, Long.MAX_VALUE]. The textual fingerprint and catalog OAIRecord.id MD5 are unchanged. No collision table or explicit collision handling was added.

Existing Solr documents made with the old ID do not match the new identity. The first post-deployment indexing must therefore be full.

## 7. Choosing a Solr indexing mode

A delta is safe only when all of the following hold.

- The action requests incremental indexing and supplies `solrRecordIDValue`.
- The current validation manifest has scope `INCREMENTAL`.
- `previousSnapshotId` identifies a distinct parent with `INDEXED` for this exact Spring worker bean.
- The same worker has no recorded failure on the current snapshot.

The check uses PostgreSQL, including retained parent rows whose SQLite files have been cleaned up. A missing result or a success from another worker cannot authorize a delta. A failed retry on the current snapshot may have left a partial index even if its parent succeeded. A requested incremental that fails these checks logs the reason and rebuilds the network automatically. A database error that prevents reading or saving results fails the job.

Full indexing checks SQLite before deleting the network, then publishes eligible records from the complete validation database. Deleted and invalid rows are skipped before XML access. Unreadable XML on a valid record remains an error. A failure after the delete can leave a partial index.

Incremental indexing reads only rows with `change_type IS NOT NULL`. It deletes tombstones, invalid records and records excluded by content filters, then upserts eligible records. An empty delta still requires a trusted parent. No delta markers are consumed.

## 8. Semantic indexing and unindexing

Semantic workers use the same decision. The API worker defaults to full indexing without a configured identity. The precomputed worker inherits the Frontend identity and defaults to a full run.

The active delete actions use `FullUnindexerWorker`. Its `indexerUrls` map associates publishers with their configured cores. Frontend and semantic workers sharing a URL lose their successes together. If a custom deletion URL matches none of the configured URLs, all workers in that map are invalidated conservatively. Custom configurations must keep the maps and effective URLs aligned.

Invalidation removes only successful results for the latest valid snapshot and its immediate parent in a separate transaction before sending the delete. The parent matters when retrying the same snapshot. The current snapshot matters when indexing its child. A successful delete commits and verifies zero remaining network documents. See the [operator guide](INDEXING_RESULTS.md) for recovery steps.

## 9. Compatibility, limits, and operational rules

- Legacy catalog and validation databases remain readable; new columns are added only to new copies.
- Missing or legacy manifest scope is unsafe and forces full validation/indexing.
- Full validation scope automatically implies a full index.
- There is no index_pending, per-destination table, or consumable progress flag.
- Indexers never open catalog.db; they consume the classification copied into validation.db.
- Elastic, entity, and other specialized indexers are outside this refactor.
- The record_id parameter name and existing XSLTs are unchanged.
- Prevalidation is not optimized. If the prevalidator changes between harvests, full processing remains the safe operation.

## 10. Verification

The [test commands](INDEXING_RESULTS.md#verificación) cover the PostgreSQL result map, SQLite pagination, empty deltas, full recovery, XML-free tombstones and Solr request ordering. `SolrUnindexConfigurationTest` in Harvester App loads the production XML with shared and dedicated cores.
