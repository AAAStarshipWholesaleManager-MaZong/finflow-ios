# FinFlow

**Your Money, Beautifully Organized.**
让每一笔收支都清晰可见。

FinFlow is a native iOS personal-finance app built with **SwiftUI, SwiftData and Swift Charts**, using Apple's **iOS 26 Liquid Glass** APIs for its interactive surfaces. Phases 1–3 are implemented: the design system, Home (personal-assets and degraded everyday-spending modes), add/edit entries, the full Transactions tab, category management, account management, budgets, the Statistics hub, monthly reports and an interaction layer tuned for springy, tactile feedback.

> **Scope status.** Phase 1 (Home, native navigation, add-entry, detail, assets, pulse), Phase 2 (date-grouped ledger, calendar ledger, search/filters, categories, edit/delete, zoom detail transition) and Phase 3 (accounts, budgets with alerts/history, asset math, statistics hub, monthly report) are implemented. No placeholder tabs remain. Financial ledger data remains local SwiftData; Supabase is used for account auth and a compact account/card summary for the local admin console. There is no bank connectivity.

| Home · Light | Transactions · Light | Statistics · Light |
| --- | --- | --- |
| ![Home light](preview/native/home-light.png) | ![Transactions light](preview/native/transactions-light.png) | ![Statistics light](preview/native/statistics-light.png) |

| Budgets · Light | Accounts · Light | Monthly report |
| --- | --- | --- |
| ![Budgets light](preview/native/budgets-light.png) | ![Accounts light](preview/native/accounts-light.png) | ![Report light](preview/native/report-light.png) |

All images above are **real iOS Simulator captures** produced by the GitHub Actions macOS runner (Xcode 26.6, iOS 26.5 Simulator, iPhone 17 Pro). The Liquid Glass tab bar is UIKit's native `UITabBar` bridged through `UIViewRepresentable`; the app does not simulate it with SwiftUI `TabView` or CSS.

The organized simulator evidence is [`preview/native/`](preview/native/README.md): Home light/dark, degraded Home light/dark, add-entry (empty/filled/transfer/dark), Transactions list/calendar/dark, Statistics light/dark, monthly report, Profile light/dark, Accounts, Budgets, Categories, bottom-navigation crops and the add-expense recording. Real-device photos from earlier builds are in [`preview/device/`](preview/device/README.md). The browser design-QA mirror in `preview/` uses CSS glass and is **not** native acceptance evidence.

## What is implemented

### Design system and navigation
- **Tokens** (`FinFlowTheme.swift`): light/dark colours, desaturated income/expense tints, hero tokens, spacing (page gutter 16, module 16, group 12, tight 8, micro 4), radius (container 24, control 16), typography, motion springs.
- **Native Liquid Glass** (`FinFlowGlass.swift`): `.glassEffect(.regular…)` / `.glassEffect(.regular.interactive(), in:)` on iOS 26, `GlassEffectContainer` helper, `.buttonStyle(.glass)` / `.glassProminent`, Reduce Transparency opaque fallback and iOS 17–25 system-material fallback.
- **Native tab bar** (`FloatingTabBar.swift`): four-item UIKit `UITabBar` (首页 / 账单 / 统计 / 我的) with delegate-driven selection, native badge `"35"` on 账单, and an independent SwiftUI glass `+` circle. Width compensation (`tabBarGlassOverflow = 24` per side) gives the native capsule the full left slot instead of crowding the four items. Optical lift (`addButtonOpticalLift = 10`) aligns the visual centers of the native capsule and the `+`; a later screenshot review found that the previous 6 pt lift still left the circle about 4 pt low, so the token was raised to 10 pt. The width fix is verified in the latest simulator captures; the 10 pt vertical correction is in current HEAD and awaits a simulator rerun.
- **Content clearance**: `RootView` places the bar with `.safeAreaInset(edge: .bottom)`; each scrollable tab adds `.ffBottomNavigationClearance()` / a 70 pt clear inset so final rows and footnotes stay above the bar.

