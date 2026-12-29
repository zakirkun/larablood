# Changelog

User-visible changes belong here. The package version is `0.1.0` in both manifests. A release date will be recorded when a version is published.

## Unreleased

### Added

- Blood `0.0.25` workspace with the `larablood` framework package and a runnable example application.
- Named web routes, API resource routes, URL generation, HTML templates, JSON validation, pagination, request logging and maintenance mode.
- Shared task board with create, edit, complete, reopen and delete actions. Local accounts can save tasks to a personal list.
- SQLite migrations with checksums, one-version rollback, sample data and a typed task model.
- Session cookies, CSRF checks, Argon2id password hashing, bearer tokens and fixed-window rate limits for local testing.
- SQL-backed cache, task events, delayed jobs, retries, database notifications and scheduled cleanup.
- Artisan-style CLI, seven source generators, route listing, OpenAPI export and a Windows launcher.
- HTTP and database integration tests, a rewrite guide and an application migration checklist.

### Compatibility and upgrades

- New databases: run `migrate`, then optionally `db:seed`.
- Existing development databases with versions `001` and `002`: stop the server, take a verified backup, run `migrate`, then check `migrate:status`. Versions `003`–`006` add cache, rate limits, jobs, notifications and account tables. They preserve existing tasks.
- The UI, CLI, validation, examples, documentation and seed titles use English. The seeder inserts missing titles and leaves user edits intact.
- Task mutations enqueue events. Run `queue:work` to materialize notifications. Run `schedule:run` periodically to prune expired records.

See the [roadmap](ROADMAP.md) for proposed work and the [development guide](docs/DEVELOPMENT.md) for recovery procedures.
