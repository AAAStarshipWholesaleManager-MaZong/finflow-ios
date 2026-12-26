# FinFlow Auth Server

Passwordless email authentication for the FinFlow iOS app. A user receives a
six-digit code by email and exchanges it for a seven-day sliding session.

> **Where this fits:** the shipping iOS app talks to the Supabase Auth project
> configured in `FinFlow/Resources/Info.plist`. This self-hosted server is the
> QA/developer fallback used for end-to-end OTP tests on devices and CI; launch
> the app with `FINFLOW_AUTH_BASE_URL=<your https tunnel>` to select it. See
> `docs/GLOBAL_2_1.md` for the full setup.

This service is deliberately small and dependency-free:

- **Node.js 20+ only** — `node:http`, `node:crypto`, `node:fs` and `node:test`.
- **Server-generated codes** — `crypto.randomInt(0, 1_000_000)`, formatted as six
  digits (leading zeroes are kept). No code is ever hardcoded, faked, or returned
  by the API.
- **Hashed at rest** — challenges store an HMAC-SHA256 digest of the code, bound
  to email + mode. Session tokens are 32 random bytes, base64url encoded, and
  only their SHA-256 hashes are stored.
- **Atomic JSON persistence** — state is written to `data/db.json` through a
  unique temp file, `fsync`, and rename, serialized through one in-process write
  queue.
- **Email through Resend**, with a plainly labelled local-development outbox for
  devices/simulators that cannot receive real mail.

The iOS app and git history are untouched by this server addition.

---

## Quick start

Requirements: Node.js 20 or newer. There is nothing to `npm install`.

```bash
cd FinFlow/server
node src/server.js
```

Defaults: `http://127.0.0.1:8787`, data in `server/data/`.

With no email provider configured, code requests return
`503 email_unavailable`. For local simulator/device testing, use the development
outbox. From the FinFlow repository root in PowerShell:

```powershell
cd server
$env:AUTH_DEV_OUTBOX = "1"
node src/server.js
```

Or on macOS/Linux:

```bash
cd FinFlow/server
AUTH_DEV_OUTBOX=1 node src/server.js
```

When `AUTH_DEV_OUTBOX=1`, the server prints a warning at startup and appends a
JSON line to `server/data/outbox.log` for each delivered code:

```json
{"to":"you@example.com","subject":"FinFlow 验证码","text":"...","code":"123456","sentAt":"2026-06-01T12:00:00.000Z"}
```

Read the newest code (PowerShell):

```powershell
Get-Content .\data\outbox.log -Tail 1 | ConvertFrom-Json | Select-Object to, code, sentAt
```

The outbox is a **development-only plaintext mailbox**. It is not an email
provider, it is never selected when Resend is fully configured, and it must not
be enabled on a public server.

For real email, configure both Resend values and a stable secret:

```powershell
$env:RESEND_API_KEY   = "re_xxxxxxxxxxxxxxxxxxxxxxxx"
$env:AUTH_EMAIL_FROM  = "FinFlow <no-reply@your-domain.example>"
$env:AUTH_SECRET      = "use-at-least-32-random-bytes-here"
$env:HOST             = "0.0.0.0"
$env:PORT             = "8787"
node src/server.js
```

`AUTH_EMAIL_FROM` must be a sender that Resend has verified for your account.

Run the test suite (ephemeral ports, temp data directories, fake clock, mocked
Resend; no network access required):

```bash
cd FinFlow/server
node --test
# or: npm test
```

---

## Configuration

The process reads environment variables directly. It does **not** load `.env`
files.

| Variable | Default | Purpose |
| --- | --- | --- |
| `HOST` | `127.0.0.1` | Bind address. Use `0.0.0.0` to reach the server from a physical device on the LAN. |
| `PORT` | `8787` | TCP port. `0` requests an ephemeral port. |
| `DATA_DIR` | `server/data` (relative to this folder) | State, generated secret and dev outbox directory. Relative overrides resolve against the process working directory. |
| `AUTH_SECRET` | generated and persisted | HMAC key for OTP digests. If omitted, 32 random bytes are generated once into `DATA_DIR/.secret` (`0600` where supported). Changing it invalidates all outstanding OTPs. |
| `RESEND_API_KEY` | unset | Resend API key. Must be set together with `AUTH_EMAIL_FROM`. |
| `AUTH_EMAIL_FROM` | unset | Resend `from` value, for example `FinFlow <no-reply@example.com>`. |
| `AUTH_DEV_OUTBOX` | unset | Set exactly to `1` to enable the local file outbox. |
| `AUTH_CODE_TTL_MS` | `600000` | **Test hook.** OTP lifetime. API responses and email text still advertise the public 10-minute policy. |
| `AUTH_SESSION_TTL_MS` | `604800000` | **Test hook.** Inactivity/session lifetime. API responses still advertise 7 days. |
| `AUTH_RESEND_COOLDOWN_MS` | `60000` | **Test hook.** Per email+mode resend cool-down. |
| `AUTH_RATE_LIMIT_MAX` | `30` | OTP send attempts allowed per socket IP per window. |
| `AUTH_RATE_LIMIT_WINDOW_MS` | `3600000` | Rate-limit sliding window. |

