# LA Referencia documentation

## Start here

| Task | Guide |
|---|---|
| Evaluate RC6 or upgrade from RC5 | [Changes and migration checklist](../CHANGELOG.md#upgrading-from-500-rc5) |
| Install a release or reproduce a development build | [Installation and build](ONBOARDING.md) · [Githelper and module locks](../githelper.md) |
| Run with Docker | [Deployment](../Docker/README.md) · [Development environment](DOCKER_DEV.md) |
| Understand the platform | [Architecture](ARCHITECTURE.md) · [Glossary](GLOSSARY.md) · [Overview in Spanish](DESCRIPCION_PLATAFORMA_WEB.md) |

The parent POM identifies the build version. During RC6 development, `VERSION` still
identifies RC5. Use the platform commit and `workspace.lock` to reproduce a build.
Module links work in a complete workspace or release ZIP.

## Configure and operate

- **Configuration** — [Configuration directory](CONFIG_DIRECTORY.md) · [Properties by file](CONFIGURATION_PROPERTIES.md)
- **Access** — [Authentication and permissions](AUTHENTICATION.md) · [Management API v5](HARVESTER_MANAGEMENT_API_V5.md) · [Dashboard settings](../lareferencia-repository-dashboard/docs/CONFIGURATION.md)
- **Jobs** — [Workflow actions](WORKFLOW_ACTIONS.md) · [TaskManager operations](TASKMANAGER_OPERATIONS_GUIDE.md) · [Workflow engines](FLOWABLE_REFACTORING_STRATEGY.md)
- **Storage** — [Storage reference](ALMACENAMIENTO_REFERENCIA_RAPIDA.md) · [Snapshot retention and cleanup](METADATA_CLEANUP.md) · [Backup and recovery](BACKUP_RESTORE.md)
- **Identifiers** — [dARK integration](../lareferencia-dark-lib/README.md) · [Import legacy ARKs](DARK_LEGACY_ARK_IMPORT.md)

## Validate, enrich and publish metadata

- **Rules** — [Profile compatibility and SQLite enrichments](VALIDACION_COMPATIBILIDAD.md) · [Vocabulary validation](SINGLE_ACCEPTED_VOCABULARY_VALIDATOR.md)
- **Exports** — [Full and incremental exports](METADATA_EXPORT.md) · [Exchange format](METADATA_EXCHANGE_FORMAT.md)
- **Metadata Tools** — [Classification and embeddings](../lareferencia-metadata-tools/docs/EMBEDDING_METADATA.md) · [License extraction](../lareferencia-metadata-tools/docs/LICENSE_METADATA_EXTRACTION.md) · [SQLite editions](../lareferencia-metadata-tools/docs/METADATA_ENRICHMENT_PACKAGE.md)
- **Solr** — [Index status, recovery and OAI deletions](INDEXING_RESULTS.md) · [Semantic indexing](SEMANTIC_INDEXING_CHUNKING.md) · [VuFind 5 LR fields](VUFIND5LR.md)
- **Entities** — [Indexer configuration](INDEXING-CONFIGURATION.md) · [Execution and error handling](ENTITY_INDEXING_ARCHITECTURE.md) · [Deleted entities](ENTITY_DELETED_INDEXING.md)

## Develop and test

- [Pending improvements (in Spanish)](MEJORAS.md)
- [Package conventions](REFACTORING_PACKAGE_STRUCTURE.md) · [Incremental processing](ISSUE_INCREMENTAL_RECORD_PROCESSING.md)
- [Build and test commands](ONBOARDING.md#testing) · [Dashboard fixtures](../testing/dashboard-validation/README.md) · [Incremental OAI harness](../testing/oai-incremental/README.md)
- [OAI integration](../lareferencia-oai-pmh/docs/architecture/0001-platform-alignment.md) · [Protocol compatibility](../lareferencia-oai-pmh/docs/testing/oai-compatibility-contract.md)

<details>
<summary>Component manuals</summary>

| README | Highlight |
|---|---|
| [`lareferencia-core-lib`](../lareferencia-core-lib/README.md) | Package table including export, incremental behavior, config/workflow links |
| [`lareferencia-core-lib/src/test`](../lareferencia-core-lib/src/test/README.md) | Test suite report (snapshot disclaimer; no AssertJ/JaCoCo) |
| [`lareferencia-lrharvester-app`](../lareferencia-lrharvester-app/README.md) | Admin at `/admin/`, Dashboard at `/dashboard/`, API v5 and local identity |
| [`lareferencia-lrharvester-admin-web`](../lareferencia-lrharvester-admin-web/README.md) | React SPA build/development, session and CSRF behavior |
| [`lareferencia-entity-lib`](../lareferencia-entity-lib/README.md) | `deleted` flag, dirty-entity merge, indexer model links |
| [`lareferencia-entity-rest`](../lareferencia-entity-rest/README.md) | Transition state: only `GET /search/entity/{type}` active |
| [`lareferencia-repository-dashboard`](../lareferencia-repository-dashboard/README.md) | React Dashboard build, local session and read-only API v5 |
| [`lareferencia-metadata-tools`](../lareferencia-metadata-tools/README.md) | Python 3.12+ installation, rights and enrichment commands, embedding preparation and inference |
| [`lareferencia-shell`](../lareferencia-shell/README.md) | Command reference and initial local administrator bootstrap |
| [`lareferencia-indexing-filters-lib`](../lareferencia-indexing-filters-lib/README.md) | FieldOccurrenceFilter strategies |
| [`lareferencia-oai-pmh`](../lareferencia-oai-pmh/README.md) | Parent inheritance, independent provider builds, runtime and Docker context |
| [`lareferencia-dark-lib`](../lareferencia-dark-lib/README.md) | dARK client and inherited platform version |
| [`lareferencia-oclc-harvester`](../lareferencia-oclc-harvester/README.md) | OAI harvesting library and inherited platform version |
| [`lareferencia-shell-entity-plugin`](../lareferencia-shell-entity-plugin/README.md) | Entity commands contributed to Shell profiles |
| [`lareferencia-solr-cores`](../lareferencia-solr-cores/README.md) | Historical configsets; current runtime sources are documented in Docker/README.md |

</details>

[CloudFormation infrastructure](https://github.com/LA-Referencia-IOI/larefererencia-infra-cloudformation) covers deployment and monitoring on AWS.

## Historical records

The [documentation archive](archive/README.md) contains previous release reports,
design proposals, migration plans and verification evidence. Use the guides above
for current deployments. Keep executable tests and fixtures with the code they exercise.
