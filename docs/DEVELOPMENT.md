# Development guide

[Project home](../README.md) · [Framework documentation](README.md) · [Contributing](../CONTRIBUTING.md)

## Prerequisites

- [Blood](https://blood-lang.org/) `0.0.25`, pinned in [workspace.blood](../workspace.blood). `blood version` shows the selected compiler.
- A working native compiler and linker. On Windows, install LLVM/Clang, Visual Studio Build Tools with the C++ x64 workload and a Windows SDK. Use an x64 Native Tools prompt with `clang` on `PATH`. The first package fetch also needs access to the upstream Git repository.
- A writable workspace for the local store, output binary and `storage/` directory. The SQLite engine comes from Blood packages.

Windows PowerShell checks:

```powershell
Get-Command blood, clang
blood version
blood pkg fetch --frozen
blood check --all-errors
```

[`artisan.cmd`](../artisan.cmd) changes to the workspace root, initializes Visual Studio via `vswhere` when `LIB` is unset, and runs `blood run app.main --` with your arguments. It also checks `D:\tools\LLVM\bin` as a fallback. A terminal that already has the native toolchain configured can run the Blood commands directly.

## Local database and server

The defaults work without `.env`. To use a separate development database, keep this setting in the shell where you run the server and database commands:

```powershell
$env:DB_DATABASE = 'storage/development.sqlite'
.\artisan.cmd migrate:status
.\artisan.cmd migrate
.\artisan.cmd db:seed
.\artisan.cmd serve --port=8080
```

Visit `http://127.0.0.1:8080/` and `http://127.0.0.1:8080/up`. The health endpoint returns JSON `"ok"` outside maintenance mode. Stop with `Ctrl+C`. Remove the override with `Remove-Item Env:DB_DATABASE` when finished. Each terminal has its own environment.

## Build and inspect

```sh
blood guide
blood guide std
blood guide list
blood map --sig 'app.*' 'larablood.*'
blood show app.Task.find --expanded
blood check --all-errors
blood test
blood lint
```

Build a reusable development executable on Windows:

```powershell
blood build app.main --dev -o artisan.exe
.\artisan.exe about
.\artisan.exe route:list
```

On another supported host, use `-o artisan` and `./artisan`. Keep the current directory at the workspace root. The executable reads SQL migrations and `public/` at runtime. A source change requires rebuilding the executable. Stop any running copy before replacing it on Windows. `artisan.cmd` always runs from source.

### Workspace boundaries

| Path | Responsibility |
| --- | --- |
| [workspace.blood](../workspace.blood), [package.lock](../package.lock) | Toolchain, workspace members, transitive grants and exact dependency revisions. |
| [framework/package.blood](../framework/package.blood) | Shared `larablood` package. No dependency on `app`. |
| [package.blood](../package.blood), [main.blood](../main.blood) | Application entry point, database adapter and service wiring. |
| [routes](../routes), [controllers](../app/Http/Controllers), [models](../app/Models), [views](../resources/views) | HTTP dispatch, application logic, queries and presentation. |
| [database](../database), [jobs](../app/Jobs) | Schema, sample data, application listeners and background handlers. |
| [tests](../tests), [framework/console_tests.blood](../framework/console_tests.blood) | Request, persistence, scheduler, generator and environment checks. |

Use `blood pkg fetch --frozen` for normal setup. After an intentional dependency change, run `blood pkg lock`, inspect the lockfile and every capability grant, then repeat the frozen fetch and tests.

## Generate a feature

Try this in a disposable copy of the workspace. Generators write real source files. They refuse to overwrite existing files.

```powershell
.\artisan.cmd make:model Post
.\artisan.cmd make:migration create_posts
.\artisan.cmd make:controller Post
.\artisan.cmd make:view Post
.\artisan.cmd make:seeder Post
.\artisan.cmd make:middleware Audit
.\artisan.cmd make:test Post
blood check --all-errors
blood test
```

The model and seeder expect `posts(id, name)`. The model generator converts PascalCase to snake case and appends `s`; check irregular plurals manually. The migration generator selects the next number and writes a forward file and a matching `.down.sql` file. Review both before `migrate`. Names must start with an ASCII letter and contain at most 64 ASCII letters, digits or underscores. Use an uppercase initial for non-migration generators.

Generated controllers, views, middleware and seeders need explicit wiring. For example, add an action and route in `routes/web.blood`, call `PostController.index(req)` from `dispatch`, then replace the generated response with your model and `post_view`. Add `Audit` to the server's `provide` list to enable its header. Call `seed_post()` from the application seeding path if required. The generated test initially checks route compilation; extend it with HTTP behavior.

## Tests

```sh
blood test -k 'api resource' --show-output
blood test -k 'web account' --show-output
blood test -k 'cache and rate' --show-output
blood test --slowest 3
```

`http.call` exercises routing and middleware without a listening socket. Tests use isolated SQLite databases and read the migration files and `docs/openapi.json` from the workspace. `std.sys.Clock.Test` advances time without sleeping. The account test runs Argon2id and may take several seconds in a development build. The HTTP middleware reads `storage/down` in the working directory. Use a separate development copy if maintenance mode must stay enabled.

For a browser check, use a disposable database and test password. Exercise add, edit, complete, reopen, delete, register, save, remove and sign out. Repeat at 320, 390 and 1280 CSS pixels. Verify keyboard navigation and that literal text such as `<a> & 100%` stays visible as text. Use the [API examples](API.md) to check requests over a real socket.

## Schema changes and recovery

1. Stop writers, including the web server, workers and external scheduled commands. Check `about` to identify the exact database file. Use SQLite's backup facility or a verified offline snapshot that includes any required WAL state. Copying a live main database file alone can lose committed writes.
2. Restore that backup to a separate location. Confirm representative row counts and foreign keys. Keep the original database untouched during rehearsal.
3. Create a new numbered SQL file and matching reverse file. Keep forward files immutable once applied. Review data loss, constraints, defaults, indexes and dependencies.
4. Point `DB_DATABASE` at the **disposable restore**. Run `migrate:status`, `migrate`, `migrate:status`, then `migrate` again. The final run should report zero changes.
5. Only on the disposable restore, after reviewing the reverse SQL, run `migrate:rollback --force`. Verify that just the latest version is pending. Reapply it and compare representative records. A dropped table loses its rows even when recreated.
6. For an existing application, complete the [migration checklist](MIGRATION_CHECKLIST.md). Keep a data restore plan separate from schema reversal.

## Troubleshooting

| Symptom | Action |
| --- | --- |
| Missing Clang, linker or Windows libraries | Check `Get-Command clang`, start an x64 developer shell, and verify the Windows SDK and `LIB`. |
| Pending migration at startup | Check `about`, stop other writers, then run `migrate` against the intended file. |
| `MigrationMismatch` | Recover the original forward file from a trusted revision. Put the change in a new version. Never erase the checksum to silence the error. |
| `Database locked` | Stop the process holding the file before another database command. Use one migrator at a time. |
| `403`, `419` or `503` | Match scheme, hostname and port; reload the form to refresh cookies and CSRF; check `storage/down` and run `up` when appropriate. |
| No notifications after editing | Stop the local server if it holds the database, run `queue:work`, then check `queue:failed` and `notifications:list`. |
| A command exists in source but the executable cannot find it | Rebuild `artisan.exe` or run `artisan.cmd` from source. |