### Phase 1 — Home and entries
- **Home**: lightweight welcome row (not a glass capsule), borderless navy hero (no stroke/shadow) inside the tilt interaction, quick actions, budget capsule, borderless monthly overview, continuous recent-transactions list, Swift Charts spending trend, privacy footnote.
- **Degraded mode**: when there are no `Account` records, the hero becomes **本月日常花销概览 / 本月花销**; TOTAL BALANCE, account count, monthly overview card and transfer action are removed; income, expense, net and savings rate remain. `Transaction.account` stays optional, so bookkeeping still works. No schema change; DEBUG `FINFLOW_DEBUG_NO_ASSETS=1` drives UI tests/screenshots.
- **Add / edit entry**: type switcher (new entries), Decimal amount input, category tiles, account menu, date/time, note, removable tags, single photo via `PhotosPicker`, sticky glass save bar. Editing keeps the record type and updates the existing `Transaction` or `Transfer`; account-less records can be preserved. In no-account mode, expense/income save with `account == nil`.
- **Detail and assets**: entry detail (pushed in Transactions with a native zoom transition, or sheet from Home), edit, confirmed delete, finance pulse sheet, asset detail sheet.

### Phase 2 — Transactions
- **List**: date-grouped ledger with day headers (relative day, weekday, daily income/expense totals), hairlines, summary strip for the visible set, empty states.
- **Calendar**: custom month grid respecting `firstWeekday`, semantic dots per day (expense / income / transfer), today ring, selected day; selecting a day filters the ledger. Calendar mode starts on the most recent day with entries (or today when none).
- **Search and filters**: search across note, category, account, type, tags and formatted amount; kind chips (全部 / 支出 / 收入 / 转账); category menu constrained to the current kind; reset; month navigation with previous/next and 回到本月.
- **Category management**: sheet with expense/income sections; add/edit name, icon, colour (and kind for new); non-default categories can be swiped to delete with confirmation; entries stay and become 未分类.
- **Shared-element transition**: row `matchedTransitionSource` → detail `navigationTransition(.zoom(sourceID:in:))` on iOS 18+ (push fallback on iOS 17).

### Phase 3 — Accounts, budgets, statistics
- **Accounts** (`AccountsView.swift`): tilting summary with total assets, positive assets, negative liabilities and the calculation rule; account list with derived balances; add/edit sheet (type, signed initial balance for credit debt, colour, note); delete detaches transactions first and removes related transfers with confirmation so history is not silently cascade-deleted.
- **Budgets** (`BudgetsView.swift`, `Budget.swift`): new SwiftData entity; recurring monthly overall budget (category `nil`) and category budgets with `startMonth`; active budget = latest per scope started by month end. Overall and category cards show spent/limit, remaining/overage, percent, status chip (正常 / 接近上限 / 已超支), progress bar and a rotating glow border when near/over. Editor chooses scope and limit; duplicate active scopes update rather than duplicate. Six-month history chart (bars = spending, dashed line = active overall budget) plus monthly rows. Budget thresholds: near limit at ≥ 80%, exceeded when spent > limit.
- **Statistics** (`StatisticsView.swift`): month navigator; tilt summary card (expense, delta vs last month, savings rate, income, net, entry count) with glow border; category donut (`SectorMark`) with top 6 + 其他 and legend; daily trend with magnetic scrub; six-month income/expense bars; elastic insights drawer (top category, largest expense, daily average, month-over-month delta, budget status); monthly report sheet (`MonthlyReportSheet.swift`) with category bars, top 3 expenses, overall/category budget review.
- **Profile hub** (`ProfileView.swift`): account/budget/category entry points with live summary lines, elastic local-data drawer, privacy notes.

### Interaction system (`FinFlowInteractions.swift`, `FinFlowCharts.swift`, `FinFlowComponents.swift`)
| Interaction | Implementation |
| --- | --- |
| 3D tilt + sheen + spring return | `FFTiltPanel` on Home hero, Accounts summary, Statistics summary |
| Fluid capsule → panel | `FFFluidPanel` in Home budget capsule (high-damping spring) |
| Shared-element zoom | Transactions row → entry detail (iOS 18+) |
| Magnetic cursor + rolling value | `FFScrubTrendChart` on Home and Statistics; nearest-day snap, haptic ticks, numeric-text rolling readout |
| Damped elastic drawer | `FFElasticDrawer` in Statistics insights and Profile local data; rubber-band resistance, predicted-velocity snap |
| Diffused rotating glow border | `FFGlowBorder` on near/over budgets, Statistics summary, monthly report |
| Spring stagger | `.ffStaggeredAppear(index)` on Home sections, ledger rows, legend/category rows, hub sections |
| Elastic press + haptics | `FFPressableStyle` at 0.96 scale with bouncy overshoot and `.sensoryFeedback`; selection/success haptics |

