# Laravel to Blood migration checklist

[Rewrite guide](LARAVEL_REWRITE.md) · [Framework coverage](../ROADMAP.md) · [Database recovery](DEVELOPMENT.md#schema-changes-and-recovery) · [Task API](API.md)

Copy this checklist for each application and environment. For a framework feature, use the [feature register](#feature-register), [framework port review](#framework-port-review) and the relevant tests in section 6. For a schema-only change, focus on sections 1, 2, 4, 6 and 8.

**Current decision: local rehearsal only. Production cutover is blocked.** Blood `0.0.25` marks its cryptography and TLS as pre-alpha and unaudited. LaraBlood currently serves loopback HTTP, and the example board allows guest writes. Use synthetic or anonymized fixtures. Sections 7–9 describe future readiness requirements; they do not authorize a deployment.

## Migration record

| Field | Value to record |
| --- | --- |
| Application, environment and migration ID | |
| Source Laravel / PHP versions, revision and `composer.lock` | |
| Source database engine, version, timezone and collation | |
| Target LaraBlood revision, Blood version and `package.lock` | |
| Target database path and storage location | |
| Engineering owner, data owner and independent reviewer | |
| Planned window and maximum service interruption | |
| Maximum acceptable data loss (RPO) and recovery time (RTO) | |
| Backup ID, restore rehearsal and evidence location | |
| Decision, approver and UTC timestamp | |

Check an item only after attaching evidence to the migration record. For an inapplicable item, record `N/A`, the reason and the reviewer. Keep actual secrets, personal records, backups and private logs outside this file.

## 1. Inventory and scope

- [ ] Pin both source and target revisions. Record the Laravel, PHP, Blood and database versions used in rehearsal.
- [ ] Save sanitized source output from `php artisan route:list -v`, `php artisan list`, `php artisan migrate:status`, `php artisan event:list` and `php artisan schedule:list` where available.
- [ ] List service providers, bindings, middleware order, authentication guards, policies, validation rules and exception renderers.
- [ ] Inventory models, relationships, scopes, casts, accessors, observers, factories, soft deletes, triggers, views and stored procedures.
- [ ] List templates, assets, translations, file disks, uploads, mail, broadcast channels, webhooks, jobs, scheduled tasks, cache keys and external consumers.
- [ ] Identify Composer packages, PHP extensions and first-party Laravel packages. Name an owner for each replacement or deferred behavior.
- [ ] Agree on required behavior, accepted differences, sensitive fields, retention rules, downtime and recovery thresholds.

### Feature register

Use one row per externally observable behavior. Valid states: `unmapped`, `planned`, `implemented`, `verified`, `blocked`, `retired`. Retiring a feature requires explicit approval.

| Laravel behavior / source | Blood target | State | Acceptance test or evidence | Gap / owner / decision |
| --- | --- | --- | --- | --- |
| Route, method and middleware | | unmapped | | |
| Model, relation and query | | unmapped | | |
| Form, validation and view | | unmapped | | |
| Command, listener or job | | unmapped | | |
| Integration or client | | unmapped | | |

**Pass condition:** every required behavior has an owner, measurable acceptance criteria and a target or documented blocker.

### Framework port review

Use one copy per Laravel feature. Start with the [mapping table](LARAVEL_REWRITE.md#2-map-responsibilities) and the [roadmap](../ROADMAP.md). Record the exact behavior being ported, such as `Route::apiResource` registration. Track other routing features separately.

- [ ] Pin the Laravel framework revision. Link the relevant `Illuminate` component, public methods, documentation and upstream tests. Record any applicable license notices.
- [ ] Capture a minimal Laravel example and its expected output, including defaults, failures and side effects. Record approved differences in the feature register.
- [ ] Identify the matching Blood library or service and its required capabilities. Keep reusable code in `framework/` and demonstrate its use from `app` without a dependency from the framework back to the application.
- [ ] Test the public behavior through a consumer. For `api_resource`, compare all six methods and paths, route names, generated URLs, authentication, response codes and the OpenAPI export. Exercise duplicate names and invalid IDs.
- [ ] Link passing tests and any outstanding gaps. Update the [framework guide](README.md), [roadmap](../ROADMAP.md) and [changelog](../CHANGELOG.md). Mark only the verified behavior complete.

## 2. Prepare an isolated Blood workspace

- [ ] Run `blood version`, `blood pkg fetch --frozen` and `blood check --all-errors`. Review package grants and native compiler requirements.
- [ ] Map configuration keys and types. Verify `.env` defaults, process overrides, port, database path and missing-value failures. Do not copy production secrets into the example.
- [ ] Choose a fresh database file and isolated directories for uploads, logs and backups. Confirm the resolved path with `about` before any database command.
- [ ] Replace real mail, payment, storage, webhook and queue destinations with test implementations. Disable external schedulers during replay.
- [ ] Capture the initial `blood test` and `blood lint` results, then build a native executable from the recorded revision.

Example for a **new, disposable** database in PowerShell, from the LaraBlood root:

```powershell
$env:DB_DATABASE = "storage/rehearsal-$([guid]::NewGuid().ToString('N')).sqlite"
.\artisan.cmd about
.\artisan.cmd migrate:status
.\artisan.cmd migrate
.\artisan.cmd migrate:status
.\artisan.cmd migrate
```

For the bundled example, expect six `Pending` entries before the first migration and six `Ran` entries afterward. The second `migrate` should report `Migrations applied: 0`. `db:seed` is optional for an empty demo. Skip it for imported data. Keep the same database setting in all rehearsal shells. Clear the override afterward with `Remove-Item Env:DB_DATABASE`.

## 3. Port HTTP, MVC and CLI behavior

- [ ] Compare HTTP methods, paths, names, parameter constraints, trailing slashes, redirects, route order, model binding and generated URLs. Match the result against `route:list`.
- [ ] Recreate middleware, service dependencies and failure handling using typed Blood actions, `needs`, `provide` and `fails`. Check that request-specific state does not survive into another request.
- [ ] Verify required, absent, `null`, false, empty, invalid UTF-8, Unicode, maximum-length, enum, nested and unexpected fields. Protect server-controlled fields from mass assignment.
- [ ] Compare view layouts, escaping, form methods, CSRF, old input, errors, asset URLs, locales and time zones. Check both keyboard and narrow-screen interaction.
- [ ] Compare JSON status codes, headers, media types, pagination, response envelopes, dates, nullability and empty results. Record each approved API difference and client owner.
- [ ] Port CLI arguments, prompts, stdout, stderr, exit status and noninteractive behavior. Verify existing files cannot be silently overwritten.
- [ ] Review the generated OpenAPI route list and the documented schemas against requests from each supported client.

## 4. Rehearse schema and data migration

`migrate` applies local SQL files. It does not convert PHP migrations, import a Laravel database or copy files. Use an application-specific importer and preserve the source as the recovery reference.

### Field conversion register

| Source table.column | Target table.column | Type / null / default | Conversion and ID mapping | Verification | Reversal or restore |
| --- | --- | --- | --- | --- | --- |
| | | | | | |

- [ ] Review primary and foreign keys, ID ranges, sequences, unique constraints, indexes, collation, character encoding, decimal precision, timezone conversion, JSON, enums and soft-deleted records.
- [ ] Choose how to handle encrypted values, password hashes and private files. Use authorized migration tooling and an approved key-handling process. Exclude plaintext credentials and raw secrets from exports.
- [ ] Take a consistent backup and restore it into an isolated location. Record the backup ID, restore duration and integrity results. Account for SQLite WAL files if applicable.
- [ ] Assign a unique positive version to each forward migration. Review the matching `.down.sql` and mark any destructive or irreversible change. Keep applied forward SQL unchanged.
- [ ] Run clean install, upgrade from the previous schema, second no-op migration and checksum mismatch tests. Verify `migrate:status` on the target.
- [ ] Run reverse migration only on a disposable restore. Verify the expected version becomes pending and reapplication succeeds. Rehearse restoring data lost to destructive schema changes.
- [ ] Import parents before dependent rows. Record source and target IDs, transaction batch sizes, restart checkpoints, failed rows and the final synchronization boundary.
- [ ] Interrupt and resume an import. Repeat it without duplicate records, duplicate jobs or duplicated external effects.
- [ ] Compare row counts, duplicate keys, null counts, orphaned references, aggregates, business totals and sampled values. Verify next generated IDs cannot collide.
- [ ] Compare attachment counts, content hashes, metadata and permissions. Keep private objects inaccessible to anonymous users.

### Reconciliation evidence

| Entity / invariant | Source | Target | Allowed difference | Actual difference | Evidence / reviewer |
| --- | ---: | ---: | ---: | ---: | --- |
| Row count per table and tenant | | | | | |
| Orphaned relationships | | | 0 | | |
| Duplicate unique keys | | | 0 | | |
| Business totals by currency or unit | | | | | |
| Missing or mismatched attachments | | | 0 | | |

Example read-only checks for the bundled SQLite schema:

```sql
PRAGMA integrity_check;
PRAGMA foreign_key_check;
SELECT version, checksum FROM schema_migrations ORDER BY version;
SELECT done, COUNT(*) AS total FROM tasks GROUP BY done;
SELECT COUNT(*) AS orphaned_bookmarks
FROM bookmarks b
LEFT JOIN users u ON u.id = b.user_id
LEFT JOIN tasks t ON t.id = b.task_id
WHERE u.id IS NULL OR t.id IS NULL;
```

Expect `ok` from `integrity_check`, no rows from `foreign_key_check` and zero orphaned bookmarks. Review mismatches with the data owner before continuing.

## 5. Verify identity and background work

- [ ] Test guest, signed-in owner, unrelated user, privileged user, suspended user, expired session and revoked token behavior for every protected resource. Check tenant isolation and direct object access.
- [ ] Verify login throttling, session rotation, logout invalidation, CSRF, origin checks, cookie attributes, token expiry, password reset and account recovery requirements. Mark unsupported requirements as blockers.
- [ ] Plan how users receive fresh credentials or complete a reviewed reset. Explicitly invalidate incompatible sessions and tokens. Rehearse sign-in after migration and after fallback.
- [ ] Map cache namespaces, TTLs, locks and invalidation. Preserve sessions and quotas when clearing cached content.
- [ ] Compare job payload formats, reservation timeouts, retries, failed jobs and idempotency. Test a worker crash before and after its external effect.
- [ ] Define who owns each listener, queue, cron schedule and webhook at each stage. Verify that only one system executes each scheduled effect.
- [ ] Reconcile pending, completed and failed work. Verify that replays cannot duplicate email, payment or webhook delivery.

## 6. Collect test evidence

- [ ] Run `blood check --all-errors`, `blood test`, `blood lint` and a native build. Attach versions and sanitized results.
- [ ] Compare source and target responses against identical fixtures. Check validation errors, unauthorized requests, not-found results, conflicts and timeouts as well as successful requests.
- [ ] Verify real HTTP, browser accessibility, responsive layout, cookies, redirects and caching using supported clients.
- [ ] Test restart, concurrent access, database locking, full storage, bad configuration, failed migrations and missing external services. Verify failures preserve data.
- [ ] Measure agreed latency, throughput, memory, queue lag and error limits. Store the actual values alongside the baseline and thresholds.
- [ ] Verify logs and diagnostics exclude passwords, authorization headers, raw cookies, tokens and sensitive payloads.
- [ ] Obtain reviewer sign-off for each accepted difference. Leave every unexplained mismatch open.

## 7. Release decision and cutover plan

**Stop here for the current local prototype.** The remaining steps are a planning template for a future reviewed environment. Record approval separately before any live operation.

- [ ] Resolve all critical gaps, including audited cryptography, HTTPS, secure cookie settings, authorization, backup restoration and monitoring. Obtain security, operations and data-owner approval.
- [ ] Set numeric abort thresholds, decision authority, communication channels and a rollback deadline. Agree on the point after which a simple traffic switch cannot safely restore service.
- [ ] Rehearse the entire sequence including fallback. Confirm measured recovery fits the agreed RPO and RTO.
- [ ] Freeze deployments. Pause source writes, workers and schedulers in a documented order. Confirm the freeze at the database and external-effect boundaries. HTTP maintenance mode alone cannot stop CLI writes.
- [ ] Capture the final consistent backup and change watermark. Apply the final delta once; reconcile data and queued work before allowing target writes.
- [ ] Switch only the approved traffic segment. Verify health, authentication, representative reads and controlled writes. Confirm exactly one active writer and scheduler for each responsibility.
- [ ] Observe the agreed metrics and reconciliation results for the full window. Increase traffic only after the decision owner records approval.

## 8. Rollback and recovery

- [ ] Record triggers: data discrepancy, access-control failure, duplicate external effects, failed health checks or an agreed threshold breach. Name the person who can stop the rollout.
- [ ] Stop target writes and background processing. Preserve target logs, queued work, the final write watermark and a recoverable snapshot before changing schema or traffic.
- [ ] If the target accepted writes, reconcile or replay them to the recovery system using the rehearsed plan. Do not point clients at a stale source or restore over unrecorded writes.
- [ ] Restore the known-good application and compatible data snapshot as required. `migrate:rollback --force` reverses only one local schema version and may destroy data. It cannot restore lost rows or undo external effects.
- [ ] Verify source data, ownership boundaries, login, critical workflows and pending effects. Resume one writer, one worker set and one schedule owner in the approved order.
- [ ] Record actual data loss, recovery duration, residual errors, user impact and the next decision. Notify affected owners.

## 9. Close the migration

- [ ] Reconcile data and side effects again after the observation window. Confirm backups and monitoring work on the accepted system.
- [ ] Record remaining differences and follow-up owners. Update API documentation, operational instructions, roadmap and changelog.
- [ ] Revoke temporary access, rotate migration credentials and dispose of extracts according to retention rules. Preserve the agreed recovery copy until the rollback window closes.
- [ ] Obtain explicit approval before retiring source infrastructure or deleting recovery data.

| Decision | Owner | UTC timestamp | Evidence, exceptions and next action |
| --- | --- | --- | --- |
| Rehearsal passed / blocked | | | |
| Release approved / deferred | | | |
| Cutover accepted / rolled back | | | |
| Recovery window closed | | | |
