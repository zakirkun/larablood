# Task API

[Project home](../README.md) · [Framework documentation](README.md) · [OpenAPI contract](openapi.json) · [HTTP tests](../tests/http_tests.blood)

The example exposes six authenticated operations under `http://127.0.0.1:8000/api/tasks`. All tokens see the same task collection. The server binds to loopback. Use local test data only.

## Try a complete request sequence

Run this from PowerShell in the workspace root. Only the token digest is stored. Capture the token once; keep it out of source files and logs. Use a unique token name. A token expires after 24 hours.

```powershell
.\artisan.cmd migrate
$token = (.\artisan.cmd token:create api-demo).Trim()
$headers = @{ Authorization = "Bearer $token" }
$base = 'http://127.0.0.1:8000/api/tasks'
```

In a second terminal using the same `DB_DATABASE`, run `./artisan.cmd serve`. Return to the first shell:

```powershell
$task = Invoke-RestMethod $base -Method Post -Headers $headers -ContentType 'application/json' -Body '{"title":"Review the migration plan"}'
$item = "$base/$($task.id)"
Invoke-RestMethod "${base}?done=0&page=1&per_page=10" -Headers $headers
Invoke-RestMethod $item -Headers $headers
Invoke-RestMethod $item -Method Patch -Headers $headers -ContentType 'application/json' -Body '{"done":true}'
Invoke-RestMethod $item -Method Put -Headers $headers -ContentType 'application/json' -Body '{"title":"Review complete","done":true}'
Invoke-RestMethod $item -Method Delete -Headers $headers
```

Stop the server before issuing database commands if the database is locked. Revoke the token and clear the local variables:

```powershell
.\artisan.cmd token:revoke api-demo
Remove-Variable token, headers
```

## Request contract

- Send `Authorization: Bearer <token>` on every API request. A web login or CSRF cookie does not authorize the API. The CLI issues tokens independent of account identity.
- For `POST`, `PUT` and `PATCH`, use `Content-Type: application/json`. Maximum request body: 65,536 bytes. Use the configured loopback hostname and port; if `Origin` is present, it must match `http://` plus `Host`.
- Each valid token can make 60 requests per UTC minute, across all API routes. Invalid payloads still consume quota after authentication. Wait for `Retry-After` seconds on `429`.
- `{id}` is a positive signed 64-bit integer. Invalid, out-of-range or missing task IDs return `404` on item routes. Use the ID or `Location` returned from creation.

| Method | Path | Input | Success |
| --- | --- | --- | --- |
| `GET` | `/api/tasks` | Optional `page`, `per_page`, `done` | `200` paginated collection, newest ID first |
| `POST` | `/api/tasks` | Required `title`; optional `done` defaults to `false` | `201` task and relative `Location` |
| `GET` | `/api/tasks/{id}` | None | `200` task |
| `PUT` | `/api/tasks/{id}` | Both `title` and `done` | `200` updated task |
| `PATCH` | `/api/tasks/{id}` | `title`, `done` or both | `200` updated task; omitted values preserved |
| `DELETE` | `/api/tasks/{id}` | None | `204` empty body; repeating the delete returns `404` |

Write only `title` and `done`. The server chooses IDs and timestamps. `title` is trimmed and must contain 1–120 Unicode characters, with no ASCII control characters. `done` is a JSON boolean. The input decoder treats `null` like an absent optional field. Send a real value to change a field. An empty patch fails validation. Every successful write enqueues a task event in its database transaction.

### Collection filters

| Query field | Default | Accepted values |
| --- | --- | --- |
| `page` | `1` | Integer from `1` to `1000000` |
| `per_page` | `15` | Integer from `1` to `100` |
| `done` | All tasks | `true`, `false`, `1`, `0`; boolean words are case-insensitive. An empty value includes all tasks. |

`total` counts all matches before pagination. A page beyond the final result returns `data: []`. Example `GET /api/tasks?per_page=1&done=0` after adding one task to the three seeded tasks:

```json
{
  "data": [
    {
      "id": 4,
      "title": "Review the migration plan",
      "done": false,
      "created_at": "2026-12-29 08:05:51",
      "updated_at": "2026-12-29 08:05:51"
    }
  ],
  "current_page": 1,
  "per_page": 1,
  "total": 4
}
```

Single-item operations return the task object directly. Timestamps are SQLite UTC text with second precision. Two updates within the same second can have identical timestamps.

## Errors

Inspect both status and media type. A missing or expired token returns `401`, `WWW-Authenticate: Bearer` and:

```json
{"code":"unauthorized","message":"Unauthorized"}
```

Posting `{"title":" "}` returns `422` and:

```json
{"message":"The title field is required.","errors":{"title":["The title field is required."]}}
```

| Status | Interpretation |
| --- | --- |
| `400` | Malformed request or input encoding. |
| `401` | Missing, invalid, revoked or expired bearer token. |
| `403` | Host or origin rejected. |
| `404` / `405` | Unknown path or record / unsupported method. |
| `409` | Database constraint conflict. |
| `413` / `415` | Body too large / unsupported media type. The server can reject oversized input before application middleware. |
| `422` | Invalid field, filter, page or JSON. JSON decoding failures use `application/problem+json`; plain status errors use `code` and `message`. |
| `429` | Quota exhausted. Respect `Retry-After`. |
| `500` / `503` | Unexpected failure / maintenance mode or temporary database contention. Check stderr. Avoid blindly replaying non-idempotent writes. |

## Machine-readable contract

[openapi.json](openapi.json) describes the example's request and response schemas, query parameters, authentication and common errors. `blood run app.main -- openapi` independently exports route metadata from the live router: operations, path parameters, success statuses and bearer scheme. Run `blood test -k 'documented OpenAPI'` to check the operation IDs, success statuses, version and security requirements against this contract. Review body schemas whenever the input or model changes. Use `route:list` to inspect web routes as well.

`GET /up` is a separate public health check. It returns `200` with JSON `"ok"` when available and `503` in maintenance mode. It does not test worker availability.
