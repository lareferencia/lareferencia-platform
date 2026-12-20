# ImportEnrichments in RC7

Use the installed Core Lib version and the platform’s `docs/VALIDACION_COMPATIBILIDAD.md#enriquecimientos-sqlite` as the contract. Inspect active primary and secondary transformation profiles.

## Identity and installation

1. Locate a published original-variant edition. Verify network, snapshot, filename and SHA-256. For a combined edition use `enrichments merge` from the installed metadata tools. All inputs must share network, snapshot and variant. Compare counts and sample occurrences per producer before and after the merge, including empty results. Keep model version and inference cut in the run manifest.
2. Install the verified file under `{store.basepath}/{NETWORK}/enrichments/` using a completed temporary copy and rename. Match the filename in the rule and manifest. Each network uses its own file. A missing file logs a warning and processing continues. An invalid file fails initialization. Edition changes invalidate incremental reuse.
3. Use a harvested record's real catalog ID and original OAI identifier to cross-check the same item in both lookups. The rule matches only `catalog_id`. Verify input freshness against the manifest and original metadata hash separately.

## Configure and verify

In Admin choose a reference network and the SQLite filename. Use `fields` with an explicit producer, source, optional qualified XOAI destination and optional numeric condition on that occurrence. The reference network is only used for suggestions and examples. Properties shown in the form are informational. A mapping imports all scalar properties of each accepted occurrence alongside its nonempty scalar `value`. Deduplication compares complete occurrences. Review exposed producer attributes before publishing and apply the rule near the end of transformation.

```json
{
  "filename": "enrichments.sqlite",
  "fields": [
    {"producer": "rights", "source": "dc.rights.license_l2", "destination": "dc.rights.enr_license_l2"},
    {"producer": "ford", "source": "dc.subject.ford_field", "destination": "dc.subject.prd_ford_field"},
    {"producer": "ods", "source": "dc.subject.ods", "destination": "dc.subject.prd_ods",
     "condition": {"property": "probability", "operator": "gte", "threshold": 0.40}}
  ]
}
```

Choose the publication cutoff explicitly. The cutoff used to retain ODS predictions in SQLite and the cutoff applied by the rule are separate. The example uses 0.40 for publication. `gte` includes equality. A missing or nonnumeric property fails an active condition.

In **Probar esta regla**, select repository, harvest and OAI identifier. Save and reopen the rule to check the persisted condition. Compare decisions, attributes and before/after XOAI. For the Colombia 4201 acceptance case in `docs/VUFIND5LR.md`, test two ODS occurrences with different scores at 0.30 and 0.40. Check which complete occurrences survive, including both code and score. Verify published XOAI after validation, then follow `lareferencia-vufind-indexing` for Solr and the public record.

RC7 rejects `fields[].property`, `mappings` and `groups` with `ENRICHMENT_LEGACY_FORMAT`. Keep `condition.property` for numeric comparisons. If a deployed profile raises that error, follow the current compatibility guide before retrying validation.
