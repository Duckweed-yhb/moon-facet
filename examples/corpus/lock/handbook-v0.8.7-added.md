# Lockfile handbook (0.8.7, added capability)

The sections below cover the locked inventory plus one newly added capability.

## Exporting archives {#archive-export}

Archives are exported as a streaming bundle.

## Syncing incrementally {#incremental-sync}

Only changed blocks are transferred.

## Checking restore points {#restore-checkpoint}

Each restore point is verified before use.

## Reading the audit trail {#audit-trail}

Audit entries stay immutable.

## Adding quota guardrails {#quota-guardrails}

A capability new to the target is listed as `added`, not reported as a failure.
