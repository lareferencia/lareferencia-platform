# Changelog

## Unreleased

### Development builds

- Admin Web and the React Dashboard show their own build version at the bottom of the sidebar, even when collapsed. This identifies the loaded frontend when it is deployed separately from the Harvester.
- Builds on `codex/rc6-pre` now use `5.0.0-rc6-SNAPSHOT` for Maven and npm and `5.0.0rc6.dev0` for Metadata Tools. Entity REST joins the coordinated branches. `VERSION` stays at `5.0.0-rc5` until release preparation. Use the platform commit and module lock to identify an exact [development build](docs/ONBOARDING.md#build-the-rc6-snapshot).
- Scripts that launch a versioned JAR under `target/` should use the stable module launchers `harvester.jar`, `lareferencia-shell.jar`, `entity-rest.jar` or `oai-pmh.jar`. The version change alone requires no database or Solr migration.

### Docker operations

- Docker builds record the build profile, image tag, module revisions and JAR checksums. Packaging stops if the Harvester contains a different dARK library from the one just built.
- In Docker Dev, Shell and database initialization now mount the same metadata directory as the development Harvester.
- Solr, VuFind's MariaDB and Elasticsearch now bind to `127.0.0.1` by default. Check `LR_IP_INFRA` if other hosts need access. With `SOLR_EXTERNAL_URL` set, first startup, database initialization and interactive Shell sessions leave local Solr stopped.
- Database password settings preserve the historical defaults when empty. For existing databases, keep the configured credentials in sync with the database accounts. Editing `Docker/.env` alone does not rotate passwords.
- The first Compose project to start owns `Docker/volume`. A different project cannot reset it. Reset preserves modules with unpublished commits, including detached commits with local tags.
- `backup-db` supports scheduled database dumps without stopping services. Dumps and full snapshots refuse to reuse an existing backup folder. Retention only removes expired backups marked for the same checkout and plan. The CLI and wizard report scheduler failures. [Backups and recovery](docs/BACKUP_RESTORE.md) · [Docker upgrade guide](Docker/README.md#docker-upgrade-and-backup-guide)

### Documentation

- The platform and module guides now describe reusable export, cleanup and validation procedures. Historical export campaigns are indexed in the [semantic documentation repository](https://github.com/LA-Referencia-IOI/a_documentation_semantic/tree/6f3f24f/metadata-exports). The FCT demo, operational incident report and RC6 QA archives are maintained separately. Dashboard gateway tests retain their reference CSV files.
- Repository skills use installation-neutral examples. Deployment-specific server paths, edition names and compatibility aliases are documented in the local operations skills.

### Migration

- **Shell scripts using `clean-orphan-metadata`** must now pass `--networkId <id>`. Look up the network ID before replacing `--snapshotId` or positional arguments. The command previews changes by default. Only `--dryRun false` deletes a bounded batch. [Cleanup guide](docs/METADATA_CLEANUP.md)
- **Required before starting the updated harvester or other applications using the new core.** Run `database_info` and then `database_migrate` with the updated LA Referencia shell. Flyway migration `5.0.0.18` adds `network.resource_link_xpaths` and moves the two earlier RC6 XPath overrides out of the source attributes, preserving the other profile fields. Sources without overrides inherit the installation or platform defaults. Verify with `database_info` that the migration succeeded before restarting the applications.

### Features

- The optional [VuFind 5 LR indexing profile](docs/VUFIND5LR.md) maps predicted and enriched XOAI qualifiers to dedicated Solr fields and keeps them out of topic and allfields. FORD area and field probability and advantage support numeric range filters. Configure `pfloat` and `*_f` on the target core before enabling vufind5lr. The default vufind5 profile retains its existing output.

- `export-metadata --since-export` compares the current LGK with a compatible previous export. It writes new and updated records and keeps the current population and removals in `inventory.sqlite` for the next run. [Incremental export guide](docs/METADATA_EXPORT.md#exportar-cambios-desde-un-paquete-anterior)

- XOAI export mappings accept lists of value selectors in document order. The publications, bibliographic, classification and licenses profiles now include direct and nested values. The Python readers accept the previous and current profile versions.

- ImportEnrichments matches SQLite enrichments by catalog ID, so they still apply when the harvested metadata changes. The Admin uses the shared **Test this rule** panel for previews. The reference network supplies SQLite mapping suggestions.

- The SQLite semantic indexer supports scalar-quantized Solr vector fields. Set `indexing.embeddings.solr-field-class=solr.ScalarQuantizedDenseVectorField` to match the core schema. The default is `solr.DenseVectorField`. The indexer sends FLOAT32 vectors from the SQLite package, and Solr applies the quantization configured in its schema.

- Validation reports open the first distinct HTTP(S) resource URL in the original harvested XML and list alternatives. XPath selectors follow the stored format and can be overridden in harvester properties or under **Sources → Edit → Main → Storage format** for any source.

- Validation and transformation rules open in a full-width editor. **Test this rule** opens the preview beside the configuration on wide screens and switches views on smaller screens. A loaded sample shows its repository, snapshot, OAI-PMH identifier and XML version. Switching views keeps the draft, sample and latest preview together.
- Rule editors show vocabulary values in numbered, spaced rows with a single visible list heading. Mappings use expandable summaries with field-level validation. Lists with more than ten entries support filtering and pagination. Edits apply to the original entry and new entries open for editing.
- Closing a rule with unsaved changes, including with Escape, offers **Keep editing** or **Close without saving**. Closing keeps the draft available while the profile remains open. The workspace, list controls and confirmation are available in Spanish, English and Portuguese.

- `ImportEnrichments` stores one entry per output field in `fields`. The rule’s JSON Schema selects the row template and the SQLite suggestion source. The Admin generates inputs and validation from that schema. Each row selects a producer, a source field, a property and an optional XOAI destination. An optional numeric condition on that same occurrence controls when to add the value. For example, the FORD predicted area can require `probability ≥ 0.70` while the parent area is copied whenever present.
- The Admin can preview a draft against a harvested record from a reference network. For conditional fields, the preview shows the observed value, threshold and outcome. Each network uses its own SQLite file at runtime.
- **Upgrade:** Replace `mappings` or `groups` in saved and exported `ImportEnrichments` rules with `fields` and an explicit producer per row. Import, save and preview reject obsolete keys, including empty ones. When an installed profile contains them, validation identifies the profile and rule and stops before reading any records. Cross-field comparisons and groups that publish several fields together require an operator decision. [Configuration and migration](docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite)

- Section headings in validator and transformer rule forms now use 14 px semibold text, including headings in nested mappings and conditions.

- **Remove XML elements · XPath** removes selected XML elements with their descendants. The rule editor previews the selected XML blocks and shows their removal in the diff. Existing XPath value rules keep their leaf selection behavior.

- The published dARK ARK transformation rule supports a configurable XOAI destination and defaults to `dc.identifier.dark`. The destination field is documented in Spanish, English and Portuguese. dARK includes an importable transformer profile.

- The validation and transformation rule pickers display searchable configuration guidance and worked examples from each rule’s annotations in Spanish, English and European Portuguese across 13 validators and 26 transformers.

- The FCT/RCAAP demo includes importable [validation](validators/fct-rcaap-demo.json) and [transformation](transformers/fct-rcaap-demo.json) profiles with Portuguese walkthroughs for [validation](validators/fct-rcaap-demo.md) and [transformation](transformers/fct-rcaap-demo.md) on harvested AREANDINA records.

- In validator previews, **How it was evaluated** shows the values and match count for each XOAI comparison, grouped under the boolean operators that determined the verdict. The additional detail is collected only for the preview.

- Both rule editors use the capabilities and localized catalog guidance published by the core. Annotated extensions can expose XPath occurrence selection, applicability testing and per-value results without registering rule IDs in the admin application. A test-only title-prefix validator checks discovery, localized guidance and validation of an unsaved draft.

- Transformation previews show the ordered values of each changed field before and after the rule, including duplicate and empty occurrences. Identifier changes also show the old and new OAI-PMH identifiers. **View differences** opens a single-column XML diff with additions (+), removals (−) and up to three lines of context on each side. The comparison ignores serialization formatting and preserves whitespace inside values. The diff and both full XML documents start collapsed. The panel is available in Spanish, English and Portuguese.

- dARK reconciliation requests lifecycle states in batches and skips fetching metadata when Minter supports the lightweight view.

- Both rule editors now offer a searchable catalog in Spanish, English and Portuguese. Administrators can filter by task and read each rule’s purpose, usage example and parameters before adding it or changing a draft’s type.

- Six new rules select occurrences with XPath. The three validators check value length, regular-expression format and membership in a controlled vocabulary. The three transformers remove duplicate values, remove empty occurrences and keep the first selected value in document order. Existing XOAI rules remain available. Profiles and exports using the former V5 names for the length, regex, duplicate and empty rules still load.

- Entering a valid XOAI field updates the editable XPath as you type. Both editors show the match count and sample values on the original or published XML before saving. The optional custom XPath prefixes section opens automatically for rules with configured prefixes. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md#selectores-de-ocurrencias-xpath)

- Validation profiles can use XPath 1.0 to check a boolean condition or count selected XML nodes. The editor lets administrators choose what must match and which records the rule applies to, with a corresponding XOAI example. For a rule requiring an author or editor for books, administrators can test the book condition alone on the loaded XML before writing the author or editor check or saving the draft. Testing the full draft on original or published XML shows the condition result and, for node selections, the expected count, actual count and sample values. Both the harvester admin and the repository dashboard show skipped rules as **Not applicable**. These rules contribute to neither the pass nor the failure count. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md#regla-de-validación-xpath)

- Both rule editors can copy a rule from the icon beside Edit or from the open rule. Administrators can also select individual rows or all rules and copy them to another profile of the same type. The dialog flags unsaved edits and includes them in the copies. Each copy gets its own ID, so editing it leaves the source rule and its draft intact. Copied transformations are appended in the order shown in the source list.

- Administrators can delete selected rules together in either editor. The confirmation lists the affected rules, including new drafts. Canceling keeps the selection, and deleting it preserves edits to other rules. The copy and delete dialogs are available in Spanish, English and Portuguese.

- The management API creates rule copies and deletes selected rules in a single transaction per operation. An invalid draft or a rule ID outside the selected profile rejects the entire batch. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md)

- The **Test this rule** panel in both rule editors guides administrators through two steps. First, choose a repository and harvest, select the first active record or search by exact OAI-PMH identifier, and load its original or published XML. Then use **Validate this XML** to see the draft rule’s result and occurrences, or **Transform this XML** to compare the input and output. Sample-loading errors, rule failures and validation diagnostics follow the selected Spanish, English or Portuguese language.

- The dARK admin can evaluate the latest completed harvest for a network with a temporary L1 mapping. The evaluation reports failure reasons and optional field coverage across all active records, including records without an ARK. It runs in the background without reserving ARKs or saving the mapping. The harvester keeps the ten most recent evaluations in memory. [Management API](docs/HARVESTER_MANAGEMENT_API_V5.md)

- The dARK admin can select an imported L1 transformer. Preview and staging use the same profile and the distribution includes a base template for records whose only bibliographic field is a title.

### Fixes

- OAI-PMH now includes the entire UTC day for date-only `until` values and preserves second-level bounds across pages. Invalid ranges return `badArgument`. Malformed tokens and unavailable pages return `badResumptionToken`. Existing token formats remain readable.

- OAI-PMH now advertises `transient` deletions. Standard incremental XOAI indexing replaces previously public records that are withdrawn, invalid or filtered out with dated headers without metadata. Full rebuilds and explicit unindexing clear those headers. Active records still use source dates, so incremental harvests can miss reactivations. No Solr schema or configuration changes are required. [Deletion behavior and limits](docs/INDEXING_RESULTS.md#bajas-temporales-de-oai-pmh)

- Solr now rebuilds a network automatically when the same indexer did not publish the parent snapshot successfully or its last attempt on the current snapshot failed. This recovers skipped updates and deletions independently for Frontend and OAI-PMH. Full rebuilds skip deleted and invalid rows without reading XML. Fingerprint deletes use the same catalog hash as inserts.

- XOAI keeps the original `xoaiDeleteWorker` type so installations retain their saved PostgreSQL settings, including `pageSize`. No database reset or migration is required. Standard and semantic indexers in delete-only mode now share the Solr unindexer's commit and verification logic even when there is no paginator. A failed commit or documents remaining for the network cause the operation to fail.
- The bundled XOAI, RCAAP and thesis action profiles now map deletion workers to their publishers. Older custom XML without `indexerUrls` still works and logs a warning. Run a full index after unindexing before resuming incremental updates, or [configure the publisher map](docs/INDEXING_RESULTS.md#desindexar-una-red).

- Unindexing invalidates the affected Solr results before deletion and verifies the commit. The semantic API delete action now uses `semantic.solr.url` when configured and falls back to Frontend otherwise. Review shared cores before removing a network. No new database migration is required. [Recovery and configuration](docs/INDEXING_RESULTS.md)

- Snapshot cleanup, Admin preview and orphan XML cleanup in Shell and Harvester share one retention policy per network. They protect the last valid and last harvested snapshots. The Dashboard retains aggregate history for retired valid snapshots. Run snapshot cleanup before XML cleanup. Read failures stop the operation and cancellation stops subsequent deletions. [Retention and safeguards](docs/METADATA_CLEANUP.md)
- Entity indexing in LA Referencia and IBICT stops at the first HTTP 400, retries HTTP 429 within the configured budget and flags unacknowledged writes as unknown. The Shell report identifies affected UUIDs and the last completed page. [Operator guide](docs/ENTITY_INDEXING_ARCHITECTURE.md#execution-and-operator-report)

- The Shell’s `index-entities` command honors the provenance filter across all entity types when the type is omitted. Concurrent indexing of records that share a related entity now reads its complete field values.
- The metadata store publishes each new gzip file atomically. Concurrent saves of the same XML preserve deduplication. Existing files are still reused by hash.
- OAI harvesting preserves supplementary Unicode characters, including when a character spans input buffers. Debug logging uses the same XML filter as normal harvesting. XOAI field readers and transformation rules preserve values split between text and CDATA. Bitstream extraction retains the numeric source SID.
- Incremental bibliographic and semantic Solr indexing removes records that cease to match the configured content filter. The API-based semantic indexer sends each successfully processed page once and reports empty records separately from successful embeddings. Embedding batches with a missing vector or an unexpected vector dimension are rejected.
- Field-expression validation preserves the absent-field behavior of stored rules and reports an invalid regular expression when a matching field is evaluated. Year validation reports an invalid year when the configured expression captures a number too large to parse.
- Metadata Tools can merge sealed SQLite editions on filesystems that update access times during reads. The merge still checks the source digest and detects changes to the underlying file.
- The OAI harvester applies the configured per-batch attempt limit to HTTP 503 responses. It honors Retry-After in seconds or HTTP-date format, falls back to the configured backoff when the header is unusable, and wakes up when the operator cancels.
- OAI-PMH ListIdentifiers reads only the Solr fields needed for headers and set memberships, reducing the data transferred for each page.
- Full-text extraction, downloads and bitstream cleanup traverse each network by record identifier and checksum. Later files are processed even when earlier files stay eligible or change status during a run.
- The Admin lists and network profile selectors can reach validators and transformers beyond the first 200. Dashboard history honors the availability filter with date ranges.
- Entity indexing's oldest-date filter skips unparseable dates and returns an empty result if none are valid.

- Full Solr rebuilds check the validation database and read its first page before deleting a network’s indexed documents. A later read failure marks the run as failed. After repairing the source, run a full rebuild to replace a partial index.

- XXHash64 encodes metadata and fingerprints as UTF-8 regardless of the JVM locale. Stored hashes are preserved. Reharvesting unchanged metadata previously hashed with a different encoding can produce a new hash.

- The shell’s common metadata export v1.2 reads direct and nested XOAI values, including landing-page identifiers and dates. It also retains repository URLs and preserves file links within their original bundles.

- Both the Dashboard and Admin diagnostics group Detail and Open resource under Actions. The Admin record detail also retains its separate Open OAI-PMH link. Alternative resource URLs open in a dedicated dialog in both the record list and detail, with room for complete addresses on narrow screens.

- The resource link preview uses the first active record when the optional OAI-PMH identifier is blank and reports when an explicit identifier cannot be found.

- The dARK harvester resumes deferred reservations from their recorded snapshot on startup and after the retry deadline, including the final page of a one-time stage run.

- The dARK harvester defers reservation batches when Minter explicitly reports a retryable authority or NAAN lookup failure before allocating ARKs. It keeps the original item IDs for deferred batches and for recovery after a lost response.

- Field-expression validation now checks the full boolean expression and every regular expression when previewing or saving a draft. The editor identifies the offending fragment and its position in Spanish, English and Portuguese.

- Validator previews show one record verdict. For field-content rules, the panel explains whether the selected quantifier permits an absent field and lists the evaluated values with their individual results and valid count. The evaluated XML opens on demand.

- Swagger UI can load the Harvester v5 OpenAPI specification again. The condition preview documents its required inputs and the JSON response that indicates whether a rule applies to the selected record. In Docker development, Swagger’s **Try it out** uses the gateway’s published port.

- Scheduled dARK staging keeps the same fingerprint across harvester restarts. Changing only the target URL updates the existing ARK once. Previously stored fingerprints may trigger one additional update.

- The harvester admin uses consistent Spanish, English and Portuguese labels for ARK management, collection evaluation and dARK settings, including status and error messages.

- The built-in dARK mapping lets the harvester preview and submit records with a title even when authors or a publication year are missing.

- The Harvester API reports when a transformer is selected for dARK L1 and protects it from deletion while it is in use.

- dARK saves the last reservation or metadata attempt on the existing tracking row. Confirmed results survive a worker rollback. Interrupted reservations reuse the OAI identifier, and an unconfirmed metadata submission requires review before resending. This change requires no database migration.

- dARK advances the confirmed payload hash after successful staging, reconciles every selected ARK across pages, and discards unsaved minter settings when the administrator cancels editing.

- Scheduled dARK staging retries a signed batch explicitly refused before reservation and defers it during a prolonged authority outage. The same OAI identifiers are used when staging resumes.

- Githelper allows local configuration and generated files during workspace checkout when Git can preserve them. Git reports any files that block the change, and tag and lock checkouts protect ignored files from being overwritten.

### Metadata export

- `enrichments merge` combines published SQLite editions for the same network, snapshot and variant. It preserves results and provenance by producer so one `ImportEnrichments` rule can use fields from multiple producers. [Edition format](lareferencia-metadata-tools/docs/METADATA_ENRICHMENT_PACKAGE.md)

- Metadata Tools can prepare classification datasets for the six first-level FORD areas and for ODS 1–17 when the input supplies those labels. Second-level FORD remains the default. Prediction inherits the training label profile when using `--recipe-from`, and vector exports retain the reference labels.

- FORD annotation profile 1.1 maps 29 reviewed branches of the Peruvian FORD vocabulary to second-level BECyT labels. Original subjects and occurrence provenance are retained, and equivalent codes produce one label. [FORD annotation guide](lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md)
- XOAI grouped projections accept `authority` and `confidence` before the first `value` and omit groups that contain only those auxiliary fields.
- `prepare-classification-dataset` creates one plain or EmbeddingGemma classification text per annotated record. Prediction retains available FORD labels and can reuse the training text recipe.
- `compute-metadata-embeddings` accepts classification datasets and carries their reference labels into JSONL and SQLite vector packages.
- XOAI mappings support record selection by value prefix. The FORD profile exports all titles, descriptions and subjects of matching records.
- Metadata tools adds selectable annotation profiles. FORD annotations preserve original subjects and extract deduplicated second-level BECyT codes with occurrence provenance; existing bibliographic and combined preparation retain their behavior.

### Repository dashboard

- Usage statistics now use LRHW 2.0.1. The embedded widget automatically adjusts its height to fit its content.

- The dARK dashboard CSV now uses the consumer format with the UTF-8 header `oai_identifier,dark`, comma-separated values and all matching rows.

- The dashboard ships with dARK identifiers and usage statistics enabled. The dARK report limits results to the selected repository and displays its configured NAAN, or a message when it is missing. Users can filter by state, update date or identifier and download all matching rows as CSV from the filter panel. [Docker verification](docs/DASHBOARD_DARK_DOCKER.md)

- Opening or closing the harvest comparison preserves dates entered in the history filter until the user applies or resets them.
- The dashboard's TypeScript record type matches historical validation responses. Rule IDs can be strings or numbers, and metadata, outcomes and occurrence fields can be absent or null.
- The production build now type-checks the dashboard tests in CI. The history tests cover applying draft dates, resetting them and retrying a failed read. [Review and verification](https://github.com/lareferencia/lareferencia-repository-dashboard/blob/ea9bcbfca418442f37172709201096411d2c6e41/docs/CODE_REVIEW.md#rc6-follow-up)
- Dashboard developers can generate a V8 test coverage report by running `npm test -- --coverage` from the web frontend directory.

### Development and documentation

- The platform registers `codex/rc6-pre` as a coordinated branch set for the eight modules with development branches.

- Updated the metadata export and enrichment guides and repository skills to cover FORD classification, reusable training recipes, vector publication in JSONL and SQLite, and per-record label verification. [Metadata export guide](docs/METADATA_EXPORT.md) · [Metadata exchange format](docs/METADATA_EXCHANGE_FORMAT.md)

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
