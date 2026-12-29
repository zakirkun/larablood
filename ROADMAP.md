# LaraBlood roadmap

[Project home](README.md) · [Rewrite process](docs/LARAVEL_REWRITE.md) · [Application migration checklist](docs/MIGRATION_CHECKLIST.md) · [Changelog](CHANGELOG.md)

The goal is to make familiar Laravel workflows available in native Blood. The reference for this comparison is the [Laravel 13.x documentation](https://github.com/laravel/docs/blob/13.x/documentation.md). Pin the exact source version separately for each application. No release date or percentage of Laravel compatibility is implied.

## Current scope: 0.1.0 development

**Available** means the named behavior has a working implementation in this workspace. **Partial** means the example covers a subset with known gaps. **Planned** means an application must supply its own implementation or defer migration. Each status refers only to the behavior described in that row.

| Area | Status | Evidence and limits |
| --- | --- | --- |
| Workspace and bootstrap | Available | [Entry point](main.blood), [manifests](workspace.blood), native `needs` and `provide`, explicit service wiring. |
| HTTP and routing | Available | [Router](framework/router.blood), [middleware](framework/http.blood), named routes, API resources, group checks, local redirects and security headers. |
| MVC and views | Available | [Controllers](app/Http/Controllers), [models](app/Models), [templates](resources/views). Native escaped HTML; Blade syntax requires a port. |
| Console | Available | [Command reference](docs/README.md#command-reference), seven generators, route and OpenAPI exports, maintenance, migrations, tokens and jobs. |
| Database and ORM | Partial | [SQLite migrations](database/migrations), typed row mapping, transactions, manual joins, seeding and pagination. Missing general relationships, eager loading, factories, soft deletion and other database adapters. |
| Input and API resources | Partial | [Task API](docs/API.md), typed JSON, form parsing, validation and bounded pagination. Rich rule collections and resource transformations remain open. |
| Accounts and authorization | Partial | [Sessions](framework/auth.blood), guest and signed-in routes, CSRF, personal bookmarks, password hashing and rate-limited tokens. The board is shared. No policy engine, token scopes, password reset or email verification. |
| Cache, events and queues | Partial | [Cache](framework/cache.blood), [queue](framework/queue.blood), [listeners](app/Jobs/TaskNotification.blood), retry and scheduled pruning. SQLite only; workers exit after draining due jobs. |
| Testing and observability | Partial | [HTTP tests](tests/http_tests.blood), [service tests](tests/services_tests.blood), [console tests](framework/console_tests.blood), stderr logs and `/up`. No continuous browser suite or production telemetry. |
| Integrations | Planned | Mail delivery, distributed cache and locks, public/private storage drivers, upload handling, localization, search and broadcasting. |
| Production deployment | Blocked | Blood `0.0.25` labels its cryptography and TLS pre-alpha and unaudited. The server accepts local HTTP only. |

## Proposed milestones

### 1. Protect application contracts

- [ ] Cover route constraints, nested groups, reverse URLs and explicit model binding, including missing and malformed IDs.
- [ ] Add reusable validation rule sets, multi-field errors, old input and resource serialization. Test missing, `null`, false and empty inputs separately.
- [ ] Keep OpenAPI bodies and errors synchronized with actual responses. Exercise the documented CLI and browser workflows automatically on supported hosts.
- [ ] Separate example-specific commands and help text from reusable console registration.

**Exit check:** A second resource can be added without editing framework source. Tests cover its web forms, API, errors, routes and CLI output.

### 2. Expand data access safely

- [ ] Introduce relationship loading, scopes, casts, factories and opt-in soft deletion with query-count tests.
- [ ] Add migration planning, schema inspection, dependency checks and tested recovery from partial upgrades. Keep per-version checksums.
- [ ] Evaluate `sql.pg` behind the same application operations. Compare generated IDs, constraints, transaction isolation, timestamp precision and pagination against SQLite.

**Exit check:** A migration rehearsal restores an earlier snapshot, verifies IDs and relationships, and passes the agreed cross-driver tests without silent data changes.

### 3. Enforce access boundaries

- [ ] Add reusable policies, token abilities, session invalidation and ownership checks across all mutating routes.
- [ ] Add password recovery and email verification only after a reviewed mail transport and secret-handling design exist.
- [ ] Establish key rotation, authenticated encryption, secure cookies and trusted proxy rules using reviewed components.

**Exit check:** A deny-by-default test matrix covers guests, owners, unrelated users, expired sessions and scoped tokens. No secrets appear in logs or generated documentation.

### 4. Extend services and operations

- [ ] Add long-running worker shutdown, backoff controls, queue metrics, job uniqueness and scheduler locks across processes.
- [ ] Define storage and mail contracts through working local drivers and deterministic test doubles. Add a second driver only with a concrete use case.
- [ ] Assess Redis, external queues, localization, broadcast transports, search indexing and structured logs against applications that need them.

**Exit check:** Restart and redelivery tests show no lost committed work and no duplicate external effects. Operators can identify, retry and audit failures.

### 5. Reassess release readiness

- [ ] Review the exact compiler, dependency versions, crypto and TLS audit status. Resolve the current local-only restriction before considering real traffic.
- [ ] Verify cross-platform builds, backup restoration, incident response, migration reversals, load limits and reproducible releases.
- [ ] Run the [migration checklist](docs/MIGRATION_CHECKLIST.md) on a representative application and publish tested differences and upgrade notes.

**Exit check:** Independent review approves the target environment, data protection and recovery procedures. Passing the example tests alone cannot satisfy this milestone.

## Scope decisions

Composer packages, PHP extensions and first-party Laravel ecosystem products such as Horizon, Passport, Cashier and Telescope each need a separate compatibility decision. File a behavior-specific proposal with evidence before scheduling one. Record delivered work in the [changelog](CHANGELOG.md); keep proposed work here.
