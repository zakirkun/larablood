# Contributing to LaraBlood

Start with the [development guide](docs/DEVELOPMENT.md) and [roadmap](ROADMAP.md). Use English for code, comments, issue descriptions, documentation, example data, command output and tests.

## Report a bug

Include `blood version`, OS and architecture, the smallest reproducing command or HTTP request, expected behavior, actual output and whether the database was new or upgraded. For migration errors, include `migrate:status` and the affected version. Replace cookies, credentials, tokens, personal data and private paths with safe examples.

Report security issues privately to the maintainers through a private channel available on the repository host. Keep secrets and exploit details out of public issues. This workspace has no designated security mailbox.

## Port a Laravel feature

1. Pick a narrow behavior from the [rewrite guide](docs/LARAVEL_REWRITE.md). Link the upstream Laravel version and documentation. Specify accepted inputs, responses, side effects and failure cases.
2. Add a small test that demonstrates the missing behavior. Prefer `http.call`, `sql.sqlite.Memory`, `std.sys.MemFs` and `std.sys.Clock.Test` over external services.
3. Put reusable behavior in `framework/`. Keep application routes, policies, examples, views and job handlers in the root `app` package. Use native Blood libraries before introducing dependencies.
4. Declare required capabilities and failures explicitly. Bind SQL values, escape HTML through `html` templates, validate external input and keep error details out of HTTP responses. Explain every change to package grants or the lockfile.
5. Add a new migration for schema changes. Keep previously applied forward SQL intact. Test upgrade and rollback against disposable data. Document irreversible operations before requesting review.
6. Run the checks below. Update the reference pages, [changelog](CHANGELOG.md) and roadmap entries affected by the patch.

```sh
blood pkg fetch --frozen
blood check --all-errors
blood test
blood lint
blood build app.main --dev -o artisan
```

Use `-o artisan.exe` on Windows. Run `route:list` when changing routing. For generators, generate into a disposable workspace, compile the output, then confirm a repeated command preserves edits. For UI changes, exercise the form with a keyboard and check narrow and wide screens.

## Review checklist

- [ ] The change has one clear purpose and a reproducible example.
- [ ] Tests cover success, invalid input, access boundaries and relevant recovery paths.
- [ ] New behavior and remaining differences from Laravel are documented.
- [ ] The description lists commands run, results, known limits, schema changes and rollback steps.
- [ ] No `.env`, SQLite data, executables, debug symbols, tokens or generated tool output are included.
- [ ] New or adapted third-party material includes attribution and applicable license notices. Contributions are submitted under the [project license](LICENSE).
