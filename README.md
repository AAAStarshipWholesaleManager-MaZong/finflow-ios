# FinFlow — Open-Source Native iOS Personal Finance & Expense Tracker

**SwiftUI · SwiftData · Swift Charts · WidgetKit · Live Activities · App Intents · Vision OCR · Liquid Glass**

[![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-black?logo=apple)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.0-orange?logo=swift)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue)](https://developer.apple.com/xcode/swiftui/)
[![SwiftData](https://img.shields.io/badge/storage-SwiftData-purple)](https://developer.apple.com/xcode/swiftdata/)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/AAAStarshipWholesaleManager-MaZong/finflow-ios?style=flat&logo=github)](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/stargazers)
[![GitHub forks](https://img.shields.io/github/forks/AAAStarshipWholesaleManager-MaZong/finflow-ios?style=flat&logo=github)](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios)

> **FinFlow** is a beautifully designed, privacy-first **iOS expense tracker and personal finance app** built natively with **SwiftUI, SwiftData and Swift Charts**. It brings accounts, budgets, savings goals, statistics, receipt scanning, bank-card themes and a practical **auto-recording workflow** (bank SMS shortcuts, WeChat/Alipay CSV bill import, order-screenshot OCR) into one polished SwiftUI codebase.

If you are looking for an **open-source iOS budgeting app**, a **SwiftUI finance app template**, or a reference implementation of **SwiftData + Swift Charts + App Intents + Live Activities**, FinFlow is for you.

⭐ **If this project helps you, please give it a star — it helps more iOS developers discover FinFlow.**

📱 **Project link:** https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios

---

## Why FinFlow?

Most personal finance apps are either closed-source or heavy cross-platform shells. FinFlow is a real **native Swift iOS app** designed around Apple's platform conventions:

- **Native from top to bottom** — SwiftUI, SwiftData, Swift Charts, WidgetKit, ActivityKit, Vision, LocalAuthentication, App Intents and Keychain. No Electron, no WebView.
- **Premium interaction design** — 3D card tilt with light sheen, continuous transitions from login to the app, spring tab switching, haptic vocabulary, and iOS 26 Liquid Glass surfaces with graceful iOS 17 fallbacks.
- **Practical bookkeeping** — accounts, transfers, budgets, savings goals, category management, searchable ledger, calendar view, monthly reports and category donut charts.
- **Real auto-recording, inside platform rules** — bank SMS Shortcuts, official WeChat/Alipay CSV import with preview and deduplication, order screenshot OCR, pending review queue and balance calibration.
- **Privacy-first data model** — local SwiftData ledger, per-account isolated stores, guest mode with an empty in-memory store, and no background scraping of WeChat, Alipay, bank apps, SMS inbox or other apps' notifications.
- **Open source** — MIT licensed; learn, fork, extend and ship your own finance app.

---

## Screenshots

Real captures from the iOS app (development builds; the latest UI may differ slightly):

| Home — Light | Transactions | Statistics |
| --- | --- | --- |
| ![FinFlow home dashboard](docs/assets/home.jpg) | ![Transactions list](docs/assets/transactions.jpg) | ![Statistics and charts](docs/assets/statistics.jpg) |

| Accounts & Wallet | Budgets | Profile |
| --- | --- | --- |
| ![Accounts and wallet cards](docs/assets/accounts.jpg) | ![Budgets](docs/assets/budgets.jpg) | ![Profile](docs/assets/profile.jpg) |

### Auto-recording workflow

| Consumption Auto-Record Hub | Account Initialization | Bank Card / Wallet Themes |
| --- | --- | --- |
| ![Auto record hub](docs/assets/auto-record-hub.jpg) | ![Account initialization](docs/assets/account-init.jpg) | ![Bank and wallet card themes](docs/assets/theme-picker.jpg) |

| Wallet with WeChat / Alipay cards | Pending Queue | Pending Confirmation |
| --- | --- | --- |
| ![Wallet](docs/assets/wallet.jpg) | ![Pending queue](docs/assets/pending.jpg) | ![Screenshot OCR result](docs/assets/auto-record-result.jpg) |

> A full simulator demonstration recording is available at [`preview/native-demo.gif`](preview/native-demo.gif). More captures live in [`preview/native`](preview/native/README.md).

---

## Feature Highlights

### 📊 Dashboard & Personal Finance
- Home dashboard with total assets, monthly income/expense/net, savings rate and spending trend chart.
- Two honest modes: **personal assets mode** (accounts configured) and **everyday spending mode** (no accounts yet) so bookkeeping remains usable from day one.
- Account balances, liabilities and transfers calculated with `Decimal` — no floating-point drift.
- Privacy toggle to hide amounts everywhere with one tap.

### 💳 Accounts, Cards & Wallet
- Bank cards, credit cards, WeChat Pay, Alipay, PayPal, cash, investment and custom accounts.
- 20+ designed **bank / wallet card faces**: original card art plus procedural brand themes (ICBC, CCB, ABC, BOC, BOCOM, CMB, CITIC, Ping An, PSBC, SPDB, CGB, WeChat Pay, Alipay and more).
- Card issuer picker with bundled logos, card networks, custom artwork, initial balance, credit limit and color.
- Split per-account bookmark/dashboard flows with derived balances.

### 🧾 Transactions, Budgets & Goals
- Date-grouped ledger, calendar view, search across notes/categories/accounts/tags/amounts, and kind/date filters.
- Add/edit expense, income and transfer entries with category tiles, accounts, date/time, notes, tags and receipt photo.
- Budgets for overall spending and per-category limits, with 80% near-limit alerts, over-limit states and six-month history charts.
- Savings goals with progress and monthly planning.

### 📈 Statistics & Reports
- Category donut charts, daily trend charts, six-month income/expense comparisons and monthly report sheets.
- Magnetic chart scrubbing with haptic ticks and rolling numeric readout.

### 📸 Receipt Scanner
- Scan receipts with the camera using **VisionKit / Vision OCR**, extract amount, merchant and date locally, and prefill a new transaction for confirmation.

### 🔐 Authentication & Privacy
- Passwordless email OTP and email + password authentication via **Supabase Auth**.
- Sign-in with password, code login shortcut, account registration flow (verify code → nickname + password).
- **Face ID / Touch ID / device passcode** app lock using `LocalAuthentication` — real prompts, never simulated.
- Per-account SwiftData stores; guest browsing uses an in-memory empty store.
- Cloud metadata keeps a compact account/card summary for the optional local admin console — not the full transaction ledger.

### ⚡ Auto-Recording (Platform-Compliant)
FinFlow implements automatic entry capture within iOS boundaries — **no private APIs, no background scraping of other apps, no SMS inbox access**.

1. **Account initialization baseline** — choose type, name, initial balance; bank cards register their last 4 digits; collision detection; optional bill import or skip; confirm step before writing.
2. **Bank SMS automation** — configure a Shortcuts personal automation that passes SMS text to FinFlow's `ImportBankSMSIntent`; template-based local parsing extracts amount, direction, time, balance, card tail and merchant; exact tail routing to the right card; missing/unknown tails go to the pending queue instead of being guessed.
3. **WeChat / Alipay bill import** — export official CSV bills and import them in-app; UTF-8 BOM / UTF-16 / UTF-8 / GB18030 detection, header mapping, preview (new / duplicate / failed), transaction-ID and weak-key deduplication, import batches and no retained raw file.
4. **Order screenshot OCR** — a Shortcuts automation or share action sends a payment result screenshot via `ImportOrderScreenshotIntent`; Vision OCR runs locally, extracts amount/merchant/method/time, records or queues it; the same image is deduplicated by SHA-256 hash.
5. **Pending queue & balance calibration** — review ambiguous entries, confirm to an account, modify category, ignore, or batch confirm; reconcile real balances by writing a balance-adjustment transaction.
6. **Live Activity feedback** — recognized / pending / duplicate results can appear on the Lock Screen and Dynamic Island through a WidgetKit Live Activity.

> **Compliance note:** iOS does not allow third-party apps to read the SMS inbox or other apps' notifications, and WeChat/Alipay do not provide personal bill APIs to ordinary third-party apps. FinFlow therefore relies on user-triggered imports, Shortcuts text forwarding and screenshots. Every automation can be disabled; parsed files and images never leave the device by default.

Read the full design in [`docs/AUTO_RECORD_ARCHITECTURE.md`](docs/AUTO_RECORD_ARCHITECTURE.md).

### 🎨 Design & Motion
- Cold graphite neutrals, electric blue / glacier cyan accents, black-gold home hero card and light/dark adaptive colors.
- iOS 26 Liquid Glass APIs on the native tab bar and interactive controls, with `ultraThinMaterial` fallbacks for iOS 17–25.
- Custom motion layer: spring press styles, staggered section entrances, 3D tilt with light sheen, fluid capsule-to-panel morph, elastic drawers, rotating glow borders and smooth login/unlock transitions.
- Native UIKit `UITabBar` bridged into SwiftUI for the glass floating bar and separate add button.
- Accessibility: Reduce Motion, Reduce Transparency, VoiceOver labels and Dynamic Type support.

---

## Tech Stack

| Area | Technology |
| --- | --- |
| Language | Swift 5.0 |
| Minimum deployment | iOS 17.0 (Liquid Glass surfaces on iOS 26+) |
| UI | SwiftUI + UIKit bridges (`UITabBar`, window appearance) |
| Persistence | SwiftData (one store per email account) |
| Charts | Swift Charts |
| Auth | Supabase Auth REST (email OTP + password), Keychain-backed session |
| Biometrics | LocalAuthentication (`deviceOwnerAuthentication`) |
| OCR / Scanning | Vision, VisionKit |
| Automation | App Intents, App Shortcuts, Shortcuts personal automations |
| Extensions | WidgetKit widget + ActivityKit Live Activity |
| CI | GitHub Actions (Quick unit tests, Full CI, unsigned Device Build) |

---

## Getting Started

### Requirements
- macOS with **Xcode 26 or newer** recommended (Xcode 16+ can open the project; iOS 26 SDK is needed for the Liquid Glass code paths).
- iOS 17.0+ simulator or device.
- A Supabase project if you want cloud account auth (or your own self-hosted test server for CI).

### Build locally
```bash
git clone https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios.git
cd finflow-ios
open FinFlow.xcodeproj
```

1. Select the **FinFlow** scheme and an iPhone simulator/device.
2. Set your development team in Signing & Capabilities (bundle id `com.finflow.app`).
3. For cloud auth, replace `FinFlowSupabaseURL` and `FinFlowSupabasePublishableKey` in `FinFlow/Resources/Info.plist` with your own project values (or provide `FINFLOW_SUPABASE_URL` / `FINFLOW_SUPABASE_KEY` launch environment variables).
4. Run. Without a configured auth backend the email flow shows a clear configuration error; you can still browse the UI via the local guest mode for layout work.

### Command-line checks
```bash
# Unit tests on an iOS simulator
xcodebuild test \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -only-testing:FinFlowTests

# Full test suite including UI tests
xcodebuild test \
  -project FinFlow.xcodeproj \
  -scheme FinFlow \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

More details: [`docs/BUILD_AND_TEST.md`](docs/BUILD_AND_TEST.md).

### CI workflows
- `.github/workflows/ios-quick.yml` — build + unit tests on pushes to `main`.
- `.github/workflows/ios-ci.yml` / `ios-release.yml` — full CI, simulator screenshots, signed/unsigned release pipeline.
- `.github/workflows/ios-device-build.yml` — manual unsigned Release IPA build for local re-signing.

---

## Architecture at a Glance

```
FinFlow/
├── App/                 Launch, RootView, auth flow, session, biometrics, loading & transitions
├── DesignSystem/        Colors, typography, glass, motion, interactions, card art, charts helper
├── Models/              Account, Transaction, Transfer, Category, Budget, SavingsGoal, UserProfile
├── Data/                FinanceCalculator (pure money math), formatting, seed data, card registry
├── Features/
│   ├── Home/            Dashboard, hero card tilt, quick actions, budget capsule, trend card
│   ├── Transactions/    Ledger, calendar, search, category management, entry detail
│   ├── Wallet/          Accounts, account detail/editor, card appearance & theme pickers
│   ├── Budgets/         Overall & category budgets, alerts, history
│   ├── Goals/           Savings goals
│   ├── Statistics/      Charts, insights, monthly reports
│   ├── Profile/         Personal space, avatar/background, security, appearance & language
│   ├── AddTransaction/  Expense / income / transfer composer
│   ├── Receipt/         VisionKit receipt scanner
│   ├── AutoRecord/      Account baseline, SMS/CSV/OCR parsers, pending queue, calibration, Live Activity
│   └── Shared/          Detail sheet, shared transitions, brand intro
├── Resources/           Assets, Info.plist, localization
├── Shared/              Widget snapshot + Live Activity attributes
├── FinFlowWidgets/      Summary widget + Dynamic Island / Lock Screen Live Activity
├── FinFlowTests/        XCTest unit tests
├── FinFlowUITests/      XCUITest UI tests
└── docs/                Architecture, auto-record design, build guide, privacy, design system
```

**Layered flow:** SwiftUI views → feature views/models → `FinanceCalculator` / `FinFlowAutoRecordEngine` → SwiftData models. The ledger is the single source of truth; totals are derived, never duplicated.

More: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)

---

## Privacy & Security

- Financial ledger data stays in local SwiftData stores by default.
- Each email account has its own store under `Application Support/FinFlow/Accounts/<account-id>.store`; guest mode uses an in-memory store with empty data.
- Raw bill CSV files, original SMS text and original screenshots are processed locally and not uploaded; only redacted text/hashes/counts are persisted where needed.
- Live Activity is display-only and never a data-collection surface.
- Face ID / Touch ID / passcode prompts use the real system `LAContext` policy; biometric data never leaves the Secure Enclave.
- No background sync with WeChat, Alipay or banks; no SMS inbox or notification-content access.

Read the full statement: [`docs/PRIVACY_AND_SECURITY.md`](docs/PRIVACY_AND_SECURITY.md).

---

## Documentation

| Document | What you will find |
| --- | --- |
| [Documentation Hub](docs/README.md) | Index of every guide |
| [Architecture](docs/ARCHITECTURE.md) | App layers, data flow, stores, auth, design system, CI |
| [Auto-Recording Architecture](docs/AUTO_RECORD_ARCHITECTURE.md) | Account baseline, SMS/CSV/OCR parsers, dedupe, pending queue, calibration, Live Activity |
| [Build & Test Guide](docs/BUILD_AND_TEST.md) | Xcode setup, Supabase auth config, tests, CI, troubleshooting |
| [Feature Guide](docs/FEATURES.md) | What each screen does and how to use the app |
| [Design System](docs/DESIGN_SYSTEM.md) | Colors, typography, glass, motion, components |
| [Privacy & Security](docs/PRIVACY_AND_SECURITY.md) | Data boundaries, auth, automation compliance |
| [FAQ](docs/FAQ.md) | Common questions about iOS limits, OCR, bills, widgets |
| [Release & Device](docs/RELEASE_AND_DEVICE.md) | Historical device build/install notes |

### Search keywords
`iOS expense tracker` · `SwiftUI finance app` · `SwiftData app` · `Swift Charts` · `open source budgeting app` · `personal finance iOS` · `iOS 26 Liquid Glass` · `WidgetKit` · `Live Activities` · `App Intents` · `Shortcuts automation` · `Vision OCR` · `iOS 记账 App` · `开源记账软件` · `预算管理` · `自动记账` · `灵动岛`

---

## Roadmap

- [x] Native SwiftUI design system with Liquid Glass fallbacks
- [x] Accounts, card themes, transactions, budgets, savings goals
- [x] Statistics charts and monthly reports
- [x] Password + email OTP auth, Face ID lock, per-account stores
- [x] Receipt OCR and payment-screenshot OCR
- [x] Account baseline + card-tail routing + pending queue + balance calibration
- [x] CSV bill import with preview, dedupe and batches
- [x] App Intents + Shortcuts guide + Live Activity feedback
- [ ] Import-batch management screen and one-tap revert UI
- [ ] PDF / ZIP bill parsing
- [ ] Live Activity background updates via APNs
- [ ] Optional encrypted cloud backup for full ledger data
- [ ] More localization coverage

---

## Contributing

Contributions are welcome!

1. Fork the repository and create a feature branch.
2. Keep ledger math in `FinanceCalculator` and automated-entry writes in `FinFlowAutoRecordEngine`.
3. Add or update tests under `FinFlowTests` (and UI tests where relevant).
4. Follow the platform boundaries: no private APIs, no background scraping, no fake authentication.
5. Open a pull request with screenshots for UI changes.

If you don't have code changes but want to support the project, **star the repository** and share it with iOS developers who are learning SwiftUI, SwiftData or app architecture. ⭐

---

## License

Released under the [MIT License](LICENSE). You are free to use, modify and distribute it, including commercially.

Third-party bank and network marks remain trademarks of their respective owners and are used only to identify institutions. FinFlow is not affiliated with any bank, WeChat Pay or Alipay.

---

## 中文简介

**FinFlow** 是一款原生 **iOS 个人记账与预算管理 App**，使用 **SwiftUI、SwiftData、Swift Charts、WidgetKit、ActivityKit（灵动岛/实时活动）、App Intents、Vision OCR** 开发，支持 iOS 17 及以上，并在 iOS 26 上使用原生 Liquid Glass 效果。

主要功能：

- 账户与钱包：银行卡、信用卡、微信支付、支付宝、现金等；20+ 套银行/钱包卡面主题。
- 记账与统计：支出、收入、转账；分类管理、账单搜索、日历、预算、储蓄目标、图表统计与月报。
- 自动记账：银行卡尾号映射 + 快捷指令短信自动化、微信/支付宝官方账单 CSV 导入（预览/去重/批次）、订单截图 OCR 识别、待确认队列、余额校准、灵动岛反馈。
- 隐私与安全：本地 SwiftData 账本、按邮箱账户隔离存储、访客空数据模式、Face ID/设备密码锁、原始账单/短信/截图默认不上传。
- 设计：深浅色自适应、黑色金箔首页卡片、3D 倾斜与高光、弹性转场、流动光效与完整无障碍支持。

> FinFlow **不会**后台读取微信、支付宝、银行 App 数据，也不会读取短信收件箱或其他 App 通知；自动记账只通过用户主动触发的快捷指令、账单导入和截图完成。

如果这个项目对你有帮助，欢迎点一个 **Star ⭐**，让更多 iOS 开发者发现它。

项目地址：https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios
