# Entity Indexing Architecture (Elasticsearch/OpenSearch)

**Status:** current · **Last verified:** 2026-12-12

This document describes **how entity indexing works today**. It replaces the archived
[`archive/ANALISIS_INDEXACION_MULTITHREAD.md`](archive/ANALISIS_INDEXACION_MULTITHREAD.md), which described the former
buffer → distributor → writers pipeline (removed in commit `1b894e7`, 2025-11-09).

## Overview

- Implementation: `org.lareferencia.core.entity.indexing.elastic.JSONElasticEntityIndexerThreadedImpl` (`lareferencia-entity-lib`)
- Client: `opensearch-rest-high-level-client` 2.5.0 (REST API compatible with Elasticsearch 7.x; the compose stack bundles Elasticsearch 7.12.0)
- Shell entry point: `index-entities` (`EntityIndexingCommands`)
- RDF/VIVO triple-store indexing is provided separately by `EntityIndexerTDB1ThreadedImpl` / `EntityIndexerTDB2ThreadedImpl` (Jena)

## Execution and operator report

The LA Referencia and IBICT Shell profiles use the same threaded adapter. Each task loads an entity and its relations in a read-only transaction. It releases the database connection before sending the serialized JSON in a PUT to the configured index, with the entity UUID as the document ID. A successful response must acknowledge that UUID.

- **HTTP 400** stops admission immediately. The report includes the index, UUID and reason returned by the destination. Writes already in flight can still be confirmed.
- **HTTP 429** retries the same UUID, payload and index. The writer respects a valid `Retry-After` delay or HTTP date. Otherwise it uses exponential backoff with jitter. Exhausting the attempt limit or receiving a delay beyond the available time stops the page and reports the rejection.
- **Timeout after sending** leaves the write **unknown**. The server may already have stored it. Verify the UUID and expected content in the destination before resuming. A proven pre-connection failure can use the retry budget. Other ambiguous transport failures also stop the page.
- A failure preparing the document is recorded separately as **failed before send**. When the wait for outstanding work expires, outstanding HTTP writes are unknown and work that never reached the transport stays pending.

The worker never opens the next page after a terminal error. It keeps successful writes and drains already submitted work for up to the transaction timeout plus 30 seconds. The Shell prints the failed page and signals command failure to scripts. Its JSON report retains the historical sent counter. The `elasticReport` section contains the current page, provenance, last completed page in this run, total confirmed writes and final page counts. Each issue includes the entity UUID, destination index when known, outcome and reason. A write retried successfully counts once.

For example, page 7 may end with 100 selected, 83 confirmed, 1 rejected and 16 pending. In that case page 6 was the last completed page if processed in the same run. Correct the reported mapping or data error before resuming. Page numbers refer to the current ordered database selection and can shift if the source changes.

## Configuration (all properties verified in code)

| Property | Default | Purpose |
|---|---|---|
| `elastic.host` | `localhost` | Endpoint host |
| `elastic.port` | `9200` | Endpoint port |
| `elastic.username` / `elastic.password` | `admin` / `admin` | Credentials (if `elastic.authenticate`) |
| `elastic.useSSL` | `false` | HTTPS |
| `elastic.authenticate` | `false` | Enable credentials |
| `elastic.indexer.max.retries` | `10` | Maximum total attempts per document, including the first; minimum 1 |
| `elastic.indexer.circuit.breaker.max.failures` | `10` | Failures before the breaker opens (fail-fast) |
| `elastic.indexer.circuit.breaker.reset.timeout.ms` | `60000` | Half-open reset window |
| `elastic.indexer.transaction.timeout.seconds` | `60` | Read transaction timeout. Adding 30 seconds gives the retry and drain time budgets. |
| `elastic.indexer.max.concurrent.tasks` | `0` (auto) | Maximum admitted tasks (0 = `threads * 2`) |

Threading and buffering are **automatic** — there are no `writer.threads` or `buffer.size` properties
(an earlier design proposed them and a dead-letter queue; that design was never implemented, see
`archive/ANALISIS_INDEXACION_MULTITHREAD.md`).

Status reporting is emitted in logs as `=== INDEXING STATUS REPORT ===` blocks (no buffer/DLQ metrics).

## Operational Notes

- The Solr-based entity indexer (`EntityIndexerSolrImpl`) is disabled (`.java.disabled`) since the
  Spring Data Solr removal; see `lareferencia-entity-lib/src/main/java/org/lareferencia/core/entity/indexing/solr/README_SOLR_MIGRATION.md`.
- Indexers are exposed as `IEntityIndexer` beans (e.g. `entityIndexerElastic`, prototype scope) and can
  be listed with the shell command `list-indexers`.
- Soft-deleted entities are excluded from indexing; use `remove_deleted_entities_from_index` for cleanup —
  see [`ENTITY_DELETED_INDEXING.md`](ENTITY_DELETED_INDEXING.md).