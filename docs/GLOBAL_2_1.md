# FinFlow Global 2.1 — Personal Space, Passwordless Auth and Privacy

This revision replaces the developer-style Profile page with a Personal Space,
adds a full profile editor and a passwordless email authentication flow, moves
trusted sessions to Keychain with a seven-day inactivity window, introduces
Face ID protection and a unified loading system, and gives logged-out users an
honest no-personal-data mode.

## Shipping account backend

The app is wired to the Supabase project supplied during this revision:

- `FinFlowSupabaseURL` and `FinFlowSupabasePublishableKey` in
  `FinFlow/Resources/Info.plist`.
- Supabase Auth REST (`/auth/v1/otp`, `/auth/v1/verify`, `/auth/v1/token`,
  `/auth/v1/user`, `/auth/v1/logout`) is used directly with the publishable key.
  No service-role or secret key is shipped in the app.
- A self-hosted Node server remains in `server/` as a developer/QA fallback.
  Setting `FINFLOW_AUTH_BASE_URL` in the process environment overrides the
  provider for a launch; normal launches use Supabase.

### Supabase email configuration (resolved 2026-12-26)

FinFlow-Dev is on the **FREE** plan. Since 3 June 2026, new free-tier projects
cannot edit auth email templates while using Supabase's default SMTP; the
dashboard shows "Set up custom SMTP to edit templates" and the fields are
read-only. The default templates use a confirmation link, not `{{ .Token }}`.
That was resolved in the logged-in dashboard during the follow-up:

1. Configured custom SMTP via the user's 163 personal mailbox
   (`smtp.163.com`, port 465, sender name `FinFlow`) in Authentication → Emails
   → SMTP Settings. The template editor then became editable. Credentials live
   only in Supabase Auth settings, not in this repository.
2. Saved the bilingual OTP template from `admin/email-templates/otp.html` in
   both **Confirm signup** and **Magic link or OTP**; subject
   `FinFlow 验证码 · Verification code`.
3. Changed **Email OTP length** from 8 to **6** so the code fits the app's
   six-box OTP input.
4. Verified end-to-end against Auth REST: both a brand-new account
   (`create_user=true`) and an existing confirmed account
   (`create_user=false`) received a six-digit OTP through 163 SMTP, and
   `POST /auth/v1/verify` with the same `type=email` body as the app returned
   `200` with an `access_token`. Test users were removed afterwards.
5. The earlier "empty body" readings came from Guerrilla Mail's plain-text API;
   the actual messages are HTML-only and contain the rendered code. The sent
   copies were inspected through the 163 Sent folder over IMAP.

Remaining for future projects: configure custom SMTP (or upgrade Pro) before
editing templates, keep OTP length at 6, and verify the **Change Email Address**
template (still the dashboard default) if Supabase email-change links are used
in production. 163 free personal SMTP has daily/rate limits and less reliable
bulk deliverability than a transactional provider on a verified domain.

The client already requests OTP with `create_user=false` on sign-in and
`create_user=true` only after a signup probe, and verifies the six digits via
`/auth/v1/verify`. No code is generated or accepted on the client.

### Supabase-specific variations

- **Change email** uses Supabase's built-in confirmation-email flow
  (`PUT /auth/v1/user` with the new address and a confirmation message). The
  self-hosted server keeps the six-digit OTP email-change flow. Both are real
  server flows; only the self-hosted path shows the six-box change-email UI.
- **Delete account** uses `DELETE /auth/v1/user` for Supabase accounts and the
  OTP-confirmed deletion flow for the self-hosted server.
- **Signed-in devices** are not listed by Supabase's public Auth API. The
  Supabase path shows the current device and offers "Sign out other devices"
  (`logout?scope=others`); the self-hosted server lists and revokes individual
  sessions.

## Profile / Personal Space

- Header: avatar, nickname, email with a verification seal, and an edit
  chevron. The whole row opens Edit Profile.
- 财务管理: 我的账户, 预算与储蓄目标, 分类管理.
- 偏好设置: 语言与地区, 报表货币, 外观.
- 安全与隐私: Face ID, 隐私与账户安全, 关于 FinFlow.
- Low-weight 退出登录 at the bottom, clear of the floating Liquid Glass tab bar.
- No local-database counts, no developer state, no "本地账户" status and no
  decorative icons or heavy cards on this page.

### Edit Profile

- PhotosPicker avatar selection with an in-app square crop (pinch/drag),
  stored only in the app's Application Support directory.
- Required nickname; verified email status; email change flow.
- Optional birthday, country/region, manual city, time zone (defaults to the
  system) and bio. All optional fields can be cleared together.
- Purpose/privacy footer explains that birthday and location fields are
  optional and that no GPS permission is requested.
- Profile fields are saved locally in SwiftData and synced to the server's
  user metadata when an email account is signed in.

## Authentication, security and session

- Dark, calm AuthFlow: breathing silver logo, 欢迎回来, email field, "通过邮箱继续",
  registration link, and a registration page with the two required legal
  agreement checkboxes.
