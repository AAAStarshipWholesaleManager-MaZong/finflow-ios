# FinFlow Architecture — Native iOS Personal Finance App (SwiftUI + SwiftData)

FinFlow is a native iOS personal-finance app built with SwiftUI, SwiftData and Swift Charts. This document explains how the app is organised and how data flows from the UI to persistent storage and back.

## 1. Design principles

1. **Native first** — SwiftUI, SwiftData, Swift Charts, WidgetKit, ActivityKit, Vision, LocalAuthentication, App Intents and Keychain only.
2. **Single source of truth** — SwiftData models store the ledger; totals and chart series are derived by pure functions in `FinanceCalculator`.
3. **Isolation by account** — each email account owns a separate SwiftData store; guest mode uses an empty in-memory store.
4. **One write path for automated entries** — every SMS, pasted text, bill import and screenshot goes through `FinFlowAutoRecordEngine`.
5. **Platform-compliant automation** — no private APIs, no background scraping, no SMS inbox or notification scraping.
6. **Design system as a contract** — colors, spacing, typography, motion and glass usage live in `DesignSystem/`.

## 2. High-level layers

```
┌─────────────────────────────────────────────────────────────┐
│ Presentation (SwiftUI)                                      │
│ Home · Transactions · Statistics · Profile · Wallet         │
│ AuthFlow · AutoRecord views · Sheets · Widgets              │
└─────────────────────────────┬───────────────────────────────┘
                              │ @Query / actions
┌─────────────────────────────▼───────────────────────────────┐
│ Feature logic                                               │
│ HomeViewModel · FinanceCalculator · FinFlowAutoRecordEngine │
│ FinFlowSession · FinFlowBiometricAuth · LiveActivityManager │
└─────────────────────────────┬───────────────────────────────┘
                              │ ModelContext
┌─────────────────────────────▼───────────────────────────────┐
│ Models (SwiftData)                                          │
│ Account · Transaction · Transfer · Category · Budget        │
│ SavingsGoal · UserProfile · CardTailMapping · ImportBatch   │
│ PendingItem · BalanceAdjustment · ParserTemplate            │
│ ScreenshotParseRecord                                       │
└─────────────────────────────┬───────────────────────────────┘
                              │
┌─────────────────────────────▼───────────────────────────────┐
│ External services (optional)                                │
│ Supabase Auth (email OTP/password) · Keychain · LocalAuth   │
│ Vision OCR · App Intents · ActivityKit                      │
└─────────────────────────────────────────────────────────────┘
```

## 3. Module map

| Folder | Responsibility |
| --- | --- |
| `FinFlow/App` | Entry point, root phase state machine, auth flow, session, biometrics, loading/reveal transitions, launch animation |
| `FinFlow/DesignSystem` | Color tokens, typography, glass helpers, interactive styles, shared components, flowing light backdrop, branded card artwork |
| `FinFlow/Models` | SwiftData entities |
| `FinFlow/Data` | Pure finance math, formatting, card issuer registry, card presentation, seed data, export, receipt parser |
| `FinFlow/Features/Home` | Dashboard view and presentation model, balance card tilt, quick actions, budget capsule, trend card |
| `FinFlow/Features/Transactions` | Ledger list, calendar, search/filter, category management, entry detail routing |
| `FinFlow/Features/Wallet` | Accounts/wallet, account editor/detail, issuer and card-theme pickers |
| `FinFlow/Features/Budgets` & `Goals` | Budget limits/history, savings goals |
| `FinFlow/Features/Statistics` | Charts, insights, monthly report sheet |
| `FinFlow/Features/Profile` | Personal space, profile editing, appearance/language/currency, security, background picker |
| `FinFlow/Features/AddTransaction` | Expense/income/transfer composer |
| `FinFlow/Features/Receipt` | VisionKit receipt scanner |
| `FinFlow/Features/AutoRecord` | Account baseline, parsers (SMS/CSV/order text/Vision OCR), engine, intents, pending queue, calibration, mapping, shortcuts guide, Live Activity manager |
| `FinFlow/Shared` | Widget snapshot model and Live Activity attributes shared with extensions |
| `FinFlowWidgets` | Home Screen summary widget + Live Activity widget |
| `FinFlowTests` / `FinFlowUITests` | XCTest unit tests and XCUITest UI tests |

## 4. Application lifecycle

`FinFlowApp` creates the main SwiftData container, the process-wide `FinFlowRuntime.session` and `FinFlowBiometricAuth`.

`RootView` owns a small phase state machine:

```
restoring → login → (guest | locked → unlocked)
              ↑                       │
              └──────── sign out ─────┘
```

- `restoring`: animated launch screen + session restore from Keychain/server.
- `login`: `AuthFlowView` — password login default, email-code shortcut, registration, password setup for existing passwordless accounts, Face ID onboarding.
- `guest`: real UI rendered with an empty in-memory `FinFlowGuestStore`; actions that need an account open auth.
- `locked`: Face ID / Touch ID / passcode lock via `FinFlowLockView`.
- `unlocked`: account-scoped shell attached to `FinFlowAccountStore.container(for:)`.

