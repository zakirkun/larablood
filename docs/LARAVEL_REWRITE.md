# Rewriting Laravel features in Blood

[Framework documentation](README.md) · [Roadmap](../ROADMAP.md) · [Migration checklist](MIGRATION_CHECKLIST.md)

This guide explains how to port a feature and how to verify the result. Use the [migration checklist](MIGRATION_CHECKLIST.md) to track an actual application's routes, data and operational decisions. No source Laravel application or customer dataset is bundled here.

## 1. Establish the behavior to preserve

Record the source Laravel version, `composer.lock` revision, enabled packages, database dialect, middleware order and deployment assumptions. Use documentation for that exact version. The examples below use [Laravel 13.x](https://github.com/laravel/docs/tree/13.x) as a conceptual reference.

In a trusted local copy of the **Laravel source application**, inspect:

```sh
php artisan --version
php artisan route:list -v
php artisan migrate:status
php artisan event:list
php artisan schedule:list
php artisan list
```

Record representative requests using sanitized fixtures. Preserve method, URL, query, body, authentication, redirects, headers, response shape, database writes, emitted events and failure behavior. Include a negative case for every permission boundary. Confirm whether tests describe the intended contract or an accidental behavior.

For example, a client might depend on `PATCH {"done": false}` preserving the title. A port that defaults absent fields to an empty string would pass a simple happy-path update and still break this client. Make that distinction executable before porting the handler.

## 2. Map responsibilities

| Laravel concept | Blood implementation here | Porting decision |
| --- | --- | --- |
| `public/index.php`, `bootstrap/app.php`, console kernel | [main.blood](../main.blood) | Select a CLI command, load configuration, provide layers, then serve requests or run a command. The server is a long-running process. |
| Service container, providers, facades | `service`, `layer`, `needs`, `provide` | Declare dependencies at compile time. Bind production or test implementations at the entry point. Avoid global per-request mutable state. |
| `.env`, `config()` | [Settings](../framework/settings.blood) | Define typed fields and an explicit allowlist of environment keys. Compare missing and invalid values. |
| `routes/web.php`, `routes/api.php`, `Route::apiResource` | [web.blood](../routes/web.blood), [api.blood](../routes/api.blood) | Declare `Action` variants, route groups, names and dispatch arms. Check method-specific status codes. |
| HTTP middleware, guards, CSRF | [Middleware](../framework/http.blood), [router](../framework/router.blood), [sessions](../framework/auth.blood) | Recreate ordering and identity rules explicitly. `.Api` in this project always requires a bearer token. |
| Controllers, `FormRequest`, exception handler | [TaskController](../app/Http/Controllers/TaskController.blood), `http.Answered`, `sql.Error` | Decode only writable fields, validate before mutations and translate expected failures at the HTTP boundary. |
| Blade, layouts, escaping | [HTML views](../resources/views) | Rebuild layouts as functions returning `html.Html`. Review every attribute, URL, text and raw HTML context. |
| Eloquent, query builder, resources | [Task model](../app/Models/Task.blood), `sql.Table`, `sql.Row`, `std.Json` | Define row and response shapes explicitly. Review casts, relation loading, scopes, timestamps and hidden fields. |
| Migrations and seeders | [database](../database), [migration loader](../framework/database.blood) | Translate schema operations into reviewed SQL and separate data transformations. Use new version numbers and reverse files. |
| `Auth`, policies, sessions, Sanctum | [AccountController](../app/Http/Controllers/AccountController.blood), `Context.user_id`, `Context.token_id` | Scope account-owned records in queries. Existing Laravel sessions, password encodings and token records require an explicit transition. |
| `Cache`, `RateLimiter`, scheduler | [cache.blood](../framework/cache.blood) | Specify the key namespace, TTL, clock, retry behavior and overlap policy. The sample uses SQLite and UTC time windows. |
| Events, listeners, queued notifications | [queue.blood](../framework/queue.blood), [TaskNotification](../app/Jobs/TaskNotification.blood) | Publish a versioned payload for a real port. Enqueue through the same transaction as the write and make handlers safe to run again. |
| Artisan commands and stubs | [console.blood](../framework/console.blood), [generator.blood](../framework/generator.blood) | Map arguments, standard output, errors, exit codes and filesystem changes. Generated source needs explicit wiring. |
| PHPUnit, Pest, HTTP tests, fakes | [tests](../tests), `http.call`, `sql.sqlite.Memory`, `std.sys.MemFs`, `std.sys.Clock.Test` | Compare observable behavior on isolated data. Add a real HTTP or browser check when sockets, cookies or layout matter. |

## 3. Port one request end to end

Consider a Laravel resource registered inside `routes/api.php` with its usual `/api` prefix:

```php
Route::middleware('auth:sanctum')->apiResource('tasks', TaskController::class);
```

In LaraBlood the path is explicit. This call in [routes/api.blood](../routes/api.blood) receives a mutable route collection whose action type is `app.Action`:

```blood
larablood.api_resource(mut items, "/api/tasks", "api.tasks", .Index, .Store, .Show, .Update, .Destroy)
```

The `Store` branch in [TaskController](../app/Http/Controllers/TaskController.blood) handles `POST /api/tasks`:

```blood
let data = larablood.json<TaskInput>(req)?
let title = larablood.required("title", data.title ?? "", 120)?
let created = Task.create(title, data.done ?? false)?
http.Response.json(201, created).with_header("Location", "/api/tasks/${created.id}")
```

`TaskInput` exposes just `title` and `done`; an incoming `id` cannot select the new record's ID. `Task.create` inserts the task and calls `larablood.event(tx, "task.created", task.id)?` before commit. The listener writes a job in that transaction. If job creation fails, the task insert rolls back. Processing the job is a separate CLI operation.

Use this comparison to review the port:

| Scenario | Expected result in this example | Evidence |
| --- | --- | --- |
| Missing token | `401` and `WWW-Authenticate: Bearer` | [Auth helper](../framework/auth.blood) and [HTTP tests](../tests/http_tests.blood) |
| Blank title | `422`, `errors.title`, no task created | [Validation](../framework/http.blood) |
| Quoted title and injected `id` | Bound SQL stores the trimmed title; database chooses the ID | [API resource test](../tests/http_tests.blood) |
| Successful create | `201`, task JSON, relative `Location`, one queued event | [API contract](API.md) and [service tests](../tests/services_tests.blood) |
| Queue table unavailable | No committed task and no partial notification | [Transaction test](../tests/services_tests.blood) |
| Redelivered job | At most one notification for the job ID | [Notification handler](../app/Jobs/TaskNotification.blood) |

Record differences explicitly. This example uses a CLI-issued bearer token, separate route names for `PUT` and `PATCH`, a compact pagination envelope, UTC SQLite timestamps and form `POST` routes. A client expecting Sanctum cookies, Laravel paginator links, ISO 8601 timestamps or `_method` overrides will need an adapter or an agreed contract change.

## 4. Translate data and asynchronous work

1. Build a field map: source column, target column, type, nullability, default, conversion, uniqueness and recovery rule. Include ID sequences, time zones, collations, decimal precision, JSON and soft-deleted records.
2. Rehearse schema creation on an empty, isolated SQLite file. Keep the source database read-only during import. `migrate` creates LaraBlood schema; it does not import Laravel data or read Laravel's migration ledger.
3. Write a project-specific importer with bounded transactions, checkpoints and a stable source-to-target ID mapping. Reconcile count, uniqueness, relationships, business totals and a representative sample after an interrupted run and a repeat run. Keep test seeding out of imported data.
4. Decide which application owns every external effect. Drain old jobs or translate a reviewed payload into a new queue. Never execute a serialized PHP job in Blood. Avoid double delivery of notifications, webhooks, payments and mail during comparison.
5. Use fresh sessions and tokens. Plan password resets or a separately reviewed migration of credential verification. A hash cannot be converted into a different password hash without the original password. Never request a plaintext password export.

## 5. Verify and record the result

```sh
blood check --all-errors
blood test -k 'api resource' --show-output
blood test -k 'task events' --show-output
blood test
blood lint
blood run app.main -- route:list
blood run app.main -- openapi
```

Compare sanitized results on both implementations. Normalize only nondeterministic fields such as generated IDs and timestamps, while verifying their types, relationships and time zones. Keep every unexplained difference open. Link the relevant test, status, decision owner and rollback instructions in the [checklist](MIGRATION_CHECKLIST.md).

**Current boundary:** this framework is a local prototype. Treat production traffic, real credentials and sensitive imports as blocked until the [release-readiness milestones](../ROADMAP.md) have been independently reviewed.

## Reference material

- Laravel 13.x: [request lifecycle](https://github.com/laravel/docs/blob/13.x/lifecycle.md), [routing](https://github.com/laravel/docs/blob/13.x/routing.md), [Eloquent](https://github.com/laravel/docs/blob/13.x/eloquent.md), [queues](https://github.com/laravel/docs/blob/13.x/queues.md), [testing](https://github.com/laravel/docs/blob/13.x/testing.md).
- Blood `0.0.25`: [source](https://github.com/anomalyco/blood/tree/v0.0.25), [HTTP](https://github.com/anomalyco/blood/tree/v0.0.25/pkg/http), [SQL](https://github.com/anomalyco/blood/tree/v0.0.25/pkg/sql), [HTML](https://github.com/anomalyco/blood/tree/v0.0.25/pkg/html). Inspect the pinned signatures with `blood guide effects`, `blood guide testing` and `blood show SYMBOL --sig`.
