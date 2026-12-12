# Fleet Console administrator guide (0.4)

This guide is written for platform administrators. Sections are ordered by how
often they are needed on call, and the wording of a heading follows what the
section actually tells you to do; neither the order nor the wording is an
identity. The stable marker at the end of each heading is.

## Keeping accounts secure {#account-security}

Accounts, roles and scopes are managed separately. A new account starts with a
read-only role and gains write access only when an administrator adds it. Role
changes are recorded in the audit log and take effect on the next session.

### Adding a second factor {#two-factor-auth}

Two factors are supported: time-based one-time passwords and hardware security
keys. Administrators can enforce a factor for the whole organization; accounts
that have not enrolled are sent to the enrollment page on their next sign-in.
Recovery codes are shown once and belong in a managed secrets store.

## Reviewing the audit trail {#audit-log}

Every write, authorization change and sign-in produces an audit entry. Entries
are partitioned per day and kept according to the organization policy, ninety
days by default. Exports stream to disk and stop at one million records.

## Scheduling backups {#backup-schedule}

A backup schedule is a target cluster, a retention count and a run window. Schedules
fire at minute granularity and only one job per cluster may run at a time. A job
that collides with a running one queues instead of doubling the load on storage.

### Choosing restore points {#restore-point}

Each successful backup produces a restore point carrying a timestamp, a logical
size and a checksum. The checksum lets a restore confirm the data was not
truncated first. Restore points age out by retention count; a point still
referenced by a job is never deleted.

## Restoring data by hand {#manual-restore}

A manual restore writes one restore point back to a target cluster, either the
whole cluster or a single namespace. A preflight check confirms the target
version is compatible with the point first. The write can be interrupted and
resumed from where it stopped.

## Rolling back a release {#rollback}

A rollback returns a cluster to its previous stable release. It reverts versions,
not data. Objects written with newer field formats may be unreadable to the older
release, so a rollback reports how many objects would be affected.

## Upgrading a cluster {#cluster-upgrade}

Upgrades move through control plane, node pools and add-ons in that order, each
gated by health checks. A failing gate stops the upgrade where it is and keeps the
cluster rollable. A cross-major upgrade must pass through the newest minor release.

## Checking cluster health {#health-check}

Health covers control-plane components, node heartbeats and storage headroom.
Results are healthy, degraded or failed; degraded does not block an upgrade and
failed does. Custom checks can be mounted as scripts with a configurable timeout.

## Routing alerts {#alert-routing}

Alerts route to receivers by label, with suppression windows and silences. Within
a window the same alert notifies once, which keeps a storm from fanning out.
Routing changes apply immediately and never replay historical alerts.

## Setting quota policies {#quota-policy}

A quota policy caps the CPU, memory and storage a namespace may use. A create that
would exceed the cap is rejected with the current usage. Quotas inherit
hierarchically, and a child namespace cannot exceed its parent's remaining quota.

## Exporting reports {#export-report}

Reports export as CSV or JSON and cover coverage, usage and alert statistics.
Exports run asynchronously and return a download link valid for twenty-four hours.
Large reports are packed in shards of at most two hundred megabytes each.

## Rotating access keys {#access-key-rotation}

Access keys rotate automatically on a cycle measured in days. Old and new keys
overlap for a grace period, after which the old key stops working at once. A
failed rotation rolls back to the previous key and raises an alert.

### Failing over to another region {#region-failover}

A region failover moves read and write traffic to the standby region once health
checks fail consistently. The old region becomes read-only and needs a manual
confirmation before traffic returns. A failover drill can run without touching
production.