The `*_TTL_MS` and cooldown/limit variables exist so tests can exercise expiry
and limits without waiting hours. Clients are still told `expiresIn: 600`,
`resendAfter: 60`, `expiresInDays: 7`; do not use the test overrides to change
the public policy.

Delivery channel selection, in order:

1. Both `RESEND_API_KEY` and `AUTH_EMAIL_FROM` set → Resend HTTP API.
2. Otherwise `AUTH_DEV_OUTBOX=1` → `DATA_DIR/outbox.log`.
3. Otherwise → requests fail with `503 email_unavailable`.

`GET /health` reports `emailConfigured: true` only for real Resend delivery;
the development outbox reports `false`.

---

## State on disk

```
server/data/
├── db.json       # accounts, sessions, challenges (atomic JSON state)
├── .secret       # generated HMAC key when AUTH_SECRET is not set
└── outbox.log    # development-only delivered messages, including plaintext codes
```

`db.json` has the shape `{ "version": 1, "accounts": [], "sessions": [], "challenges": [] }`.
It contains no plaintext OTPs or bearer tokens.

Challenge records contain:

```json
{
  "email": "you@example.com",
  "mode": "signup",
  "codeHash": "<64 hex characters>",
  "expiresAt": "2026-06-01T12:10:00.000Z",
  "createdAt": "2026-06-01T12:00:00.000Z",
  "attempts": 0,
  "accountID": null,
  "nickname": "Ada",
  "lastSentAt": "2026-06-01T12:00:00.000Z",
  "consumed": false,
  "consumedAt": null
}
```

`accountID` is set for `signin`, `change_email` and `delete_account`; `nickname`
is set for `signup`. A successful new request for the same email+mode replaces
the old challenge. If delivery fails or no provider is configured, the previous
challenge for that key is removed and no new usable challenge is stored.

Session records include `id`, `tokenHash`, `accountID`, `createdAt`,
`lastAuthenticatedActivityAt`, `lastSeenAt`, optional `deviceName`/`userAgent`,
and `revokedAt`. `id` is a random opaque 16-character identifier, not derived
from the token.

Operational notes:

- The state file is loaded into memory at startup. Stop the server before
  manually editing `db.json`, then restart it.
- Use **one server process per `DATA_DIR`**. There is no cross-process file lock.
- Reads are lock-free snapshots; writes are serialized and swapped in only after
  the atomic rename succeeds.
- File modes are requested as `0600` for state and secret files, but Windows and
  some filesystems may not implement POSIX modes.
- Expired challenges/sessions are retained for **24 hours** past expiry so that
  verification can still answer `410 code_expired` and authentication can answer
  `401 session_expired`. Cleanup runs on every request and purges records older
  than expiry + 24 hours. Revoked sessions are also purged 24 hours after
  revocation. This is why the required error codes stay accurate instead of
  turning into "not found" immediately.

---

## Email content

Subject for every mode: **`FinFlow 验证码`**.

The plain-text and HTML bodies contain the six-digit code, the sentence
`验证码 10 分钟内有效，请勿将验证码转发给他人。`, and a mode-specific purpose:

| Mode | Purpose sentence |
| --- | --- |
| `signin` | 你正在登录 FinFlow 账户。 |
| `signup` | 你正在创建 FinFlow 账户。 |
| `change_email` | 你正在更换 FinFlow 账户的邮箱地址。 |
| `delete_account` | 你正在确认删除 FinFlow 账户。 |

Resend is called at `POST https://api.resend.com/emails` with
`{ from, to: [email], subject, text, html }`. A provider error or timeout returns
`503 email_send_failed`; missing configuration returns `503 email_unavailable`.
In both failure cases no challenge for that key is left usable.