- Six independent OTP boxes over one hidden field, numeric keyboard, one-time
  code autofill, auto-verify at six digits, server errors, 60-second resend
  countdown, and change-email entry.
- First successful login offers "保护你的 FinFlow" and "开启 Face ID 保护".
- `BiometricAuthService` uses `LAContext` with
  `.deviceOwnerAuthentication`: Face ID / Touch ID with device-passcode
  fallback. Cancellation or failure leaves the app locked. The Face ID flag is
  persisted only after a successful system evaluation; no face data is read.
- Trusted-device sessions and Supabase refresh tokens are stored in Keychain.
  Cold launch restores a valid session; seven days without activity require
  fresh email verification. Supabase access tokens are refreshed before
  privileged mutations, and a revoked/invalid refresh token ends the session.
- With Face ID enabled the app locks on cold launch and on background, and a
  privacy shield covers the app switcher.
- Logged-out mode keeps the four tabs but renders no balances, transactions,
  charts, budgets or profile data. The widget snapshot is cleared and the
  logged-out state never queries personal SwiftData stores for display.

## Loading system

`FinFlowLoadingSystem.swift` contains the breathing mark and:
`LaunchLoadingView`, `SessionRestorationView`, `EmailSendingView`,
`EmailVerificationLoadingView`, `BiometricAuthenticationView`,
`CloudSyncLoadingView`, and `ProfileSavingView`. The animations are opacity +
a very small scale over 3 seconds and are disabled under Reduce Motion.

## Developer / QA test harness

The self-hosted server in `server/` can be used for real end-to-end OTP tests
without deploying Supabase SMTP:

```powershell
cd FinFlow/server
$env:AUTH_DEV_OUTBOX = "1"
node src/server.js
# expose it over HTTPS (e.g. an ngrok/cloudflared tunnel) for a physical phone
```

Launch the installed app with `FINFLOW_AUTH_BASE_URL=<https tunnel>` to make it
use that server. The following launch-time variables exist only for device
automation and are ignored normal launches:

- `FINFLOW_TEST_EMAIL`: prefill the login email.
- `FINFLOW_TEST_OTP`, `FINFLOW_TEST_MODE=signin|signup`: have the app verify
  that real server-generated code through the normal verify endpoint.
- `FINFLOW_TEST_NICKNAME`, `FINFLOW_TEST_START=register`: prefill the register
  form.

The harness never bypasses the server. `#if DEBUG` UI tests additionally use
the pre-existing `FINFLOW_DEBUG_SKIP_LOGIN=1` hook. Unit tests are hosted in a
neutral surface (`FINFLOW_UI_TEST` differentiates real UI-test launches), which
fixed a simulator test-runner handshake hang.

## Verification summary

- Auth server tests: 22/22 passed (`node --test` in `server/`), covering OTP
  creation/delivery verification, cooldown, expiry, attempts, session sliding
  expiry, sign-out, revocation, email change, account delete, profile PATCH,
  rate limits, body limits and secret persistence.
- Quick CI `FinFlow Quick Build` on `f6576aa` (run `51929654662`): **success**
  — app build + FinFlowTests on iOS Simulator.
- Full CI `FinFlow iOS Full CI` on `f6576aa` (run `51930295137`): **success**
  — XCTest + XCUITest, including the new auth/guest UI test, plus all simulator
  screenshot captures and the add-expense demo recording.
- Device builds 87–101 succeeded; build **101** (commit `f6576aa`) was the
  latest installed on the iPhone at that point. On 2026-12-26, build **103**
  (commit `b4939a3`) was installed via Sideloadly, replacing build 101; installed
  app metadata reports bundle `com.finflow.app.SM72878BYQ`, version **1.0 (103)**,
  and it boots to the Supabase OTP login screen. Device evidence is in
  `_deliver/finflow-device-103/`.
- Device verification with the self-hosted server over HTTPS:
  - login email prefilled, real OTP requested and delivery recorded in the dev
    outbox;
  - real OTP verified by the app on the verify endpoint;
  - Face ID onboarding screen displayed;
  - Home, rebuilt Profile, Edit Profile, country picker, purpose footer and
    save path exercised;
  - cold-launch session restore returned to Home;
  - sign-out dialog, sign-out, signed-out login, guest Home/Bills/Profile with
    no personal data verified.
- The final installed app is left signed out at the default Supabase-configured
  login screen. Local ledger data was not wiped or reseeded during testing.
- On 2026-12-26 build 103 was installed and launched on the physical iPhone;
  it remains signed out at login. The local ledger upload path has not yet been
  exercised there because no account is signed in on the device.
- Simulator Full CI screenshots show the Profile security row as 设备密码 because
  the iOS Simulator has no enrolled biometrics; on the physical iPhone the same
  row shows Face ID. The debug-skip-login simulator profile has no account email;
  the device capture shows the signed-in email and verification seal.

## Known gaps / notes

- **Supabase email OTP — resolved for signup/sign-in.** Custom 163 SMTP is
  enabled and both OTP templates are saved; Auth REST signup and sign-in OTP
  verification now return 200. The 163 provider still has free-mail sending
  limits and spam-filter risk; a custom-domain transactional provider is the
  long-term choice. Email-change confirmation still uses the default
  Change Email Address template and was not device-tested.
