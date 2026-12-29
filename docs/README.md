# Framework documentation

[Project home](../README.md) · [Development](DEVELOPMENT.md) · [API](API.md) · [Rewrite guide](LARAVEL_REWRITE.md) · [Migration checklist](MIGRATION_CHECKLIST.md) · [Roadmap](../ROADMAP.md)

LaraBlood has two packages. `larablood` supplies reusable functions, services and layers. The example `app` package chooses SQLite, declares actions, renders views and handles task events. Both compile together. To see the public signatures in your checkout, run:

```sh
blood map --sig 'larablood.*'
blood show larablood.route larablood.api_resource larablood.Context --sig
```

## Configuration

Start from the [example environment file](../.env.example) if you need overrides. [Settings](../framework/settings.blood) applies defaults, then `.env` in the working directory, then matching process environment variables. `serve --port=…` overrides `APP_PORT` for that invocation.

| Key | Default | Meaning |
| --- | --- | --- |
| `APP_NAME` | `LaraBlood` | Text in the page title, header and server startup message. |
| `APP_PORT` | `8000` | Loopback HTTP port, 1–65535. |
| `DB_DATABASE` | `storage/database.sqlite` | SQLite file. Create the parent first if you select a custom directory. |

Run commands from the workspace root. Paths for `.env`, migrations, static files and the maintenance marker are relative to it. An empty database is created on first open. `serve` checks the migration list and refuses to start with pending versions or a checksum mismatch.

## Request lifecycle

1. [main.blood](../main.blood) reads the command, opens SQLite, provides the event listener and wires `Web` and `larablood.Middleware` around `http.App`.
2. [Web.routes](../routes/web.blood) registers the route table. Names must be nonempty and unique. The HTTP router compiles method and path patterns before serving requests.
3. [Middleware](../framework/http.blood) checks the loopback host and origin, maintenance marker and body limit. It adds security headers, converts plain API errors to JSON and logs method, route pattern and response status to stderr.
4. [larablood.handle](../framework/router.blood) resolves the route group, runs its checks and passes the typed action and `Context` to `dispatch`. Unmatched requests use the HTTP package's routing responses.
5. The controller validates input, calls the model and returns an `http.Response`. The application catches declared failures before the response leaves the HTTP layer.

| Route group | Behavior | Example |
| --- | --- | --- |
| `.Public` | Global middleware only | `GET /up`, `/app.css`, `/font.css` |
| `.Web` | Session and CSRF checks; guests allowed | `GET /`, `POST /tasks` |
| `.Auth` | Requires a signed-in account. Guest reads redirect to `/login` without creating a session. Writes must pass session and CSRF checks first. | `GET /saved`, `POST /logout` |
| `.Api` | Bearer token plus 60 requests per token per UTC minute | `GET /api/tasks` |

### Add a route

In [routes/web.blood](../routes/web.blood), add `Welcome` to `Action`, then add this entry to `items`:

```blood
larablood.route(.Get, "/welcome/{name}", "welcome", Action.Welcome, .Public),
```

Add a matching arm to `dispatch`:

```blood
.Welcome => {
    let guest = req.param(0) ?? "visitor"
    http.Response.html(200, html"<h1>Welcome, $guest</h1>")
},
```

Run `blood check` and `blood run app.main -- route:list`, restart the server and visit `/welcome/Ada`. The template escapes untrusted text. Generate a URL from a name with `larablood.url(routes(), "welcome", ["Ada Lovelace"])?`. Parameters follow path order. Empty segments, slashes, `.` and `..` are refused. A missing route or wrong argument count raises `NotFound`.

For JSON resources, [routes/api.blood](../routes/api.blood) uses `larablood.api_resource`. It registers index, store, show, replace, patch and delete routes. `PUT` and `PATCH` share an action and have distinct route names. Status metadata feeds OpenAPI; the controller chooses the actual response status.

## Input, responses and views

| Helper | Contract |
| --- | --- |
| `larablood.id(req)` | Positive signed 64-bit ID from route slot 0, otherwise `404`. |
| `larablood.query(req, key, fallback)` | Decode a query field; malformed encodings can produce `400`. |
| `larablood.form(req, key)` | Read an `application/x-www-form-urlencoded` field. |
| `larablood.json<T>(req)` | Require `application/json` and decode a `std.Json` type. |
| `larablood.required(key, value, max)` | Trim, reject empty text, ASCII control characters and excess Unicode characters. |
| `larablood.paginate(req)` | Validate `page` and `per_page`; return `number`, `size` and `offset`. |
| `larablood.invalid(key, message)` | Construct a `422` answer with field errors. Use `fail` to exit the controller. |
| `larablood.redirect(path)` | Produce `303` for a permitted local URL, otherwise `400`. |

Views return `html.Html`. The [board view](../resources/views/tasks.blood) composes `layout`, `entry` and `stage`; rendering uses Blood's context-aware HTML templates. Use `http.Response.html` for pages and `http.Response.json` for typed values. The board shows at most 50 tasks per column. The [API](API.md) supports pagination across the full list.

## Sessions and accounts

