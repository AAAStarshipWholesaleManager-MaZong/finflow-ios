# FinFlow Build & Test Guide

How to clone, build, run and test the **FinFlow** native iOS personal-finance app.

## Requirements

- macOS with **Xcode 26+** recommended (project uses iOS 26 Liquid Glass APIs with iOS 17 fallbacks; Swift 5).
- Xcode command-line tools (`xcode-select --install`).
- Optional: a Supabase project for real email auth.
- Optional: a connected iPhone for device builds (unsigned CI IPA requires local re-signing).

## Clone

```bash
git clone https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios.git
cd finflow-ios
open FinFlow.xcodeproj
```

## Configure Supabase Auth

The app reads its auth backend from `FinFlow/Resources/Info.plist`:

```xml
<key>FinFlowSupabaseURL</key>
<string>https://your-project.supabase.co</string>
<key>FinFlowSupabasePublishableKey</key>
<string>your-publishable-key</string>
```

You can also pass launch environment variables:

- `FINFLOW_SUPABASE_URL`
- `FINFLOW_SUPABASE_KEY`

For a self-hosted test server, set `FINFLOW_AUTH_BASE_URL` (used by CI tests).

Recommended Supabase project settings:

1. Auth → Providers → Email enabled.
2. Auth → Email Templates: customize the OTP template (see `admin/email-templates/otp.html`).
3. Auth → URL Configuration / OTP length 6, expiry 10 minutes (defaults).
4. To test registration, configure custom SMTP or use Supabase's built-in email for a low-volume account.
5. For password sign-in, accounts created through FinFlow registration set a password; older code-only accounts are guided to set one after verifying a code.

Without Supabase config, the auth screen shows a configuration message; guest browsing can still be used for UI work.

## Run on simulator / device

1. Open `FinFlow.xcodeproj`.
2. Select scheme **FinFlow**.
3. Choose an iPhone simulator (iOS 17+) or device.
4. Set your Team under Signing & Capabilities; change bundle id if needed.
5. Press Run (⌘R).

Widget/Live Activity extension **FinFlowWidgets** is embedded automatically.

## Tests

### Unit tests

```bash
xcodebuild test \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:FinFlowTests
```

Covers:

- `FinanceCalculator` balances, summaries, budgets, goals, trends.
- Card presentation, issuer registry and brand card themes.
- Ledger snapshot encoding/decoding.
- Payment parser tests (WeChat/Alipay/bank text).
- `AutoRecordModuleTests`: same-bank two-card tail routing, missing/unknown tail pending, SMS idempotency, CSV preview/repeat import dedupe, order text parsing, invalid screenshot pending + dedupe, balance calibration, automation-off.

### UI tests

```bash
xcodebuild test \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:FinFlowUITests
```

UI tests launch with `FINFLOW_UI_TEST=1` and exercise auth landing, guest mode, quick actions and navigation. Some UI tests require the network/auth harness and may be skipped depending on the environment.

### Build an unsigned Release IPA (manual)

`.github/workflows/ios-device-build.yml` is dispatchable with runner labels `xcode-27`, `macos-26`, `macos-15`. The workflow archives and packages an unsigned IPA plus SHA-256 metadata. Install locally via Sideloadly (re-sign with your Apple ID) or your own signing pipeline.

## CI workflows

| Workflow | Trigger | Purpose |
| --- | --- | --- |
| `ios-quick.yml` | push to `main` | fast compile + unit tests on iOS Simulator |
| `ios-ci.yml` | manual / schedule | full test suite + simulator screenshots |
| `ios-release.yml` | tags / manual | release archive pipeline |
| `ios-device-build.yml` | manual dispatch | unsigned device IPA artifact |
| `native-capture.yml` | manual | single-screen simulator capture |

GitHub Actions results are public under the repository's **Actions** tab.

## Project configuration

- Deployment target: **iOS 17.0**
- Swift version: **5.0**
- App bundle id in repo: `com.finflow.app`
- Widget extension: `FinFlowWidgets`
- Localization: `FinFlow/Resources/Localizable.xcstrings` (zh-Hans primary; partial English)

## Troubleshooting

### "账号服务尚未配置" on login
Fill `FinFlowSupabaseURL` / `FinFlowSupabasePublishableKey` in `Info.plist` or provide env vars.

### Email code not arriving
Check Supabase Auth SMTP settings and rate limits (custom SMTP default ≈30 emails/hour); 163 mailbox delivery can be delayed or filtered. Use another address for testing.

### Password login says account has no password
Accounts created only with email codes have no password. Use **验证码登录**, verify the code, and set a password when prompted.

### Widget / Live Activity
Ensure the widget extension is embedded and the device allows Live Activities (Settings → FinFlow → Live Activities). Live Activity background updates require APNs and are not part of this repository.

### Invalid device build / signing
Repository CI produces **unsigned** IPA; re-sign with your team using Sideloadly or Xcode automatic signing. Do not commit provisioning profiles or secrets.

### Auto-record not writing
- Check the global toggle and per-account toggle.
- Verify card tail mapping in **消费自动记录 → 尾号映射管理**.
- SMS without a tail or with an unknown tail intentionally goes to **待确认交易** instead of being posted.
- Screenshots failing OCR also go to pending with a redacted message.