All motion primitives respect Reduce Motion; glass respects Reduce Transparency.

## Native Liquid Glass usage

| Surface | API |
| --- | --- |
| Add-sheet type switcher, category tiles selection | `.ffGlassCapsule(interactive: true)` → `.glassEffect(.regular.interactive(), in: Capsule())` |
| Bottom navigation | Native UIKit `UITabBar` via `UIViewRepresentable`; iOS 26 renders its own Liquid Glass capsule and lens. `badgeValue = "35"` on 账单 |
| Sheet close / category tabs header buttons | `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` |
| Independent add button | `.ffGlassCircle(interactive: true)`, 60 × 60 |
| Save button | `.buttonStyle(.glassProminent)` + `.tint(FinFlowColor.brand)` |
| Grouped glass helper | `GlassEffectContainer(spacing:)` in `FinFlowGlassGroup` |
| Fallbacks | opaque surface under Reduce Transparency; `ultraThinMaterial` + edge highlight on iOS 17–25 for SwiftUI glass surfaces |

The balance hero, content cards, rows, amounts and charts are deliberately **not** glass. The rotating glow border and tilt sheen are motion/edge effects, not a substitute for Liquid Glass.

## Architecture

```
FinFlow/
├─ FinFlow.xcodeproj/                 Open in Xcode 26+
├─ FinFlow/
│  ├─ App/                            FinFlowApp, RootView
│  ├─ DesignSystem/                   tokens, glass, press styles, interactions, charts helper, MoneyText
│  ├─ Models/                         Account, Category, Transaction, Transfer, UserProfile, Budget, LedgerEntry
│  ├─ Data/                           FinanceCalculator, SeedData, FinFlowFormat
│  ├─ Features/
│  │  ├─ Home/                        HomeView, HomeViewModel, hero cards, budget capsule, trend
│  │  ├─ Transactions/                TransactionsView, CategoryManagementView
│  │  ├─ Accounts/                    AccountsView + account editor
│  │  ├─ Budgets/                     BudgetsView + budget editor
│  │  ├─ Statistics/                  StatisticsView, MonthlyReportSheet
│  │  ├─ Profile/                     ProfileView hub + local data drawer
│  │  ├─ AddTransaction/              add/edit sheet + pickers
│  │  ├─ Shared/                      asset, entry detail, finance pulse, sheet header
│  │  └─ Navigation/                  AppTab, FloatingTabBar
│  └─ Resources/                      Assets.xcassets, AppIcon
├─ admin/                             Local FinFlow Console (Node + SQLite + web UI)
├─ server/                            Self-hosted QA OTP auth server
├─ docs/GLOBAL_2_1.md                 Personal Space, auth/privacy and admin console notes
├─ FinFlowTests/                      XCTest / SwiftData tests (7)
├─ FinFlowUITests/                    XCUITests (4)
├─ .github/workflows/ios-ci.yml       Xcode 26 CI, tests + comprehensive simulator captures
├─ .github/workflows/ios-release.yml  Xcode 27.3 Release Archive + IPA
├─ .github/workflows/native-capture.yml  Dispatch-only single-tab capture
├─ preview/native/                    Verified simulator screenshots + recording
├─ preview/device/                    Historical real-device evidence (builds 3/5)
├─ preview/                           Browser design-QA mirror (separate, stale)
├─ scripts/generate_xcodeproj.mjs     Reproducible project file generator
├─ DESIGN.md                          Design contract / tokens / glass / interactions
├─ docs/PHASE_2_3.md                  Phase 2/3 implementation, tests and limitations
├─ docs/NATIVE_AUDIT.md               Liquid Glass API audit and verification history
└─ docs/RELEASE_AND_DEVICE.md         Release pipeline, signing requirements, device results
```

- **Presentation**: SwiftUI views; `HomeViewModel` derives a `HomeSnapshot` from query arrays; management screens compute progress from the same queried ledger.
- **Business**: `FinanceCalculator` holds pure money math (balances, summaries, trends, category breakdown, monthly totals, budget snapshots/active budgets/history) and is unit-tested.
- **Data**: SwiftData models are the single source of truth. No screen keeps a second copy of totals.
- **Money**: stored amounts and balance math use `Decimal`. `Double` appears only for ratios and Swift Charts plotting after Decimal aggregation.