The API response never contains a code. The only place a plaintext code is
written is the explicit `AUTH_DEV_OUTBOX=1` outbox, plus the email body handed to
Resend.

---

## HTTP conventions

- Base URL in local development: `http://127.0.0.1:8787`.
- Request and response bodies are JSON encoded as UTF-8
  (`Content-Type: application/json; charset=utf-8`).
- Request bodies are limited to **32 KB**. Oversized bodies return
  `413 payload_too_large`.
- `Content-Type: application/json` (or an `+json` type) is required when a
  content type is supplied. A missing header is tolerated for simple local
  clients. Other media types return `415 unsupported_media_type`.
- Malformed JSON returns `400 invalid_json`; a non-object JSON body returns
  `400 invalid_request`.
- Timestamps are ISO 8601 UTC strings with millisecond precision.
- Authenticated endpoints use `Authorization: Bearer <sessionToken>`.
- There are **no CORS headers** and no preflight handling: FinFlow is a native
  client, not a browser API. `OPTIONS` on an existing path returns 405.
- Every response carries `Cache-Control: no-store`, `Pragma: no-cache`,
  `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`,
  `Referrer-Policy: no-referrer`, a restrictive Content-Security-Policy,
  `Permissions-Policy`, COOP/CORP and HSTS headers.

Errors always use this envelope:

```json
{"error":{"code":"resend_cooldown","message":"Please wait before requesting another code.","retryAfter":60}}
```

`retryAfter` is present for 429 responses, and a matching `Retry-After` header is
sent. 401 responses also include `WWW-Authenticate: Bearer realm="finflow-auth"`.
Messages are English; the iOS client displays localized text based on `code`.

### Email normalization

Emails are trimmed, lowercased, and validated as practical ASCII addresses
(local part up to 64 characters, domain labels, total length up to 254). All
lookups and challenge keys use the normalized address. Signup checks existence
against the normalized address too, so `Ada@Example.com` and `ada@example.com`
are the same account.

---

## Endpoints

### `GET /health`

No auth. Response:

```json
{"ok":true,"service":"finflow-auth","emailConfigured":false}
```

### `POST /v1/auth/email/request`

Request:

```json
{"email":"you@example.com","mode":"signup","nickname":"Ada"}
```

`mode` is one of `signin`, `signup`, `change_email`, `delete_account`.

| Mode | Auth required | Recipient | Preconditions |
| --- | --- | --- | --- |
| `signin` | No | Body email | Account must exist; otherwise `404 account_not_found`. |
| `signup` | No | Body email | Account must not exist; otherwise `409 already_registered`. `nickname` is required, trimmed, 1–40 characters. The account is **not** created yet. |
| `change_email` | Yes | Body email (the new address) | New address must not belong to any account, including the current one; otherwise `409 already_registered`. The challenge is bound to the authenticated account. |
| `delete_account` | Yes | Current account email | Body email must equal the authenticated account's current email; otherwise `400 email_mismatch`. The challenge is sent to that current email. |

Other validation: missing/invalid email → `400 invalid_email`; bad mode →
`400 invalid_mode`; signup nickname missing/empty → `400 nickname_required`
(too long/non-string → `invalid_nickname`). For auth-required modes, missing or
invalid bearer auth is checked before email/nickname processing.

On success, a random six-digit code is generated, hashed, and delivered. The
response is exactly:

```json
{"ok":true,"resendAfter":60,"expiresIn":600}
```

No account is created and no code is returned. A successful request replaces any
previous challenge for that email+mode. The resend cool-down (default 60 seconds,
per email+mode) returns `429 resend_cooldown` with `retryAfter`; it is enforced
for the same key even if the previous challenge was consumed or expired. The
server checks cool-down before spending per-IP rate-limit quota.

Per-IP rate limiting defaults to **30 code sends per hour per socket IP**
(`req.socket.remoteAddress`). `X-Forwarded-For` is deliberately not trusted.
Exceeding it returns `429 rate_limited` with `retryAfter`. A restart resets the
in-memory limiter. Delivery failures count against the limiter; requests
rejected by validation or cool-down do not.

### `POST /v1/auth/email/verify`

Request:

```json
{"email":"you@example.com","code":"123456","mode":"signup"}
```

`change_email` and `delete_account` also require the Bearer token of the account
that owns the challenge. Signup and signin bodies may include an optional
`deviceName` (string, trimmed, max 80 characters) to label the new session; it is
stored in `sessions[].deviceName`. The current iOS client does not send it, so
the field is normally `null`.

