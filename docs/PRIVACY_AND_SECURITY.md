# FinFlow Privacy & Security

FinFlow is a local-first personal-finance app. This document describes what data it handles, where it goes, and the platform boundaries it respects.

## Data stored on device

Stored in SwiftData (per-account stores under Application Support):

- Accounts (name, type, balances, bank/card presentation metadata, last four digits, calibration time, data source).
- Transactions and transfers (amount, kind, date, note, tags, category, account, optional attachment).
- Categories, budgets, savings goals, user profile and avatar filename.
- Auto-record metadata: card tail mappings, import batches, pending items, balance adjustments, parser templates, screenshot parse records (image hash + redacted OCR text).

Raw bill CSV files, original SMS text and original screenshots are not retained by the app; only redacted text, hashes, parsed fields and counts are stored where needed.

## Account session & authentication

- Supabase Auth handles email OTP and password sign-in.
- Access/refresh tokens and the local session record are stored in the **Keychain**.
- Face ID / Touch ID / device passcode prompts use `LocalAuthentication`'s `.deviceOwnerAuthentication`; biometric data never leaves the Secure Enclave and is never stored by FinFlow.
- Guest mode uses a separate in-memory SwiftData container and never queries a signed-in account's store.

## Per-account isolation

Each email account gets a store under `Application Support/FinFlow/Accounts/<account-id>.store`. The legacy main store is kept for old local accounts but is not read by email accounts. On first creation, an account store may hydrate a compact ledger summary returned for that account's own metadata.

## Cloud metadata

- Supabase Auth `user_metadata.finflow_ledger` may contain a compact summary (accounts/card presentation metadata + totals) used for the optional local admin console and hydration.
- Full transaction rows, attachments, raw bill files, SMS text and screenshots are **not** uploaded by this repository's app code.
- The admin console is an optional local tool in `admin/` and uses server-side keys from local environment variables; no secrets are committed.

## Auto-record platform boundaries

| Source | How FinFlow receives it | What FinFlow does NOT do |
| --- | --- | --- |
| Bank SMS | User-configured Shortcuts automation forwards SMS text to `ImportBankSMSIntent`, or user pastes text | Does not read the iOS SMS inbox or run silently in the background |
| WeChat / Alipay | User exports official CSV bill and picks it in-app; or user shares a payment result screenshot manually / via Shortcuts | No private APIs, no background sync, no personal bill API scraping |
| Notifications (iOS 27+) | Optional user-configured "when notification received" automation forwarding text | Not a guaranteed/only data source; may miss entries; bill import is the completeness fallback |
| Screenshots | User-configured screenshot automation or manual Shortcut sends `IntentFile` | Does not scan the photo library without permission; original image is not uploaded |

All automation toggles are user-controlled and revocable. Turning off automatic recording stops new automatic writes; existing ledger data is unaffected.

## Live Activity

- Live Activity shows only a title, subtitle, amount text and phase; no personal identifiers beyond the account name and merchant already on screen.
- Activities expire after a short stale window. Background updates over APNs are not implemented; without the app running updates stop (open the app to refresh).
- No data is collected through the Live Activity.

## Permissions

- Camera / photo library: receipt scanning and optional transaction attachment / profile background.
- Face ID: app lock via LocalAuthentication.
- Network: Supabase Auth only (and optional local auth server for CI).

## Deletion

- Deleting a transaction/account removes it from the local store (with confirmation where cascade rules apply).
- Deleting an account removes its SwiftData store references; local app data can be removed by deleting the app.
- Server account deletion (`DELETE /auth/v1/user`) is available in Account Security; local session is cleared.
- Imported bill raw files are never persisted; clearing import batches is on the roadmap UI.

## Responsible disclosure

If you find a security issue, please open a private security advisory or contact the repository owner rather than filing a public issue with exploit details.
