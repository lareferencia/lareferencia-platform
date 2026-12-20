---
name: lareferencia-metadata-enrichment
description: Explain and operate LA Referencia metadata enrichment pipelines and implement producers that feed the shared SQLite package. Use for per-item fields, incremental ingestion, publication, provenance and lookup. Use for ImportEnrichments, catalog_id, RC7 structured occurrences, Admin previews and XOAI validation.
---

# LA Referencia metadata enrichment

## Locate the maintained implementation

From the platform root, install the module pinned in `workspace.lock`
with `python -m pip install ./lareferencia-metadata-tools` in a Python 3.12+
virtual environment. Run its console commands from that environment. Read its
`docs/METADATA_ENRICHMENT_PACKAGE.md` for the installed contract.

The metadata tools module owns the pipeline, rights normalizer, SQLite writer, tests and documentation. The shell owns Java exports and extraction profiles. The platform owns its coordinated lock and general metadata exchange contract. For coordinated code changes use `lareferencia-features`. Before launching a job, resolve the configured Java shell directory and the installed Python environment.

## Explain or operate the pipeline

The rights workflow is original LGK XML → Java export → distinct eligible literals → v7 dictionary → fields per exported item → working SQLite → published edition. The normalizer interprets each eligible literal once. The producer rejoins that dictionary to each item. Source selection, filters, input hashes and denominators come from the actual export and manifest.

Set NETWORK to the source acronym. Use SHELL_DIR for a fresh export or EXPORT_DIR for an existing complete package.

```sh
run-rights-pipeline --network "$NETWORK" --shell-dir "$SHELL_DIR"
run-rights-pipeline --network "$NETWORK" --export-dir "$EXPORT_DIR"
```

The pipeline selects one network per run and defaults to `/srv/metadata-enrichments/<network>/run-<uuid>/`. It resolves the JAR and the installed licenses profile from the sibling shell checkout when available. It accepts exports from licenses 1.1 and 1.2. Use `--shell-dir` or `LR_SHELL_DIR` to select a configured installation. Use the run's reported edition and export paths. For a detached job, invoke the command by its absolute path in the virtual environment.

A successful edition contains `enrichments.sqlite` and `manifest.json`. The run also retains `dictionary-v7.jsonl`, the working database and logs. The manifest records snapshot, variant, producer, source references, code and input hashes. Use it to distinguish taxonomy v7, rights facet schema 4 and package format 1.

For rights, L1 is a deduplicated overview, L2 adds known instrument details, and Copyright has its own `dc.rights.copyright` field. Institutional terms share `INSTITUTIONAL` in L1 and identify the institution in L2. For inventory analysis and the two item denominators, use `lareferencia-license-export`.

## Implement another producer

Read [the producer integration guide](references/producers.md). Reuse the generic writer through Python or v2 JSONL ingestion. Keep domain decisions in the producer. Define target fields, occurrence semantics and a stable producer ID; the ID owns the complete set of fields contributed to an item. Preserve item identity and the actual input metadata hash.

The rights, FORD and ODS producers use this interface. The embedding calculator publishes its vector edition as `embeddings.sqlite`, with reference labels where available. Use `lareferencia-metadata-export` for preparation, `enrichments pack-vectors` for JSONL conversion and `enrichments lookup-vector` for per-item inspection.

The `ford` producer is maintained in [lareferencia-metadata-classification](https://github.com/LA-Referencia-IOI/lareferencia-metadata-classification). Follow its `lareferencia-ford-classify` skill for direct inference and conversion of saved predictions. It verifies the original export manifest and index by SHA-256 and uses the original OAI identifier and metadata hash from `records.sqlite`. The output contains `dc.subject.ford_field`, `dc.subject.ford_parent_area` and `dc.subject.ford_predicted_area`. Field and predicted-area occurrences carry scalar `probability` and `advantage` attributes. The parent area is derived from the field code. Use the same repository’s `lareferencia-ods-classify` skill for multilabel ODS inference. Each `dc.subject.ods` occurrence carries its code and score.

## Query and verify results

```sh
enrichments lookup /path/to/edition/enrichments.sqlite --catalog-id ITEM_ID
enrichments lookup /path/to/edition/enrichments.sqlite --identifier OAI_IDENTIFIER
python -m unittest discover -s tests -p 'test_*.py'
```

Lookup returns identity, input hash and results grouped by producer, with execution and source references. Use `(network, catalogId)` for catalog remapping. Ambiguous OAI identifiers fail. The source reference identifies the exported line; full model/configuration provenance is resolved through the execution in the manifest.

For a new producer, verify duplicate input, correction, empty result, interrupted batch, conflicting input hash, coexistence with another producer and lookup of a published edition. The writer compares complete occurrence content; producers that require unique facet values must deduplicate by normalized value before writing.

Install the published original-variant edition in the network's `enrichments/` directory. Keep `files[].path` in the manifest aligned with the installed SQLite filename. Verify the input scope and checksum before installation.

To apply the edition to XOAI, configure `ImportEnrichments` in the validation profile with the installed filename, producer and field mappings. Use one mapping per producer, source and destination. Each accepted occurrence carries all its scalar properties into XOAI. See the platform guide `docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite` for field mappings and incremental validation.

## Consume a published edition

For Admin configuration, combined editions, catalog identity and single-occurrence filters, follow [ImportEnrichments](references/import-enrichments.md). Use the destination contract in the platform’s `docs/VUFIND5LR.md` for FORD, ODS and rights. Use `lareferencia-vufind-indexing` to follow a missing value beyond published XOAI and `lareferencia-vufind` for display.