Verification behavior:

- No challenge for the normalized email+mode → `404 challenge_not_found`.
- Consumed or expired challenge → `410 code_expired`.
- Five or more failed attempts → `429 too_many_attempts`; the counter is
  persisted, and this challenge cannot be used again. Five wrong codes lock it;
  four wrong codes followed by the correct code still succeeds.
- Another wrong code increments `attempts` and returns `400 invalid_code`.
- Codes are compared as HMAC-SHA256 digests with `crypto.timingSafeEqual`.
- A token for `change_email`/`delete_account` whose account does not own the
  challenge gets `403 forbidden`.
- The challenge's code is marked consumed only after a successful state change.

Success outcomes (all HTTP 200):

**signup** — rechecks that the address is still free, creates the account, and
creates a session:

```json
{
  "token": "<43-character opaque bearer token>",
  "account": {
    "id": "<uuid>",
    "email": "you@example.com",
    "nickname": "Ada",
    "emailVerifiedAt": "2026-06-01T12:00:00.000Z",
    "lastEmailVerifiedAt": "2026-06-01T12:00:00.000Z",
    "createdAt": "2026-06-01T12:00:00.000Z",
    "lastAuthenticatedActivityAt": "2026-06-01T12:00:00.000Z",
    "bio": "",
    "birthday": null,
    "country": "",
    "city": "",
    "timezone": null
  },
  "isNewUser": true,
  "expiresInDays": 7
}
```

**signin** — requires the account to still exist, refreshes
`lastAuthenticatedActivityAt` and `lastEmailVerifiedAt`, creates a new session,
and returns the same envelope with `"isNewUser": false`.

**change_email** — changes the account email, sets `emailVerifiedAt` and
`lastEmailVerifiedAt` to now, keeps all existing sessions, and returns:

```json
{"ok":true,"account":{"id":"<uuid>","email":"new@example.com","nickname":"Ada","emailVerifiedAt":"...","lastEmailVerifiedAt":"...","createdAt":"...","lastAuthenticatedActivityAt":"...","bio":"","birthday":null,"country":"","city":"","timezone":null}}
```

Challenges for the old address and pending delete-account challenges for the
account are invalidated. Old addresses return `account_not_found` to signin.

**delete_account** — deletes the account, every session for it, and every
challenge bound to the account or its email, then returns:

```json
{"ok":true,"deleted":true}
```

`DELETE /v1/me` is intentionally not implemented; it returns `405` with
`Allow: GET, PATCH`. Account deletion only happens through this OTP flow.

### Session model

A session is created by a successful signup or signin verification. Session
tokens are 32 random bytes encoded base64url; only their SHA-256 hashes are
persisted. The client sends the raw token as a Bearer token.

Sliding expiry is seven days from `lastAuthenticatedActivityAt` (or
`AUTH_SESSION_TTL_MS` in tests). A session is invalid when
`now - lastAuthenticatedActivityAt > TTL`. Validation happens before any refresh,
so an expired session cannot be revived by calling an endpoint.

Activity handling:

- `GET /v1/auth/session` **always** refreshes `lastAuthenticatedActivityAt`,
  `lastSeenAt`, and the account's `lastAuthenticatedActivityAt`.
- `POST /v1/auth/sessions/touch` always refreshes them as well.
- Other authenticated requests refresh at most once per 60 seconds. `lastSeenAt`
  is updated together with that throttled refresh.
- Signout and session deletion then mark the session revoked; any activity
  refresh performed by authentication is immediately superseded by revocation.

`deviceName` and `userAgent` are stored for the session list / diagnostics;
`userAgent` is truncated to 512 characters. Session IDs are random and are the
only handles used for listing/revocation — the token hash is never exposed.

### `GET /v1/auth/session`

Bearer required. Always refreshes activity. Response:

```json
{
  "account": {"id":"<uuid>","email":"you@example.com","nickname":"Ada","emailVerifiedAt":"...","lastEmailVerifiedAt":"...","createdAt":"...","lastAuthenticatedActivityAt":"...","bio":"","birthday":null,"country":"","city":"","timezone":null},
  "lastAuthenticatedActivityAt": "2026-06-01T12:00:00.000Z",
  "lastEmailVerifiedAt": "2026-06-01T12:00:00.000Z",
  "expiresInDays": 7
}
```

Missing, malformed, unknown, or revoked tokens return `401 unauthorized`; an
otherwise valid session past its inactivity TTL returns `401 session_expired`.