### Data rules

```
account.balance = initialBalance
               + Σ income
               − Σ expense
               − Σ outgoing transfers
               + Σ incoming transfers
```

`TransactionKind.transfer` is not used for stored transactions; transfers have their own `Transfer` entity, so double-counting is structurally impossible in summary functions.

Budget rules:
```
active budgets for month M = latest budget per scope with startMonth < end(M)
overall spent = Σ expense in M
category spent = Σ expense in M with category id
ratio = spent / limit; near limit when ratio >= 0.8; exceeded when spent > limit
```

### Seed ledger (fresh install)

4 accounts, 19 categories, 24 transactions, 1 transfer, 1 profile, 3 budgets (总预算 ¥3,800, 餐饮美食 ¥300, 购物消费 ¥450).

- Total balance **¥28,560.00**
- This month income **¥8,500.00**, expense **¥3,240.00**, net **¥5,260.00**, savings rate **61.9%**
- Previous month net **¥200.00** (income ¥7,800.00, expense ¥7,600.00)
- Account balances: 招行储蓄卡 ¥25,500.00 · 微信钱包 ¥1,188.00 · 支付宝 ¥1,372.00 · 现金 ¥500.00
- Seeded overall budget is 85% used and shopping budget 86% used, so near-limit alerts/glow are visible immediately.

## Open, run and test

Requirements:
- macOS with **Xcode 26 or newer** (iOS 26 SDK required for `.glassEffect`, `.glass`, `.glassProminent`).
- Deployment target **iOS 17.0**; Swift language mode **5.0**; native glass on iOS 26+, system-material fallback below.
- No third-party packages.

```bash
open FinFlow.xcodeproj
```

Select the **FinFlow** scheme and an iPhone simulator, then Run. For a physical device choose your team under Signing & Capabilities. Run tests with **Product › Test** (⌘U).

After adding/removing Swift files, regenerate the checked-in project:

```bash
node scripts/generate_xcodeproj.mjs
```

## Local admin console

The local **FinFlow Console** lives in [`admin/`](admin/README.md). It is a
dependency-free Node 22.5+ service using `node:sqlite` plus a static SPA that
reuses FinFlow's Black Edition palette, app icon, bank/network/card-theme assets
and spring motion. Start it with:

```powershell
cd admin
node src/server.js
# http://127.0.0.1:8788
```

First launch asks for the local admin email/password. After that the console
shows every Supabase Auth user, per-user details and card faces, all cards
grouped by user, and a project registry with a project switcher for future
projects. The iOS app uploads a compact `user_metadata.finflow_ledger` summary
(account balances, card last-four, issuer/network/theme; no PAN, CVV,
attachments or transaction rows); the console reads it through the server-only
Supabase secret key. The secret stays in `admin/.env`, never in the browser or
the iOS bundle. The Supabase project now has custom 163 SMTP enabled, a
six-digit OTP template saved in **Confirm signup** and **Magic link or OTP**,
and Email OTP length set to 6; signup and sign-in OTP verification have been
tested end-to-end. See the admin README for provider limits and migration notes.

## Verification

There is no macOS host in the local Windows workspace, so native builds and simulator verification run through GitHub Actions on Apple toolchains.

| Item | Verified result |
| --- | --- |
| Baseline CI runner | GitHub-hosted `macos-26-arm64` |
| Xcode (CI) | **Xcode 26.6 (17F113)**, iphonesimulator 26.5 SDK |
| Simulator | iPhone 17 Pro, iOS 26.5 runtime, 402 × 874 pt |
| Deployment target | **iOS 17.0**; `SWIFT_VERSION = 5.0` |
| Unit tests | **7 tests, 0 failures** — seed integrity, transfer rules, Decimal precision, delete rollback, 7-day trend boundaries, degraded everyday spending, category breakdown + budget status/history/monthly totals |
| UI tests | **4 tests, 0 failures** — add expense and balance update; native tab bar tabs/add button; degraded mode; Phase 2/3 flow (transactions calendar/search/income filter → statistics monthly report → profile budget and accounts sheets) |
| Latest verified Xcode 26.6 CI | [Actions run 51250340040](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340040) — commit `7335ef0`, **success**; 7 unit + 4 UI tests, 20 simulator screenshots plus the add-flow recording. Artifact `finflow-ios-ci-artifacts` (`17628950527`). |
| Latest verified Release pipeline | [Actions run 51250340024](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340024) — commit `7335ef0`, **success**; Xcode **27.3 (27C47)**, iphoneos **27.3**; 7 unit + 4 UI tests on iOS 27.2 Simulator; `ARCHIVE SUCCEEDED`; artifact `finflow-ipa-9-1` (`17627419141`, **unsigned**) and test results (`17628587716`). |
| Simulator evidence inspected | `home-light/dark` (full-width tab slot verified; screenshot review found the `+` still ~4 pt low with the old 6 pt lift → corrected to 10 pt in current HEAD), `transactions-light/dark`, `transactions-calendar-light`, `statistics-light/dark`, `report-light`, `profile-light/dark`, `accounts-light`, `budgets-light`, `categories-light`, add-entry shots, bottom-nav crops. |
| Real device | **Not performed this round** (simulator-only request). Earlier build 3/5 real-device evidence remains in `preview/device/`; no CI-signed IPA exists because no Apple Developer signing secrets are configured. |