`GET /register` and `GET /login` serve forms. Their POST handlers accept `username`, `password` and `_token`. Usernames are case-insensitive ASCII letters, digits and underscores, 3–32 characters. Passwords require at least 12 characters and at most 256 UTF-8 bytes. Registration and login share a local throttle of 10 qualifying attempts per minute. Password hashing uses Blood's Argon2id RFC 9106 second profile with a random salt.

- Sessions have a fixed two-hour lifetime. `larablood_session` is `HttpOnly`, `SameSite=Strict`, `Path=/`. Local HTTP omits `Secure`. Sign-in rotates the session and CSRF secret. Sign-out deletes the session.
- Include the CSRF value in `_token` or `X-CSRF-TOKEN` for writes. An absent or invalid session or token can return `419`. A different origin returns `403`.
- `ctx.put("notice", "Task saved.")?` stores JSON in the session. `ctx.get<str>("notice")?` reads without removing it. `ctx.pull("notice")?` consumes a string once; see [AccountController](../app/Http/Controllers/AccountController.blood).
- Use `ctx.user_id` when selecting or changing account-owned data. The saved list is scoped to the current account. The underlying tasks are shared, including with guests. API tokens are separate from web accounts.

Use only disposable credentials and data. This example has no password recovery, email verification, production cookie policy or general authorization policy system.

## Models and migrations

[Task](../app/Models/Task.blood) derives `sql.Table` and `std.Json`. `Task.find(id)?` returns an optional row. `Task.create`, `Task.change` and `Task.destroy` write through `sql.tx_write` and publish an event inside the same transaction. Direct SQL or derived writes bypass these application events. Use SQL interpolation for bound values, and `sql.ident` for approved dynamic identifiers. Keep raw SQL fragments restricted to trusted migration files.

The [migration loader](../framework/database.blood) reads `database/migrations/NNN_name.sql`, normalizes CRLF, sorts by numeric version and rejects duplicate versions. Choose a number above the highest applied version. `sql.migrate` checks the supplied forward files against stored checksums and runs each pending version in its own transaction. If one fails, earlier successful versions stay applied. A second run with unchanged files applies zero migrations. `db:seed` inserts any missing example titles and preserves existing rows.

The reverse file is `NNN_name.down.sql`. Put `-- next` on its own line between statements. Rollback runs the newest version's reverse SQL and removes its migration record in one transaction. A rollback can drop tables and all their data. See [development and recovery](DEVELOPMENT.md#schema-changes-and-recovery) before using it.

## Cache, events, queues and scheduling

Use `larablood.cache_put("greeting", "Hello", 60)?`, `larablood.cache_get<str>("greeting")?` and `larablood.cache_forget("greeting")?` inside a function that needs `sql.Db` and `std.sys.Clock`. TTL is in seconds. Expired values read as absent. `cache:clear` preserves rate limits, schedules and session values.

The [event listener](../app/Jobs/TaskNotification.blood) receives `task.created`, `task.updated` and `task.deleted`. It stores only the task ID in a durable [job](../framework/queue.blood). Run `queue:work` to process currently due jobs, then `notifications:list` to inspect the latest 50 database notifications. A job can be delivered again after a crash, so `notifications.job_id` uniquely identifies the result.

Reservations last 60 seconds. A handled error stops the worker and delays retry by 30 seconds. The third handled failure moves the job to the failed list. Fix the cause before `queue:retry ID`. A crash leaves the reservation to expire. `schedule:run` uses the database to run cleanup once per UTC hour. An external timer must invoke it. There is no resident worker or timer inside `serve`.

## Command reference

Prefix commands with `blood run app.main --`, `./artisan.cmd` on Windows, or a locally built binary. Run `list` for the installed command set.

| Command | Result |
| --- | --- |
| `list`, `help`, `-h`, `--help` | Print command help. No arguments defaults to `list`. |
| `about` | Show app name, address, database path and route count. |
| `serve [--port=8000]` | Start the loopback HTTP server. |
| `route:list`, `openapi` | Validate routes, then print the full route list or an API route document. |
| `migrate`, `migrate:status` | Apply pending SQL or check each local migration's status and checksum. |
| `migrate:rollback --force` | Destructively reverse one version. Back up and verify the database first. |
| `db:seed` | Insert missing demo tasks. |
| `make:model`, `make:controller`, `make:view`, `make:migration`, `make:seeder`, `make:middleware`, `make:test` | Create source files. See [generator examples](DEVELOPMENT.md#generate-a-feature). |
| `token:create NAME`, `token:revoke NAME` | Issue or delete a named 24-hour API token. |
| `cache:clear` | Remove all cache entries. |
| `queue:work [--once]`, `queue:failed`, `queue:retry ID` | Process due jobs, inspect failed jobs, or requeue one failed job. |
| `notifications:list` | Show the latest task events processed by the worker. |
| `schedule:run` | Prune expired sessions, tokens, rate limits and cache entries when due. |
| `down`, `up` | Create or remove `storage/down`. Maintenance affects HTTP, including `/up`, and leaves CLI workers alone. |
| `test` | Invoke `blood test` on the current workspace and forward its exit code. |

Successful commands return `0`. Usage errors return `2`; operational failures normally return `1`. The `test` command forwards the test runner's result.
