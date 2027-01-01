# Changelog

## Unreleased

- Validation saves valid and transformed counts every 1,000 records and at
  completion. It streams incremental changes and skips redundant diagnostic
  cleanup on fresh runs. dARK Enrichment looks up published ARKs by page.
  Existing profiles and database schemas still work.
  [Validation and compatibility](docs/VALIDACION_COMPATIBILIDAD.md#progreso-de-la-validación-por-bloques)

- dARK reads tracking by page and uses the existing SQLite ID index for ordered
  catalog scans. Scheduled incremental staging skips unchanged confirmed drafts
  and publications before loading XML. Run a full pass after mapping changes.
  [Configuration and upgrade notes](docs/CONFIGURATION_PROPERTIES.md)

## 5.0.0-rc7

RC7 changes how rules select XOAI values, how sources are scheduled and how enriched metadata reaches search indexes. It also adds configurable indexing profiles and a preview of the metadata sent to dARK.

### Upgrading from 5.0.0-rc6

**Before resuming scheduled work**, check the features your installation uses. The standard Docker Dev setup and national nodes can keep `vufind5` and their existing Solr schema.

| If you use… | What to check before the next run |
| --- | --- |
| XOAI rules or filters | Simple paths now include descendants. Preview removal, replacement and cardinality rules. Use `:value` for direct values only. |
| `ImportEnrichments` | **Breaking change.** Convert legacy mappings to `fields` and review which properties will become public. Incompatible profiles fail before processing records. |
| Thesis indexing | Check the saved filter. A missing filter blocks every task in a workflow that includes Thesis. An explicitly empty filter indexes all valid, active records. |
| Scheduled maintenance | Plan manual runs for index withdrawal, source deletion and orphan XML cleanup. Snapshot cleanup can still run on schedule. |
| dARK deposits | Preview the L1 JSON and L2 XML. Saved profiles keep their rules and the former `dark.metadata.schema` setting is ignored. |
| Central node using `vufind5lr` | Verify support for numeric FORD scores in the destination core before enabling the profile. |

**Deployment order.** Install the OAI-PMH provider stylesheets first. Then deploy Harvester with its matching crosswalks, including `imf2xoai.xsl`, updated `mdformats.xml` and worker XML files. The changes above require no SQL migration.

#### When to process existing records again

- **Harvest again** to recover previously discarded languages or regenerate stored DIM conversions. Existing native DSpace XOAI needs no conversion.
- **Validate** after changing rules or enrichment mappings. The first validation after upgrading recomputes each source's active catalog. Allow time for this before scheduling publication.
- **Reindex affected sources in full** when the published metadata, filter, destination or output mapping changes. Incremental indexing can skip unchanged records. A full publication replaces the source's documents in the target collection. [Check Solr destinations](docs/WORKFLOW_ACTIONS.md#choosing-solr-destinations)
- **OAI-PMH response changes** apply immediately to existing indexed XML. Record datestamps stay unchanged, so downstream harvesters may need to request older records again. Refresh stored Solr fields separately as described below.

### XOAI rules and SQLite enrichments

#### Field selection

- **Compatibility change.** Simple field paths in rules, indexing filters and Admin's XPath generator now select direct and nested values in document order. For example, `dc.type.driver` also finds `dc.type.driver.none`. Use `:value` for direct values only. Wildcards, explicit XPath expressions and write destinations retain their previous behavior.
- The Thesis filter now recognizes DRIVER types nested under a language or `none`. For example, a doctoral thesis stored under `dc.type.driver.none` matches the standard `dc.type.driver` filter. Shell export selectors keep their [existing syntax](docs/METADATA_EXCHANGE_FORMAT.md#52-selectores-y-comodines).
- For example, `dc.title.none` now reads both an untagged title and a translation under `dc.title.none.es`. Use `dc.title.none:value` to select only the untagged title. [Selector examples](docs/VALIDACION_COMPATIBILIDAD.md#selección-de-valores-xoai)

#### Migrating ImportEnrichments

1. Replace `mappings` or `groups` with `fields`. Specify the producer, source and destination on each row.
2. Remove `fields[].property`. Keep `condition.property` for numeric tests. Combine separate mappings for scores or jurisdiction with the value they describe.
3. Preview a known record in Admin. Each accepted occurrence publishes its value and **all top-level scalar properties** together in XOAI. Check that the producer's properties are suitable for publication.

Admin lists detected properties and evaluates conditions per occurrence. Review both primary and secondary transformers. [Configuration and migration examples](docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite)

### Metadata conversion and OAI-PMH

#### Languages and duplicate values

- Harvester preserves `xml:lang` when converting OAI-DC to XOAI. A Spanish title becomes `dc.title.none.es`. Untagged titles remain under `dc.title.none`. Native DSpace XOAI retains its original structure. Review direct-child XPath expressions. [Language paths](docs/INDEXING_RESULTS.md#idiomas-en-la-cosecha-oai-dc)
- OAI-DC reads language only from the fourth level. It keeps the first occurrence of each combination of term, language and exact text. Identical Spanish and Portuguese titles both survive. A three-level path such as `dc.title.es` remains untagged. [Deduplication](docs/INDEXING_RESULTS.md#deduplicación-en-la-salida-oai-dc)
- DIM output omits the placeholder qualifier on translated titles. DIM input now converts to DSpace-style XOAI nesting. OpenAIRE and VuFind 5 read this structure.
- Grouped XOAI exports now read languages from DSpace Dublin Core paths. For example, `dc.description.abstract.spa` yields qualifier `abstract` and language `spa` while preserving the original path. Explicit `language` fields take precedence. [Grouped occurrences](docs/METADATA_EXCHANGE_FORMAT.md#53-ocurrencias-agrupadas)

#### Published fields and descriptions

- Direct values such as `dc.title` now publish alongside `dc.title.none` in document order. This can change the first title in METS. DIM and OpenAIRE emit structured fields. Entities DC, the OAI index and VuFind 5 also read direct values. METS now uses supported date functions for its UTC creation timestamp.
- Harvester and the OAI-PMH provider now exclude flat and nested `dc.description.provenance` notes from Solr's `metadata.dc.description` and the bibliographic descriptions in OAI-DC, RDF, ETDMS and DIDL. Full XOAI and DIM exports still include these notes. OAI harvest provenance is unchanged.
- Run full OAI indexing to refresh existing descriptions and `metadata.dc.type` for the Thesis and LA Referencia contexts. [Direct values](docs/INDEXING_RESULTS.md#valores-directos-de-dublin-core-en-xoai) · [Provenance](docs/INDEXING_RESULTS.md#procedencia-en-las-descripciones)

### Source management and scheduling

#### Admin and Shell spreadsheets

- Admin and Shell now use the same 21-column XLSX format and validation rules. Shell exports and automatic backups include tags and the selected engine's action policies. Imports validate all rows and save them in one transaction. Older 19-column files preserve existing tags and policies but cannot recreate them on new sources.
- Match Shell's `workflow.engine` (default `legacy`) and attribute profiles to Harvester. A blank or omitted `published` now means `false` in Shell. Invalid flags and unknown references are rejected. Blank metadata fields default to `oai_dc` and `xoai`. [Shell instructions](lareferencia-shell/README.md#source-spreadsheets) · [API and compatibility](docs/HARVESTER_MANAGEMENT_API_V5.md#intercambio-xlsx-de-fuentes)

#### Scheduling and manual actions

- Admin now distinguishes enabling an action from including it in a source's scheduled workflow. Checkboxes save immediately. **Run scheduled workflow now** in the legacy engine uses the scheduled selection even without a cron expression. Existing settings and commands are unchanged. [Source actions and scheduling](docs/WORKFLOW_ACTIONS.md#source-actions-and-scheduling)
- The legacy engine now registers schedules for new sources created through API v5 or its XLSX importer after the transaction commits. The first run starts at the next cron occurrence without a Harvester restart. A failed transaction leaves no scheduled tasks. Flowable is unchanged. [Initial source schedules](docs/WORKFLOW_ACTIONS.md#initial-source-schedules)
- Harvester restarts now preserve saved source action policies and their last editor. Empty and partial configurations keep inheriting global options, including forced full harvesting and detailed diagnostics. Missing policies still use the initial defaults. Values copied by earlier starts remain in place. [Source policies on restart](docs/WORKFLOW_ACTIONS.md#source-policies-on-restart)
- Full-text indexing alone no longer schedules a source for Frontend, Thesis or RCAAP. For new source policies, only the first property of a conditional legacy action selects it. existing schedules are preserved. Review sources previously selected through `INDEX_FULLTEXT` and check property order in custom XML. [Initial source schedules](docs/WORKFLOW_ACTIONS.md#initial-source-schedules)
- Scheduled workflows skip index withdrawals, source deletion and orphan XML cleanup, including schedules saved before the upgrade. A cleanup configured with `deleteEntireNetwork=true` logs a warning and is skipped while other actions continue. Regular indexing, full rebuilds and snapshot cleanup remain schedulable. [Manual removal](docs/WORKFLOW_ACTIONS.md#manual-removal)
- The API and XLSX exports show effective schedules. Imports reject prohibited schedules before saving any source and identify the row, source and action. Set `scheduleEnabled=false` for `METADATA_ORPHAN_CLEANUP_ACTION` in older workbooks. New legacy catalogs disable this action by default. Existing enablement and Shell commands are unchanged. [Cleanup procedure](docs/METADATA_CLEANUP.md)
- Admin identifies the action and source when a disabled action is requested individually. Batch results are unchanged. Before disabling a global action, Admin asks operators to check source workflows. The existing `/usage` endpoint remains available. [Disabling actions](docs/WORKFLOW_ACTIONS.md#disabling-an-action)

### Solr indexing and removal

#### Frontend, Thesis and custom profiles

- Admin can create and duplicate legacy indexing profiles without editing XML. Frontend and Thesis remain system profiles. The original Frontend keeps its RC6 settings without an XOAI filter. Thesis and custom profiles, including copies of Frontend, support filters. Each new profile requires a separate Solr collection and creates two disabled actions. Indexing can be scheduled per source and removal is manual. [Configure a profile](docs/WORKFLOW_ACTIONS.md#custom-indexing-profiles)
- The optional Thesis portal uses a separate Solr collection and an XOAI filter. Both actions start disabled. Set the destination before enabling them. Indexing results keep the RC6 JSON format.
- If the Thesis filter is missing, review and save it in Admin before running the affected workflow. Manual removal remains available. Harvester does not migrate filters or republish records automatically. [Thesis setup and recovery](docs/WORKFLOW_ACTIONS.md#thesis-portal)
- Partial updates to Solr indexing profiles now preserve omitted settings, including the XOAI filter, destination and serial lane, through both API routes. New custom profiles use descriptor defaults and require their own Solr URL. Invalid filters and JSON `null` are rejected. [API examples](docs/WORKFLOW_ACTIONS.md#custom-indexing-profiles)

#### Shared worker settings

- The standard legacy frontend actions now share one Solr destination in `frontendIndexer`. Existing XML worker lists remain supported. Deploy the updated `index.frontend.actions.xml`. If the old deletion settings differ, the separate worker stays active until you align them and refresh the catalogue. [Worker configuration](docs/WORKFLOW_ACTIONS.md#frontend-indexing-and-removal)
- XOAI and both semantic indexers now share settings with their manual removal actions in the standard legacy configuration. Deploy the updated XML with Harvester. Different URLs, network fields or execution lanes keep the old removal worker active. Matching pairs retire the old settings key and use the action's operation even if old mode flags were customized. Update scripts that write to retired keys. [Settings and compatibility](docs/WORKFLOW_ACTIONS.md#upgrading-shared-solr-settings)
- Administrators can remove an unavailable worker's saved settings after confirmation in Admin. Active workers and indexing profiles are protected. [Worker configuration](docs/WORKFLOW_ACTIONS.md#frontend-indexing-and-removal)

#### VuFind profiles

- **Standard installations and Docker Dev** keep `vufind5`. It publishes bibliographic fields without the central node's enrichment facets. Direct identifiers now populate `identifier_str_mv` and web addresses populate `url`. IBICT also reads direct `dc.source` values into `source_reference_txt_mv`.
- **The LA Referencia central node** uses `vufind5lr` for XOAI sources. Verify multivalued strings (`*_str_mv`) and single-valued numeric fields (`*_f`, type `pfloat`) on the actual destination. Without numeric support, Solr rejects documents containing FORD scores. [Schema requirements](docs/VUFIND5LR.md#esquema-y-activación)
- The central profile reads flat and structured XOAI. It preserves FORD scores and license jurisdictions, separates licenses, RightsStatements.org declarations and copyright notices, and assigns `NO_LICENSE` when no L1 license is identified, including records awaiting evaluation.
- Inferred Sustainable Development Goals appear as distinct facet codes. Each code retains its own score for the record view. Update VuFind facets and translations alongside the index. [Score mapping](docs/VUFIND5LR.md#predicciones-multietiqueta) · [VuFind driver](https://github.com/LA-Referencia-IOI/vufind/pull/4) · [VuFind theme](https://github.com/LA-Referencia-IOI/vufind-themes/pull/3)

### dARK deposits

#### Profile selection and preview

- Connection, L1, L2 and advanced settings now have separate edit controls. Assign dARK Enrichment to a source to add published ARKs during transformation.
- Preview, evaluation and deposit use the same L1 rules. Network overrides take priority over format assignments, the general profile and the bundled template. Open bundled templates in the transformer editor as unsaved drafts. Save creates a new profile with all its rules. Existing profiles must emit final `dark.*` fields.
- L1 requires only a title among its eight bibliographic fields. The templates normalize document types to COAR URIs. The new field selection rule supports priority, uniqueness, capture groups and URL filtering.
- Collection evaluation reports coverage and destination URL selection without reserving ARKs. If a custom profile omits a valid `dark.target`, the bundled template searches the original identifiers, preferring repository pages. [Evaluation API](docs/HARVESTER_MANAGEMENT_API_V5.md#evaluación-de-colecciones-dark)
- L2 sends the original XML in its storage schema by default. Administrators can select an installed crosswalk for each source format. Converting XOAI-OpenAIRE to DSpace XOAI can lose relationships when nested groups are flattened.
- Admin shows the L1 JSON and outgoing L2 XML. When a conversion is selected, operators can also inspect the stored XML. Check format support before resuming deposits. Payload changes can trigger updates. [Configuration](docs/CONFIGURATION_PROPERTIES.md)

#### Updating saved L1 profiles

Bundled template corrections do not overwrite saved copies. Compare the following rules and preview L1 before applying changes.

- **XOAI rules 10, 50 and 70.** The template reads `dc.title:value`, `dc.date:value` and `dc.type:value` to prioritize the main title and exclude accession dates and version labels. Only direct values in final fields supply the payload and target URL.
- **XOAI rules 51–55.** When the source contains both `Año 2022` and `2022`, the edition year now takes precedence over an older citation. Conflicting edition years leave the year unset if no higher-priority date exists. [Year extraction](docs/VALIDACION_COMPATIBILIDAD.md#extracción-del-año-en-dark-l1-xoai)
- **XOAI and XOAI-OpenAIRE rule 133.** Set the destination to `dark.language:value`. A first language of `spa` followed by `es` now produces `es`. [Dictionary destinations](docs/VALIDACION_COMPATIBILIDAD.md#destino-exacto-en-traducciones-por-diccionario)

### Developer tools

- Added [`lareferencia-vufind-indexing`](.agents/skills/lareferencia-vufind-indexing/SKILL.md) for verifying XOAI crosswalks, enriched Solr fields and reindexing, and [`lareferencia-vufind`](.agents/skills/lareferencia-vufind/SKILL.md) for maintaining and testing bibliographic records, search results, facets and translations.
- Updated the existing `lareferencia-metadata-enrichment`, `lareferencia-metadata-export`, `lareferencia-license-export` and `lareferencia-features` skills. They now cover ImportEnrichments configuration and validation, embedding compatibility, license traceability through VuFind, and coordination of VuFind repository changes and the RC7 release cycle.

## 5.0.0-rc6

RC6 builds on 5.0.0-rc5. Administrators can test rules against harvested XML, apply enrichments from multiple producers and evaluate dARK mappings before reserving identifiers. Repository users can open original resources and download identifier reports. Harvesting, indexing and cleanup now handle incomplete runs more explicitly.

### Upgrading from 5.0.0-rc5

#### Required database migration

Before starting Harvester or another application using the updated Core Lib, use the **new Shell** with the target installation’s database configuration. From the platform root, check the migration history.

```bash
cd lareferencia-shell
java -jar lareferencia-shell.jar database_info
```

If migration **5.0.0.18** is pending, review all pending migrations, run `java -jar lareferencia-shell.jar database_migrate`, then repeat `database_info`. Confirm that all required migrations show **Success** before starting applications. Installations that already applied 5.0.0.18 can skip the migration command.

This migration adds the JSONB column `network.resource_link_xpaths`. It moves earlier development overrides for `xoai` and `xoai_openaire` out of the source attributes, preserving other settings. Sources without overrides inherit the configured defaults.

#### Compatibility checks for affected installations

- **Enrichment profiles.** Review saved rules and exported profiles that use `ImportEnrichments`. Replace `mappings` or `groups` with `fields` and specify the producer for each row. Remove obsolete keys even when empty. Revisit conditions that compare different fields or publish several outputs together. Each condition now applies to one occurrence. Import, save and preview reject the old format. Validation stops before processing records and identifies the profile and rule. [Migration examples](docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite)
- **Cleanup automation.** Replace `--snapshotId` and positional arguments with the numeric network ID. For example, `clean-orphan-metadata --networkId 42` previews eligible files for network 42. Only add `--dryRun false` after reviewing the preview. Each deletion run processes a bounded batch.
- **Docker networking.** Solr, VuFind’s MariaDB and Elasticsearch now bind to `127.0.0.1` by default. Review `LR_IP_INFRA` before upgrading if clients connect from another host.
- **Custom Solr actions.** Check the target core before deleting documents. Semantic API deletion uses `semantic.solr.url` when set and otherwise uses Frontend. Custom XML without `indexerUrls` still loads with a warning. Configure the [publisher map](docs/INDEXING_RESULTS.md#desindexar-una-red) or run a full index after unindexing before resuming incremental updates.
- **Existing indexes.** Force a full rebuild of each affected target after an external restore, an interrupted run with no recorded result, external writes, or changes to the core, filters or XSLT. Do the same if the previous index is unreliable. Avoid concurrent indexing and deletion for the same network and core.
- **VuFind 5 indexes.** Reindex existing records from XOAI to apply the updated description mapping. The Solr schema stays the same.
- **Launch scripts.** Replace hardcoded RC5 paths under `target/` with the stable launchers in the corresponding module directories, `harvester.jar`, `lareferencia-shell.jar`, `entity-rest.jar` and `oai-pmh.jar`.

### Harvesting, storage and cleanup

- HTTP 503 responses now count toward the configured per-batch attempt limit. The harvester honors `Retry-After` in seconds or HTTP-date format, falls back to the configured delay for invalid headers and wakes up on cancellation.
- OAI harvesting preserves supplementary Unicode characters, including when a character spans input buffers. Debug logging uses the same XML filter as normal harvesting. XOAI field readers and transformation rules preserve values split between text and CDATA. Bitstream extraction retains the numeric source SID.
- Full-text extraction, downloads and bitstream cleanup traverse each network by record identifier and checksum. Later files are processed even when earlier files stay eligible or change status during a run.
- The metadata store publishes each new gzip file atomically. Concurrent saves of the same XML preserve deduplication. Existing files are still reused by hash.
- XXHash64 encodes metadata and fingerprints as UTF-8 regardless of the JVM locale. Stored hashes are preserved. Reharvesting unchanged metadata previously hashed with a different encoding can produce a new hash.
- Batch workers retain the original cause of a page failure even if rollback also fails. Callers using Spring proxies can now retrieve that failure.

#### What remains after cleanup

- Admin, Shell and the cleanup workers protect the last valid and last harvested snapshots per network. If both refer to the same snapshot, only one is needed. Cleanup skips networks with no valid snapshot.
- The Dashboard retains dates, durations and aggregate counts for older valid snapshots. Retiring a snapshot removes its local catalog, record details and rule statistics. XML shared with a protected snapshot remains available.
- Run snapshot cleanup before orphan XML cleanup, with other writers paused for that network. Read failures stop the operation and cancellation stops further deletions. [Retention and safeguards](docs/METADATA_CLEANUP.md)

### Administration and rule editing

#### Finding and managing rules

- The validator and transformer catalogs include searchable guidance, examples and parameters in Spanish, English and Portuguese. Both editors use capabilities supplied by Core Lib. Annotated extensions can expose XPath selection, applicability checks and per-value results without registering rule IDs in Admin.
- Profile lists and source selectors now load validators and transformers beyond the first 200. Vocabulary rows are numbered. Long lists support filtering and pagination, and expandable mappings show field-level validation.
- Copy one rule or a selection to another profile of the same type, including unsaved edits. Copies receive new IDs and retain transformation order. Bulk deletion asks for confirmation and preserves unrelated drafts. The [management API](docs/HARVESTER_MANAGEMENT_API_V5.md) rejects the entire operation if any draft or selected rule is invalid.
- Closing a rule with unsaved edits prompts for confirmation, including when using Escape. Drafts remain available while the profile stays open.

#### Testing a draft before saving

1. Open **Test this rule**, select a repository and harvest, then load the first active record or enter an exact OAI-PMH identifier. Choose original or published XML. On smaller screens, switching between the form and preview preserves the sample and draft.
2. **Validate this XML** shows one verdict, the values and counts behind it, and how boolean operators and quantifiers treat missing fields. Test applicability separately to understand why a record was skipped.
3. **Transform this XML** compares ordered values before and after the rule, including empty and duplicate occurrences and changes to the OAI-PMH identifier. **View differences** highlights XML changes while ignoring serialization formatting.

#### XPath and validation behavior

- [XPath 1.0 validation](docs/HARVESTER_MANAGEMENT_API_V5.md#regla-de-validación-xpath) supports boolean conditions and node counts. For example, apply a rule only to books and require an author or editor. Admin and Dashboard display skipped rules as **Not applicable** and exclude them from pass and failure counts.
- Six new rules select occurrences with XPath. The three validators check value length, regular-expression format and membership in a controlled vocabulary. The three transformers remove duplicate values, remove empty occurrences and keep the first selected value in document order. Existing XOAI rules remain available. Profiles and exports using the former V5 names for the length, regex, duplicate and empty rules still load.
- Entering a valid XOAI field updates the editable XPath as you type. Both editors show the match count and sample values on the original or published XML before saving. The optional custom XPath prefixes section opens automatically for rules with configured prefixes. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md#selectores-de-ocurrencias-xpath)
- **Remove XML elements · XPath** removes selected XML elements with their descendants. The rule editor previews the selected XML blocks and shows their removal in the diff. Existing XPath value rules keep their leaf selection behavior.
- Saving or previewing a draft checks the full boolean expression and each regular expression, reporting the offending fragment and position. Stored rules keep their previous behavior for absent fields. An invalid expression is reported when a matching field is evaluated. Year validation handles numbers outside the supported range as invalid years.
- Swagger UI can load the Harvester v5 OpenAPI specification again. The condition preview documents its required inputs and the JSON response that indicates whether a rule applies to the selected record. In Docker development, Swagger’s **Try it out** uses the gateway’s published port.

### Enrichments and metadata exports

#### Applying enrichment data

- `ImportEnrichments` matches records by catalog ID so edits to harvested XML do not break the match. Each network reads its own SQLite edition. The reference network supplies field and property suggestions and a sample for preview.
- Each `fields` row selects a producer, source field, JSON property and optional XOAI destination. The editor builds the form from the rule schema. A numeric condition can restrict the output, for example to publish a predicted FORD area only when its probability is at least 0.70. Preview shows the observed value, threshold and decision.
- `enrichments merge` combines published SQLite editions for the same network, snapshot and variant. It preserves results and provenance by producer so one `ImportEnrichments` rule can use fields from multiple producers. [Edition format](lareferencia-metadata-tools/docs/METADATA_ENRICHMENT_PACKAGE.md)
- Metadata Tools can merge sealed SQLite editions on filesystems that update access times during reads. The merge still checks the source digest and detects changes to the underlying file.

#### Exporting changes and preparing classification data

- `export-metadata --since-export` compares the current LGK with a compatible previous export. It writes new and updated records and keeps the current population and removals in `inventory.sqlite` for the next run. [Incremental export guide](docs/METADATA_EXPORT.md#exportar-cambios-desde-un-paquete-anterior)
- XOAI export mappings accept lists of value selectors in document order. The publications, bibliographic, classification and licenses profiles now include direct and nested values. The Python readers accept the previous and current profile versions.
- The `common-full` v1.2 profile preserves repository URLs, landing-page identifiers, dates and file links grouped by bundle. Grouped XOAI projections accept leading `authority` and `confidence` elements and omit groups with only these auxiliary fields.
- XOAI mappings support record selection by value prefix. The FORD profile exports all titles, descriptions and subjects of matching records.
- FORD annotation profile 1.1 maps 29 reviewed branches of the Peruvian FORD vocabulary to second-level BECyT labels. Original subjects and occurrence provenance are retained, and equivalent codes produce one label. [FORD annotation guide](lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md)
- `prepare-classification-dataset` produces plain or EmbeddingGemma text per annotated record. Second-level FORD remains the default. Training can also use six first-level FORD areas or ODS 1–17 when those labels are available. Prediction can reuse the training recipe and label profile with `--recipe-from`.
- `compute-metadata-embeddings` accepts classification datasets and carries their reference labels into JSONL and SQLite vector packages.

### Solr indexing and OAI-PMH publication

#### Index consistency and recovery

- Solr now rebuilds a network automatically when the same indexer did not publish the parent snapshot successfully or its last attempt on the current snapshot failed. This recovers skipped updates and deletions independently for Frontend and OAI-PMH. Full rebuilds skip deleted and invalid rows without reading XML. Fingerprint deletes use the same catalog hash as inserts.
- Full Solr rebuilds check the validation database and read its first page before deleting a network’s indexed documents. A later read failure marks the run as failed. After repairing the source, run a full rebuild to replace a partial index.
- Unindexing invalidates the affected publication results before deletion. Delete-only workers commit and verify the removal even without a paginator. A failed commit or documents remaining for the network fail the operation. The bundled XOAI, RCAAP and thesis actions identify their publishers. XOAI retains the `xoaiDeleteWorker` type and saved settings such as `pageSize`. [Index recovery](docs/INDEXING_RESULTS.md)
- Incremental bibliographic and semantic Solr indexing removes records that cease to match the configured content filter. The API-based semantic indexer sends each successfully processed page once and reports empty records separately from successful embeddings. Embedding batches with a missing vector or an unexpected vector dimension are rejected.
- The SQLite semantic indexer supports scalar-quantized Solr vector fields. Set `indexing.embeddings.solr-field-class=solr.ScalarQuantizedDenseVectorField` to match the core schema. The default is `solr.DenseVectorField`. The indexer sends FLOAT32 vectors from the SQLite package, and Solr applies the quantization configured in its schema.

#### OAI-PMH client compatibility

- OAI-PMH now includes the entire UTC day for date-only `until` values and preserves second-level bounds across pages. Invalid ranges return `badArgument`. Malformed tokens and unavailable pages return `badResumptionToken`. Existing token formats remain readable.
- OAI-PMH ListIdentifiers reads only the Solr fields needed for headers and set memberships, reducing the data transferred for each page.
- The provider now advertises **transient deletions**. Standard incremental XOAI indexing replaces previously public records that become withdrawn, invalid or filtered out with dated deletion headers. Full rebuilds and explicit unindexing remove those headers. No Solr schema or configuration changes are required for this behavior.
- **Reactivation limitation.** Active records retain their source dates. A client that harvested a deletion yesterday may miss a record restored today with an older source date. Reconcile against a full listing when complete coverage is required. [Deletion behavior](docs/INDEXING_RESULTS.md#bajas-temporales-de-oai-pmh)

#### VuFind 5 indexing

- The VuFind 5, LR and IBICT crosswalks combine distinct, nonempty `dc.description` values into a single Solr `description` field. Descriptions appear longest first, with a blank line between values. Provenance and recognized repository notes are excluded from both `description` and `allfields`. Search text in `allfields` retains source order. [Harvester PR #55](https://github.com/lareferencia/lareferencia-lrharvester-app/pull/55)
- For XOAI sources, `vufind5lr` maps predicted and enriched qualifiers to dedicated fields outside `topic` and `allfields`. Numeric range filters support FORD area and field probabilities and the margin over the next prediction.
- Configure `pfloat` and `*_f` on the target core before enabling the profile. Reindex affected networks and verify the fields. To revert, select `vufind5` and reindex again. [Setup and verification](docs/VUFIND5LR.md)

### Entity indexing in LA Referencia and IBICT

- The Shell’s `index-entities` command honors the provenance filter across all entity types when the type is omitted. Concurrent indexing of records that share a related entity now reads its complete field values.
- Entity indexing's oldest-date filter skips unparseable dates and returns an empty result if none are valid.
- The Elasticsearch indexer stops submitting new writes on the first HTTP 400. HTTP 429 retries are bounded and respect valid `Retry-After` values. A timeout after transmission leaves the result unknown. Already submitted writes may still succeed.
- A terminal error stops the next page from starting. Shell signals failure and records the last completed page, affected UUIDs and outcomes in `elasticReport`. Check unknown results at the destination before retrying. [Operator report](docs/ENTITY_INDEXING_ARCHITECTURE.md#execution-and-operator-report)

### dARK identifiers

#### Mapping and evaluation

- Administrators can select an imported first-level (L1) transformer for both preview and staging. The API protects the selected profile from deletion. The built-in mapping accepts title-only records without authors or publication year.
- The dARK admin can evaluate the latest completed harvest for a network with a temporary L1 mapping. The evaluation reports failure reasons and optional field coverage across all active records, including records without an ARK. It runs in the background without reserving ARKs or saving the mapping. The harvester keeps the ten most recent evaluations in memory. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md)
- The published dARK ARK transformation rule supports a configurable XOAI destination and defaults to `dc.identifier.dark`. The destination field is documented in Spanish, English and Portuguese. dARK includes an importable transformer profile.
- The harvester admin uses consistent Spanish, English and Portuguese labels for ARK management, collection evaluation and dARK settings, including status and error messages.

#### Reservations, recovery and reconciliation

- Scheduled staging retries explicit pre-allocation refusals and defers batches during prolonged authority or NAAN lookup outages. The harvester resumes from the recorded snapshot on startup or at the retry deadline, including the final page of a one-time run.
- Reservation retries reuse the original item and OAI identifiers. Tracking rows retain the latest attempt and confirmed results survive worker rollback. Review unconfirmed metadata submissions before resending. No additional database migration is needed for dARK.
- Scheduled dARK staging keeps the same fingerprint across harvester restarts. Changing only the target URL updates the existing ARK once. Previously stored fingerprints may trigger one additional update.
- Successful staging updates the confirmed payload hash. Manual reconciliation now processes the entire selection across pages and requests lifecycle states in batches when Minter supports lightweight responses. Canceling edits discards draft Minter settings.

### Repository Dashboard and record diagnostics

- Admin Web and the React Dashboard show their own build version at the bottom of the sidebar, even when collapsed. This identifies the loaded frontend when it is deployed separately from the Harvester.
- The Dashboard enables usage statistics and dARK reports by default. The dARK report is scoped to the selected repository and shows its configured NAAN or indicates that it is missing. Filter by state, update date or identifier. CSV downloads include all matching rows with the UTF-8 header `oai_identifier,dark`. [Report verification](docs/DASHBOARD_DARK_DOCKER.md)
- Usage statistics now use LRHW 2.0.1. The embedded widget automatically adjusts its height to fit its content.
- History now combines availability and date filters correctly and preserves draft dates when opening or closing the comparison. Historical validation responses can contain string or numeric rule IDs and missing or null record details.
- Validation reports open the first distinct HTTP(S) resource URL in the original harvested XML and list alternatives. XPath selectors follow the stored format and can be overridden in harvester properties or under **Sources → Edit → Main → Storage format** for any source.
- Admin and Dashboard group **Detail** and **Open resource** under **Actions**. A dialog lists alternative URLs. Admin also links to the current OAI-PMH record. Resource previews use the first active record when the identifier is blank and report missing explicit identifiers.

### Docker operations

- Docker builds record the build profile, image tag, module revisions and JAR checksums. Packaging stops if the Harvester contains a different dARK library from the one just built.
- In Docker Dev, Shell and database initialization now mount the same metadata directory as the development Harvester.
- With `SOLR_EXTERNAL_URL` configured, first startup, database initialization and interactive Shell sessions leave local Solr stopped.
- Database password settings preserve the historical defaults when empty. For existing databases, keep the configured credentials in sync with the database accounts. Editing `Docker/.env` alone does not rotate passwords.
- The first Compose project to start owns `Docker/volume`. A different project cannot reset it. Reset preserves modules with unpublished commits, including detached commits with local tags.
- `backup-db` supports scheduled database dumps without stopping services. Dumps and full snapshots refuse to reuse an existing backup folder. Retention only removes expired backups marked for the same checkout and plan. The CLI and wizard report scheduler failures. [Backups and recovery](docs/BACKUP_RESTORE.md) · [Docker upgrade guide](Docker/README.md#docker-upgrade-and-backup-guide)

### Development and documentation

- The [documentation index](docs/DOCUMENTATION_INDEX.md) groups current guides by task. Earlier plans, migration records and verification procedures are preserved in the [archive](docs/archive/README.md).

- Maven, npm and Metadata Tools share the RC6 version. The 13 versioned modules include Entity REST. Solr Cores and both legacy contributions remain pinned. Use the platform commit and all 16 module revisions to reproduce a [candidate build](docs/ONBOARDING.md#build-the-rc6-candidate).
- Dashboard CI type-checks the test suite. Run `npm test -- --coverage` from the Dashboard’s `web/` directory for a V8 coverage report.
- The FCT/RCAAP demo includes importable [validation](validators/fct-rcaap-demo.json) and [transformation](transformers/fct-rcaap-demo.json) profiles with Portuguese walkthroughs for [validation](validators/fct-rcaap-demo.md) and [transformation](transformers/fct-rcaap-demo.md) on harvested AREANDINA records.
- The [metadata export guide](docs/METADATA_EXPORT.md) and [exchange format](docs/METADATA_EXCHANGE_FORMAT.md) cover training recipes, vector publication and label verification. Historical campaigns are documented [separately](https://github.com/LA-Referencia-IOI/a_documentation_semantic/tree/6f3f24f/metadata-exports). Repository skills use installation-neutral examples.

## 5.0.0-rc5

### Upgrading from 5.0.0-rc4

- **Check the database before starting the upgraded harvester.** Run `database_info` from the updated `lareferencia-shell` and apply any pending Flyway migrations with `database_migrate`. The harvester applies the action catalogue defaults when it creates the catalogue. Existing catalogues retain their saved settings. [Database migration](docs/AUTHENTICATION.md)

- **Plan for one full validation per network.** The first validation after the upgrade processes the network's entire active catalog. Historical reports remain available. Networks with rules that depend on the current year also revalidate their catalogs after the year changes. [Upgrade details](docs/VALIDACION_COMPATIBILIDAD.md#efectos-al-actualizar)
- **Existing validation and transformation profiles load without migration.** The engine, shell and v5 API recognize historical rule names, including validators embedded in transformers. An optional shell migration updates class references while preserving dictionary entries, expressions and descriptions. [Profile compatibility](docs/VALIDACION_COMPATIBILIDAD.md)
- **Check rules that depend on how many field values match.** Field expressions now apply the quantifier saved in the profile. For example, with `ALL`, a content rule accepts an absent field, while an XPath rule requires at least one selected occurrence. The bundled Nodo Central profile now requires at least one nonempty title. Administrators can add the **Title — Presence** rule to an installed profile alongside its existing title-length check. [Quantifier behavior and title rule setup](docs/VALIDACION_COMPATIBILIDAD.md)
- **Downgrading after adopting new rule options requires a profile change.** Before switching back to RC4, restore any profile that uses `ReduceRecordsBySizeRule` or `ImportEnrichments` to its earlier configuration and remove the new `processAllOccurrences` property wherever it was saved. Run validation again after switching engines. [Rollback instructions](docs/VALIDACION_COMPATIBILIDAD.md#opciones-de-transformación-y-reversión)
- **Update scripts that call the Python tools by file path.** Install `lareferencia-metadata-tools` from the pinned workspace with Python 3.12 or later and use its command-line entry points. This replaces the Python scripts previously run from the platform and shell directories. The Java `export-metadata` command and its JSON profiles remain in the shell. [Installation and command names](lareferencia-metadata-tools/README.md#installation)

### Githelper

- Workspace checkout preserves local configuration and generated files when Git can carry them across. Git reports the files that prevent checkout.

### Repository dashboard

- Maven and the platform and Docker build scripts now build the React dashboard by default and serve it at `/dashboard/`. The optional `dashboard-react` Maven profile also produces a standalone ZIP. The Angular source remains in `angular/`. The platform lock pins the dashboard revision alongside the harvester modules.
- Users can search the repositories they have access to by name or acronym. Administrators can enable harvest history, validation reports and usage statistics across the English, Spanish and Portuguese interfaces, and assign a statistics provider ID to each repository. The usage widget follows the dashboard's typography. [Dashboard configuration](https://github.com/lareferencia/lareferencia-repository-dashboard/blob/6c385975ed41b008ec59190ead9d4bfc19c6558a/docs/CONFIGURATION.md)
- Harvest history opens with a trend chart. The paginated history and its CSV list the newest harvests first. Users can compare two harvests by date and time, share the comparison by link and open either harvest's diagnostics. A saved pair can be recovered when the original results page is unavailable. A link with three harvests prompts the user to select two.
- Validation reports identify valid and invalid records. Filters apply to the summary, rule pass rates and counts of individual field values across all pages. Users can inspect values by rule and export visible rules, the current records page or rule frequencies as CSV. [Report API](docs/HARVESTER_MANAGEMENT_API_V5.md)
- Historical reports retain their rules and record counts when a validator is edited or replaced. New reports record whether each rule captured field values. For older reports, the dashboard checks for stored values before offering **View occurrences**. **No count** identifies an unavailable occurrence count, and passed and failed record totals remain available. [Historical report behavior](docs/HARVESTER_MANAGEMENT_API_V5.md)

### Validation and transformation

- `ImportEnrichments` adds selected values from a published SQLite edition to XOAI during validation. In Admin, configure the SQLite filename for each network and map source properties to qualified XOAI fields. A mapping can select a producer. The rule matches the catalog ID and original metadata hash, preserves existing values and skips duplicates. Validation continues when the edition is absent and stops at startup if the edition is invalid. Installing, replacing or removing the edition triggers a full validation on the next run. The form includes help in English, Spanish and Portuguese. [Configuration](docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite)
- Field translation and conditional addition now write all applicable changes to the published XML. A value in another field no longer blocks a translation into its destination. Cleanup also removes empty XML field elements. A regular-expression replacement counts an identifier as transformed only when its value changes. [Rule behavior](docs/VALIDACION_COMPATIBILIDAD.md#efectos-al-actualizar)
- Administrators can configure `FieldAddRule` to skip a fixed value already present in the field. Existing profiles continue adding it on each pass. Field-renaming rules can process every occurrence with `processAllOccurrences`. The default limit is 101. The new `ReduceRecordsBySizeRule` removes selected fields only when the XML exceeds a configured size in UTF-8 bytes. Existing `ReduceHeavyRecords` rules keep their original behavior. [Rule options](docs/VALIDACION_COMPATIBILIDAD.md)
- The engine reuses large vocabulary lookups within a validation run and reduces repeated XML searches and writes during normalization, cleanup, renaming, translation and the addition of repository and provenance fields. Existing profiles retain their configured term matching, value order and translation priorities. In benchmarks, removing duplicate values was faster, while removing only invalid values was slower. [Compatibility tests and measurements](docs/VALIDACION_COMPATIBILIDAD.md)
- URL validation has configurable connection and read timeouts. The defaults are 5 seconds to connect and 10 seconds to read. [Timeout settings](docs/VALIDACION_COMPATIBILIDAD.md#efectos-al-actualizar)

### Harvester administration and API

- The Admin labels the dARK identifier minting step **Minting dARK**, with Spanish and Portuguese translations.

- VuFind indexers now default to the `vufind5` profile, including frontend, thesis and both semantic indexers. OpenAIRE sources use their dedicated DataCite and OpenAIRE mapping with that profile. Run a full reindex to apply the profile across existing documents.

- Batch actions return a result for every source, including the reason a source could not run the action. The cancellation confirmation has an accessible name.
- Reloading an admin link with a valid session preserves the destination. Administrators can browse snapshot history, retry loading a report table and view the published XML for a record in its original network. Identifier searches run when the user selects Search or presses Enter.
- The v5 diagnostics API supports both exact OAI identifier matching and substring searches. Historical XML access is scoped to the network that owns the snapshot. The API returns HTTP 403 when a user's role does not permit an administrative operation. The read-only listing fetches only the data it displays. [API behavior and permissions](docs/HARVESTER_MANAGEMENT_API_V5.md)
- Orphaned metadata cleanup records the hashes it scanned, identified as deletion candidates and deleted in the history of the protected snapshots.
- A Solr timeout in the harvester test environment was fixed. An indexing check from the admin interface matched all 3,444 active, valid identifiers in a historical snapshot to the documents in Solr. [Indexing verification](docs/ADMIN_UI_INDEXACION.md)

### OAI-PMH provider

- The protocol and repository integration tests now start reliably when reverse DNS is slow in Docker. The tests still wait for the OAI Solr core to answer a query before indexing sample records.

### Metadata exports and licenses

- The Java shell exports the latest valid snapshot (LGK) by network acronym, with original or processed metadata and an optional valid-only filter. JSON and JSONL use a named profile. Packages retain the catalog ID, OAI identifier, metadata hash and record location for downstream joins. Use `export-mapping-list` to discover the bundled profiles. [Export commands and package contract](docs/METADATA_EXPORT.md)
- XOAI mappings preserve values in unnamed fields. The classification profile includes all title, description and subject variants and exports descriptions under `descriptions`. The license profile uses prefix exclusions for COAR and `info:eu-repo`. Snapshot exports accept an empty SQLite write-ahead log (WAL), including one removed during the check. A WAL with pending data requires a finalized snapshot before export. [Export profiles and snapshot checks](docs/METADATA_EXPORT.md)
- The workspace and platform release ZIP include `lareferencia-metadata-tools`, installable separately with Python 3.12 or later. The release workflow synchronizes its version with the platform using PEP 440. The shell supplies the Java exporter and JSON profiles. Install the Python package to use the processing commands. [Installation and commands](lareferencia-metadata-tools/README.md)
- Use `count-export-licenses` for inventories of distinct rights statements and `run-rights-pipeline` to publish `enrichments.sqlite` from a fresh export or an existing complete package. The v7 taxonomy produces two license facets and a copyright facet. Spanish `Derechos de autor` declarations map to `NOTICE`. Producers can ingest results in batches and retrieve published values by network and catalog ID or OAI identifier. [License extraction](lareferencia-metadata-tools/docs/LICENSE_METADATA_EXTRACTION.md) · [Enrichment package](lareferencia-metadata-tools/docs/METADATA_ENRICHMENT_PACKAGE.md)

### Preparing and calculating embeddings

- `prepare-embedding-metadata` classifies bibliographic text and annotates titles and abstracts with their detected languages. Its default package includes titles, abstracts, raw keywords, affiliations, funders, document types and other descriptions. Use `--combine` for one input per record with a usable title. It places English titles and abstracts first, appends keywords in source order and can use an uncertain description when no abstract is accepted. `--include-provenance` adds export and occurrence references. [Text preparation](lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md)
- `compute-metadata-embeddings` accepts prepared texts and complete Java JSONL exports. Choose GZIP JSONL (the default) or direct SQLite with `--format sqlite`. The JSONL path from a Java export preserves the historical `metadata-embeddings` v1 contract. EmbeddingGemma defaults to 768 dimensions. At 512 or 256 it truncates to the first components and renormalizes in float32. The manifest records the model revision, recipe and dimensions. [Calculator and output formats](lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md#calculate-vectors)
- `enrichments pack-vectors` converts prepared vector packages to SQLite without recomputing them. The SQLite edition stores one float32 vector per network and catalog ID with links to the source package. `enrichments lookup-vector` retrieves a vector by that key. [SQLite vector editions](lareferencia-metadata-tools/docs/METADATA_ENRICHMENT_PACKAGE.md#pack-calculated-embeddings-in-sqlite)

### Indexing precomputed vectors in Solr

- **Semantic Indexing (precomputed)** publishes complete bibliographic documents with vectors from the network’s SQLite edition. In Harvester Admin, enable `SEMANTIC_DB_INDEXING_ACTION` under **Actions**, then run it from the network’s **Run action** menu. New snapshot indexing results use the worker key `semanticDbIndexerWorker`. [Admin steps for AR](docs/SEMANTIC_INDEXING_CHUNKING.md#run-for-ar-from-harvester-admin)
- Place the manifest and SQLite file in `${store.basepath}/<network>/embeddings/`, alongside `enrichments/`. The worker verifies the package and Solr field dimension before deleting existing documents. It matches vectors by network and catalog ID and retains the bibliographic documents that have no vector. After replacing an edition, run the action again to rebuild the network. [Configuration and reindexing](docs/SEMANTIC_INDEXING_CHUNKING.md#precomputed-sqlite-vectors)
- **Remove Semantic Index (precomputed)** adds the manual `SEMANTIC_DB_DELETE_ACTION`. It deletes the selected network’s documents from the same Solr destination as the precomputed indexer and checks that none remain after commit. [Removal from Harvester Admin](docs/SEMANTIC_INDEXING_CHUNKING.md#remove-a-network-from-the-precomputed-index)
- New legacy catalogues place the precomputed actions after their respective semantic indexing and deletion actions. All four start disabled. Existing catalogues retain their saved order, enablement and configuration. [Action catalogue defaults](docs/WORKFLOW_ACTIONS.md)
- Harvester Admin displays the precomputed indexing and removal labels in English, Spanish and Portuguese.
- A local Docker test launched from the Admin indexed all 24 records in an AR sample into VuFind’s `biblio` core on Solr 9.11. A kNN query recovered the same 24 IDs as the 512-dimensional SQLite edition. A separate check rejected a 1024-dimensional destination field before deleting any documents.

## 5.0.0-rc4 — 2026-11-18

### Fixes

- Orphaned metadata cleanup stops before scanning or deleting data if it cannot read a protected catalog or if it loads zero protected references. [Core library PR #23](https://github.com/lareferencia/lareferencia-core-lib/pull/23) · [Platform PR #114](https://github.com/lareferencia/lareferencia-platform/pull/114)
- The OAI-PMH provider's Docker build now copies static assets from the correct directory, `static/`. [Platform PR #112](https://github.com/lareferencia/lareferencia-platform/pull/112)
