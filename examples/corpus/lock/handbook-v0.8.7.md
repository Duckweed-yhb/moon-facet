# Lockfile handbook (0.8.7)

The lockfile baseline records the canonical inventory as a sorted, portable
JSON file. The headings below carry the same stable ids as the manifest.

## Exporting archives {#archive-export}

Archives are exported as a streaming bundle.

## Syncing incrementally {#incremental-sync}

Only changed blocks are transferred.

## Checking restore points {#restore-checkpoint}

Each restore point is verified before use.

## Reading the audit trail {#audit-trail}

Audit entries stay immutable.