### `POST /v1/auth/signout`

Bearer required. Revokes the current session only. Response: `{"ok":true}`. The
token immediately returns 401 on every authenticated endpoint. Missing, invalid,
revoked, or expired tokens return 401.

### `GET /v1/auth/sessions`

Bearer required. Returns active, non-revoked sessions belonging to the token's
account, newest first:

```json
{
  "sessions": [
    {
      "id": "A1b2C3d4E5f6G7h8",
      "createdAt": "2026-06-01T12:00:00.000Z",
      "lastAuthenticatedActivityAt": "2026-06-01T12:00:00.000Z",
      "lastSeenAt": "2026-06-01T12:00:00.000Z",
      "deviceName": null,
      "current": true,
      "revoked": false
    }
  ]
}
```

Expired and revoked sessions are omitted. `userAgent` is stored but not returned
by this endpoint.

### `DELETE /v1/auth/sessions/:id`

Bearer required. Revokes the session with that opaque `id` if it belongs to the
same account. Response: `{"ok":true}`. Revoking the current session invalidates
the caller's token immediately. Unknown ids, already-revoked ids, and ids owned
by another account all return `404 session_not_found` (ownership is not leaked).
Missing or invalid auth returns 401 before the id is considered.

### `POST /v1/auth/sessions/touch`

Bearer required, no body. Always refreshes activity and returns:

```json
{"ok":true,"lastAuthenticatedActivityAt":"2026-06-01T12:00:00.000Z"}
```

### `GET /v1/me`

Bearer required. Returns `{"account":{...}}`.

### `PATCH /v1/me`

Bearer required. Body may contain any subset of:

| Field | Validation |
| --- | --- |
| `nickname` | Required non-empty if present; trimmed; 1–40 characters. |
| `bio` | String, max 300 characters. Empty is allowed; content is preserved. |
| `birthday` | `YYYY-MM-DD` real calendar date, or `null`. Leap days are accepted. |
| `country` | String, max 60 characters. |
| `city` | String, max 80 characters. |
| `timezone` | Valid IANA time zone understood by Node's `Intl.DateTimeFormat`, or `null`. |

`email` and `role` are rejected with `400 immutable_field`. Other unknown fields
are rejected with `400 unknown_field`. An empty object is valid and returns the
account unchanged. Validation is atomic: an invalid field in a mixed request
does not apply any of the valid fields. Returns `{"account":{...}}`.

Character limits count Unicode code points, so a CJK character or emoji counts
as one user-visible character.

---

## Error codes

| HTTP | `error.code` | When |
| --- | --- | --- |
| 400 | `invalid_json` | Missing, non-UTF-8, or malformed JSON body. |
| 400 | `invalid_request` | JSON body is valid but not an object. |
| 400 | `invalid_email` | Email is missing or not a valid address. |
| 400 | `invalid_mode` | Mode is missing or not one of the four supported values. |
| 400 | `nickname_required` | Signup nickname missing/blank (also empty PATCH nickname). |
| 400 | `invalid_nickname` | Nickname not a string or longer than 40 characters. |
| 400 | `invalid_device_name` | Optional verify `deviceName` is invalid or too long. |
| 400 | `invalid_code` | Wrong or missing code, or a delete code no longer matches the account email. |
| 400 | `email_mismatch` | `delete_account` request body email differs from the current account email. |
| 400 | `immutable_field` | PATCH tried to change `email` or `role`. |
| 400 | `unknown_field` | PATCH contains an unsupported field. |
| 400 | `invalid_bio`, `invalid_birthday`, `invalid_country`, `invalid_city`, `invalid_timezone` | Field-specific PATCH validation failure. |
| 401 | `unauthorized` | Missing/malformed/unknown/revoked bearer token. |
| 401 | `session_expired` | Valid session token past the sliding inactivity TTL. |
| 403 | `forbidden` | Verification token's account does not own the challenge. |
| 404 | `account_not_found` | Signin request/verification for an unregistered address. |
| 404 | `challenge_not_found` | No challenge for email+mode (including after retention cleanup). |
| 404 | `session_not_found` | Unknown, revoked, expired, or cross-account session id. |
| 404 | `not_found` | Unknown route. |
| 405 | `method_not_allowed` | Known route, unsupported method (including `DELETE /v1/me`). `Allow` is set. |
| 409 | `already_registered` | Signup email already exists, or change_email target already belongs to an account. |
| 410 | `code_expired` | Challenge expired or already consumed. |
| 413 | `payload_too_large` | Body exceeds 32 KB. |
| 415 | `unsupported_media_type` | Supplied Content-Type is not JSON. |
| 429 | `resend_cooldown` | Same email+mode requested again inside the cool-down. |
| 429 | `too_many_attempts` | Five failed code attempts; challenge is locked. |
| 429 | `rate_limited` | Per-IP send limit exceeded. |
| 500 | `internal_error` | Unexpected server/storage failure (details are not exposed). |
| 503 | `email_unavailable` | No delivery provider configured. |
| 503 | `email_send_failed` | Resend/outbox delivery failed. |