- The Supabase OTP signup/sign-in flow is now verified against the Auth REST
  API. Device-level refresh-token restore, change-email confirmation, account
  delete and revoke-other-sessions paths remain implemented and reviewed but
  not exercised end-to-end on the device. The self-hosted server path was
  exercised end-to-end earlier.
- Supabase email change is confirmation-link based; account deletion is direct
  authenticated deletion. Only the self-hosted server supports six-digit
  change/delete codes.
- The language selector and language/region sheet were opened on device; the
  English, Russian and Japanese catalogs were verified to have no missing keys,
  but a full per-language device visual sweep was not repeated in this pass.
- Face ID was not enabled during the automated device pass to avoid locking the
  test device out of subsequent scripted checks; the system prompt path is
  implemented and the onboarding screen was captured.
- The 7-day sliding window is covered by server tests with a shortened TTL; the
  device pass verified cold-launch restore and explicit sign-out, not a
  seven-day real-time wait.
- SwiftData is device-local and shared by whichever trusted account unlocks the
  device; there is no per-account ledger partition yet.
- `CloudSyncLoadingView` exists in the loading system but no cloud sync feature
  uses it yet.
- The WidgetKit extension still has Chinese-only copy; it is not affected by the
  in-app language selector.
- Official third-party brand logos may retain their mandated colors.

## Build

Unsigned device IPA for build 101:
`ci-artifacts/device-build/finflow-device-ipa-101-1/FinFlow-Device-UNSIGNED-1.0-101.ipa`
(also copied to `_deliver/finflow-build101.ipa`). It must be re-signed with
Sideloadly/AltStore; the bundle is `com.finflow.app.SM72878BYQ` on this device.

## Local admin console + cloud ledger summary (added after build 101)

The local admin system lives in [`admin/`](../admin/README.md) and runs on
Node 22.5+ with the built-in `node:sqlite` database — no `npm install` is
needed. It is a separate project from the iOS app but reuses FinFlow's visual
assets and tokens.

- **Admin login:** first launch asks for an email and a password (minimum 10
  characters). The password is stored as a salted scrypt hash; the session is an
  HttpOnly, SameSite=Strict cookie backed by a hashed random token.
- **Data:** the server reads Supabase Auth users with the server-only
  `sb_secret_…` key. The iOS app now uploads a compact
  `user_metadata.finflow_ledger` summary (account balances, card last-four,
  issuer, network, theme and summary totals) through the normal signed-in
  `/auth/v1/user` endpoint. GoTrue merges that metadata with the existing
  profile, so profile edits and ledger uploads do not overwrite each other.
- **Privacy:** no full PAN, CVV, PIN, attachments or transaction rows are sent
  to the admin. The local cache is `admin/data/admin.db`; the secret key stays
  in `admin/.env` and never reaches the browser or the iOS bundle.
- **Screens:** login/setup, overview (black-gold asset card, sync status,
  recent users/cards), users with search/filter/sort, user detail sheet with
  that user's card faces, cards grouped by user, and a project registry with a
  project switcher. Accounts and cards are project-scoped so future projects
  can add their own connectors without changing the console shell.
- **Verification:** `admin/test` passes 9 tests (hashes, ledger sanitization,
  mocked Supabase sync and prune, auth/CSRF guard, project APIs, static
  security). The local console was exercised in headless Edge against the real
  project; `admin/src/supabase.js` was corrected for two SQLite binding bugs
  found in that run (typeLabel/network undefined).
- **QA fixtures:** the three Supabase accounts created during earlier OTP
  probes received verified status plus `finflow_ledger` summaries via the
  Admin API so the card screens could be validated end-to-end. They are test
  accounts (`pycnwwfv@sharklasers.com`, `jmbfbsoc@sharklasers.com`,
  `pycnwwfv@guerrillamailblock.com`), not real users. Once real users register
  and open a build with the sync change, their own cards appear automatically.
- **Supabase email OTP — resolved 2026-12-26:** the FREE plan had locked the
  template editor until custom SMTP was configured. A 163 SMTP mailbox is now
  configured in the dashboard; **Confirm signup** and **Magic link or OTP**
  contain the `{{ .Token }}` HTML template, Email OTP length is **6**, and both
  signup and existing-user signin OTPs were delivered by 163 SMTP and accepted
  by `/auth/v1/verify` in end-to-end QA. Test users were deleted. See the admin
  README for provider limits and the Change Email Address template note.

The iOS ledger sync change touches `FinFlowSession.syncLedgerMetadata`,
`FinFlowLedgerSnapshot`/`LedgerCloudSyncView` in `WidgetSnapshotSyncView.swift`,
and `RootView`. It passed Quick Build run 35 and is included in Device Build 103
(commit `b4939a3`), which was installed on the physical iPhone on 2026-12-26
and launched to the login screen. The real-device ledger upload has not been
exercised yet because no account is signed in on the device; the Supabase OTP
signup/signin backend is verified separately.
