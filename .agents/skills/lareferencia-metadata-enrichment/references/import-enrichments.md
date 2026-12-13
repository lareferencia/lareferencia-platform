# ImportEnrichments in RC6

Check the installed version against `docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite` and the Core Lib classes `ImportEnrichments` and `EnrichmentEdition`. Inspect the active primary and secondary profiles.

## Identity and installation

1. Locate the original-variant edition for the network and verify the manifest, scope, filename and SHA-256. Install under `{store.basepath}/{NETWORK}/enrichments/`. Resolve actual names from the profile. A combined package and separate per-producer files need different rule configurations.
2. Use the original OAI identifier to find a harvested record. Read its catalog ID from that record and compare the two CLI lookups against the same edition. The rule passes `record.getId()` to the SQLite query on `catalog_id` alone. Do not reconstruct it from the OAI string or substitute the Solr ID. The input hash provides provenance. A changed hash does not prevent a match, so check freshness separately.
3. A missing file logs a warning and processing continues. An invalid file fails initialization. Adding, replacing or removing the edition invalidates incremental reuse on the next validation. Recheck published XOAI before indexing.

## Configure and test

In Admin select a reference network and SQLite filename to explore suggestions. Only the filename is shared across networks. Each network reads its own copy. Manual entry is also supported. Choose the exact producer, its published field, a scalar property (default `value`) and optionally a qualified XOAI destination (default source). Use `none` for an unqualified element. Matching values are deduplicated per destination.

```json
{
  "filename": "enrichments.sqlite",
  "fields": [
    {"producer":"rights","source":"dc.rights.license_l2","property":"jurisdiction","destination":"dc.rights.enr_jurisdiction"},
    {"producer":"ford","source":"dc.subject.ford_field","property":"value","destination":"dc.subject.prd_ford_field","condition":{"property":"advantage","operator":"gte","threshold":0.298}}
  ]
}
```

This example assumes a combined edition. The threshold is illustrative. For complete indexing use the unfiltered mapping table in `docs/VUFIND5LR.md`. A rule filter changes XOAI for every consumer. A score mapping remains independent of a filtered code mapping.

Use direct JSON keys without a leading slash. Each row supports one optional numeric comparison against the same occurrence. `gte` includes equality and `eq` compares numbers. A missing or nonnumeric property fails an active comparison. For a test use values below, at and above the threshold, plus missing and text values. Save and reopen. In **Probar esta regla**, choose repository, harvest and OAI identifier. Compare the observed value, decision and before/after XOAI. Check an unmatched ID and repeat to verify deduplication.

## Migration

RC6 rejects `mappings` and `groups` even when empty (`ENRICHMENT_LEGACY_FORMAT`). Export the current profile. Convert independent mappings to `fields` with an explicit producer per row. Resolve missing producers from actual data. Remove legacy keys and check rule order. Importing creates another profile, so verify assignments after testing. Preserve IDs on in-place API edits.

Cross-field agreement, multiple predicates and atomic output pairs cannot be expressed as independent rows. For example, field advantage 0.4525 passes 0.298 even when parent area 5 differs from predicted area 6. Flag this difference and agree on the publication rule before migrating such a group.