### Verification gap (billing limit)

A follow-up polish commit **`21133d2`** ("Polish calendar selection and verify interaction flows") adds: calendar auto-selects the most recent day with entries; Home budget capsule expansion + entry-detail navigation steps in UI tests; DEBUG scroll hooks for expanded drawer captures; CI capture additions. Both workflow runs for that commit failed **before any job started** with the GitHub annotation:

> The job was not started because recent account payments have failed or your spending limit needs to be increased.

So the verified source/evidence above is commit **`7335ef0`**. The polish commit and the follow-up navigation correction (`addButtonOpticalLift` 6 → 10 pt, current HEAD) are source-reviewed only and need a CI rerun once the account billing/spending limit is resolved. All Swift files in the current tree parse with `tree-sitter-swift` 0.7.4 (0 syntax errors), and the project generator reports 45 app sources + 1 unit test + 1 UI test file; this is a syntax check, not a substitute for the Xcode build/tests. Screenshots in `preview/native/` are from the verified run and still show the old 6 pt lift; they do not include the corrected 10 pt alignment or the unverified drawer-expanded captures.

### Manual review notes on the verified simulator captures
- Native tab bar: the glass capsule occupies the full width left of the plus button and four tab items have comfortable spacing in light and dark. **Height note:** the verified captures (`lift = 6 pt`) still show the `+` roughly 4 pt lower than the capsule; the code now uses `lift = 10 pt` (raising the circle 4 pt) based on pixel measurement of those captures, but a fresh simulator capture is pending because GitHub Actions billing blocked the last runs.
- Transactions list, filters, search, month calendar, summary strip, day groups and row amounts render correctly with safe bottom clearance.
- Statistics summary, donut/legend, month report, Accounts, Budgets (overall + category, near-limit glow, history, fixed bottom action) and Category management render in light/dark without obvious layout defects.
- Known limitation: the captured Xcode 26 screens were mainly top-of-page; off-screen interactions (tilt during drag, chart scrub readout, drawer expansion, full history chart, zoom transition) are implemented and mostly covered by logic/UI flow, not by automated animation-curve assertions. Reduce Motion / Reduce Transparency / VoiceOver / large Dynamic Type and iOS 17–25 fallbacks are not simulator-verified.

Release/signing details are in [`docs/RELEASE_AND_DEVICE.md`](docs/RELEASE_AND_DEVICE.md). The Release IPA is unsigned because no Apple Developer secrets exist; earlier device builds were signed locally with a free Apple ID and remained 7-day ephemeral.

Screenshots and evidence provenance is documented in [`preview/native/README.md`](preview/native/README.md). The browser design-QA mirror (`preview/index.html`) remains a separate, stale prototype with CSS glass; it is not acceptance evidence.

## Next phases

- Phase 4: savings goals, subscriptions, debt/credit-card workflows, import/export/backup, optional AI assistant with explicit confirmation boundaries.
- Phase 5: consistency and UI-test passes, performance profiling, dark-mode, accessibility (VoiceOver, large Dynamic Type, Reduce Motion/Transparency), iOS 17–25 fallback verification and data-recovery tests.

Tests and simulator evidence are refreshed through the GitHub Actions workflows; see `docs/PHASE_2_3.md` for details and the billing caveat on the final polish commit.