A shared brand handoff model lets the mark move between launch, auth and lock placeholders. Unlock/sign-in uses a three-phase reveal (frozen snapshot → rising sheet → expanding circular opening) guarded so only one reveal can own the window at a time.

## 5. Data & persistence

### Per-account SwiftData stores

- Email accounts: `Application Support/FinFlow/Accounts/<account-id>.store`.
- Local/legacy device account: main container (preserved for existing local data).
- Guest: in-memory `ModelContainer`, reset before each guest entry.

`FinFlowAccountStore.prepare` seeds a profile, default categories and parser templates; on first store creation it can hydrate an account's own compact remote ledger summary. The device's legacy main store is never read by email accounts.

### Money math

`FinanceCalculator` is pure and heavily unit-tested:

- account balances (initial balance + transactions + transfers),
- monthly summary and previous-month comparison,
- spending trends (7-day, 30-day, month),
- category breakdown, budgets, savings goals,
- credit cards treated as liabilities.

All amounts are `Decimal`; `Double` is limited to chart ratios/plotting.

### Auto-recording tables

See [AUTO_RECORD_ARCHITECTURE.md](AUTO_RECORD_ARCHITECTURE.md) for the full model and flow design:

- `CardTailMapping`, `ImportBatch`, `PendingItem`, `BalanceAdjustment`, `ParserTemplate`, `ScreenshotParseRecord`.
- `Transaction` extended with `sourceRaw`, `externalTransactionId`, `importBatchId`, `statusRaw`, `rawReference`.
- `Account` extended with `bankName`, `lastCalibratedAt`, `dataSourceRaw`, `autoRecordEnabled`.

## 6. Authentication & security

- Supabase Auth REST: password grant + email OTP (`/auth/v1/token`, `/auth/v1/otp`, `/auth/v1/verify`, `/auth/v1/user`).
- Session stored in Keychain; restored at launch; refresh token rotated for privileged updates.
- Password setup uses `PUT /auth/v1/user` with a fresh access token; new registrations collect nickname + password + confirmation after code verification.
- Metadata flag `finflow_password_set` guides legacy passwordless accounts through setting a password after code login.
- `LocalAuthentication` with `.deviceOwnerAuthentication` for Face ID / Touch ID / passcode.
- Keychain helpers wrap `SecItem*`; no secrets in source control.

## 7. Design system & motion

- `FinFlowTheme.swift`: dynamic light/dark colors, spacing, radius, typography, motion springs.
- `FinFlowGlass.swift`: iOS 26 Liquid Glass wrappers with Reduce Transparency and older-iOS fallbacks.
- `FinFlowInteractions.swift`: pressable style with haptics, staggered entrance, 3D tilt panels, fluid panel morph, elastic drawer, glow border.
- `FinFlowLoadingSystem.swift`: breathing mark, launch screen, shared brand handoff, unlock reveal, loading overlays.
- `FinFlowFlowingBackdrop.swift`: flowing line backdrop and breathing-light backdrop components.
- `CardBrandThemes.swift`: palette-driven procedural card faces for banks and wallets.
- `BalanceCard.swift`: black-lacquer gold home card with Canvas animation, tilt and refraction sheen.

Animations use `Animation.smooth` / `.snappy` and custom ease-out curves; Reduce Motion falls back to static views.

## 8. Extensions

- **WidgetKit** summary widget reads a compact snapshot from the shared store (`WidgetSnapshotSyncView` keeps it updated).
- **Live Activity** (`FinFlowLiveActivityWidget`) renders Dynamic Island + Lock Screen feedback for auto-record outcomes. Local updates only; background APNs updates are a roadmap item.
- `NSSupportsLiveActivities` is enabled in both app and widget Info.plist.

## 9. CI/CD

- **Quick CI** (`ios-quick.yml`): build + unit tests on simulator for pushes to `main`.
- **Full CI / Release** (`ios-ci.yml`, `ios-release.yml`): UI tests, simulator screenshot capture, release archive.
- **Device Build** (`ios-device-build.yml`): manual unsigned Release IPA for local re-signing.

## 10. Testing strategy

- Unit tests: finance math, card presentation, ledger snapshots, payment parsing, brand themes, CSV/SMS/screenshot flows, auto-record idempotency/routing/calibration.
- UI tests: logged-out auth landing and guest mode, signed-in quick actions, detail navigation and more.
- Simulator screenshots under `preview/native/` and `docs/assets/`.

## 11. Known boundaries

- No bank API connectivity; accounts are manual or imported.
- No background sync with WeChat/Alipay/banks; see privacy boundaries.
- Live Activity background updates require an APNs backend (not included).
- PDF/ZIP bill parsing is on the roadmap; CSV is supported.
