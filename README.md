# LaraBlood

LaraBlood is an experimental web framework written in [Blood](https://blood-lang.org/). It brings Laravel's MVC workflow, named routes, middleware, migrations and Artisan-style commands to a typed Blood workspace. The example application is a shared task board with personal bookmarks and a JSON API.

**Status: local development only.** The manifests declare `0.1.0`. The project runs on Blood `0.0.25`, whose cryptography and TLS are pre-alpha and unaudited. Use disposable data and test passwords. Anyone with access to the local web board can edit or delete shared tasks.

## Run the example

Install Blood `0.0.25` and a native compiler toolchain. Run these commands from the workspace root. See [Development](docs/DEVELOPMENT.md) for Windows setup and troubleshooting.

```sh
blood version
blood pkg fetch --frozen
blood check
blood run app.main -- migrate
blood run app.main -- db:seed
blood run app.main -- serve
```

Open [http://127.0.0.1:8000/](http://127.0.0.1:8000/). Add a task, select its title to edit it, then mark it complete. Open **Saved tasks** to create a local account. Once signed in, open a task and choose **Save to my list**. Other users can still edit the shared task.

On Windows, `./artisan.cmd` runs the same entry point from source. For example:

```powershell
.\artisan.cmd list
.\artisan.cmd route:list
.\artisan.cmd serve --port=8080
```

Stop the server with `Ctrl+C`. Run `blood test` to exercise HTTP, SQLite, sessions, jobs, scheduling and CLI helpers. Run `blood lint` for static checks.

## Find your way around

| Goal | Start here |
| --- | --- |
| Configure the app, add a route or use the CLI | [Framework documentation](docs/README.md) |
| Call the task API with a bearer token | [API reference](docs/API.md) · [OpenAPI 3.1](docs/openapi.json) |
| Build, test or debug the workspace | [Development guide](docs/DEVELOPMENT.md) |
| Understand how a Laravel feature maps to Blood | [Laravel rewrite guide](docs/LARAVEL_REWRITE.md) |
| Move an existing application, including its data | [Migration checklist](docs/MIGRATION_CHECKLIST.md) |
| Check what's implemented and what's missing | [Roadmap](ROADMAP.md) |
| Propose changes or report a bug | [Contributing](CONTRIBUTING.md) |
| Review changes by version | [Changelog](CHANGELOG.md) |

## Workspace

`framework/` contains the reusable `larablood` package. The root `app` package assembles it in [main.blood](main.blood). Start with [routes/web.blood](routes/web.blood) and [routes/api.blood](routes/api.blood), then follow a request into [TaskController](app/Http/Controllers/TaskController.blood), the [Task model](app/Models/Task.blood) and [HTML views](resources/views/tasks.blood).

The workspace uses native Blood packages and SQLite. PHP, Composer and Node.js are unnecessary for running the example. Existing Laravel applications require an explicit port; PHP code, Blade files, Eloquent models and Laravel session cookies cannot run directly here.

## License

LaraBlood is available under the [MIT License](LICENSE). Blood components carry [Anomaly's MIT notice](https://github.com/anomalyco/blood/blob/v0.0.25/LICENSE). The embedded Figtree font has its own [SIL Open Font License](public/OFL.txt). Keep that file with the font. LaraBlood is an independent project inspired by [Laravel](https://laravel.com/).