`retryAfter` (seconds) is included inside `error` for 429 responses. 404/405
responses and errors detected before the request body is consumed (413/415) set
`Connection: close`; normal JSON endpoints support keep-alive.

---

## FinFlow iOS base URL configuration

The iOS client resolves its auth base URL in this order (see
`FinFlow/App/FinFlowAuthService.swift`):

1. DEBUG only: environment variable `FINFLOW_AUTH_BASE_URL`.
2. `UserDefaults` key `finflow.authBaseURL`.
3. `Info.plist` key `FinFlowAuthBaseURL`.

The checked-in `FinFlow/Resources/Info.plist` contains an **empty**
`FinFlowAuthBaseURL` placeholder and sets `NSAllowsLocalNetworking` to true. An
empty value means the client is not configured, so the build/launch must supply
a real value through one of the mechanisms above. This server change did not
modify the iOS target or `Info.plist`.

**Simulator (recommended local setup)**

- Run this server with the default `HOST=127.0.0.1`, `PORT=8787`, and
  `AUTH_DEV_OUTBOX=1`.
- Point the client at `http://127.0.0.1:8787/`.
- Easiest DEBUG setup: add `FINFLOW_AUTH_BASE_URL` =
  `http://127.0.0.1:8787/` to the Xcode scheme's Run environment variables.
- For non-DEBUG builds, set `FinFlowAuthBaseURL` to the same value in the
  Info.plist/build settings. Keep the trailing slash.

**Physical iPhone/iPad**

- `127.0.0.1` on the device is the device itself, not the Mac. Start the server
  with `HOST=0.0.0.0` so it listens on the LAN interface.
- Use `http://<Mac-LAN-IP>:8787/` as the base URL, for example
  `http://192.168.1.20:8787/`. The phone and Mac must be on the same network and
  the Mac firewall must allow the port.
- For anything beyond local testing, prefer HTTPS: terminate TLS at a reverse
  proxy or tunnel (Caddy, nginx, Cloudflare Tunnel, etc.) and use its `https://`
  URL. The Node process itself serves plain HTTP and is intended to sit behind
  such a proxy in production.
- iOS ATS/local-network policy is an iOS-side concern. The current Info.plist
  enables local networking; if a raw-HTTP LAN connection is blocked, use HTTPS or
  adjust the iOS target's ATS/local-network settings. Those files are outside
  `server/` and were not changed here.

The current iOS client's verify request does not include `deviceName`; session
list rows therefore normally carry `null` and the app falls back to a generic
device label. The server already accepts an optional `deviceName` field on
signup/signin verification if the client later wants named sessions.

---

## Suggested CI step

No GitHub Actions workflow was added or modified by this change. If a workflow
should exercise the server, add a Node 20 job step equivalent to:

```yaml
- uses: actions/setup-node@v4
  with:
    node-version: '20'
- name: FinFlow auth server tests
  working-directory: server
  run: node --test
```

The tests use `mkdtemp`, ephemeral ports, a fake clock, an in-process mock for
Resend, and never require email or network access.

---

## Operational notes and non-goals

- This is a single-process service keyed by a single `DATA_DIR`. Horizontal
  scaling would need shared storage and a shared rate limiter.
- The per-IP rate limiter is in memory and resets on restart. It intentionally
  ignores `X-Forwarded-For`; put a rate-limiting reverse proxy in front if the
  service is exposed beyond a trusted network.
- The server does not terminate TLS, send through SMTP, manage bounces, or store
  email delivery receipts.
- No CORS is enabled by design.
- The dev outbox must never be enabled in production. The generated HMAC secret
  and `db.json` are server secrets-equivalent material and should be backed up and
  access-controlled accordingly.
- Emails are the only OTP delivery path. There is no debug endpoint, fixed code,
  or authentication bypass.
