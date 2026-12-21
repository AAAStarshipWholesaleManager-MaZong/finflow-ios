# FinFlow — Phase 1 Delivery Notes

> **Later update (2026-12-21, commit `32c6f6c`):** the bottom navigation was replaced by a four-item native UIKit `UITabBar` (via `UIViewRepresentable`) plus an independent SwiftUI `.buttonStyle(.glass)` circular add button; `badgeValue = "35"` is set on 账单. The custom-dock details below are the original Phase 1 record. See `NATIVE_AUDIT.md` section 7 and `RELEASE_AND_DEVICE.md` section 8 for the new navigation and build-3 verification.

**Phase 1 objective:** establish the FinFlow design system and a high-fidelity, interactive Home prototype, without pre-building half-finished feature modules.

**Status:** source complete; native build, XCTest and iOS 26.5 Simulator rendering verified on macOS CI. Physical-device and accessibility-matrix verification remain open. See “Verification” below.

## 1. Delivered against the requested priorities

| Requested item | What is delivered | Where |
| --- | --- | --- |
| iOS 26 Liquid Glass floating bottom navigation | Custom 5-slot floating Dock; native `.glassEffect(.regular.interactive(), in: Capsule)`, `GlassEffectContainer`, raised `.glassProminent` centre button, sliding selected pill, SF Symbols, haptics, safe-area margins | `FloatingTabBar.swift`, `FinFlowGlass.swift` |
| Top glass toolbar | Pinned glass capsule with monogram avatar, time-aware greeting, Chinese date, finance pulse, persisted hide-amount eye | `HomeTopBar.swift`, `HomeView.swift` |
| Total balance card | Navy hero card with Flow Lines motif, total, month-over-month asset change, income / expense / net; tap opens real account breakdown | `BalanceCard.swift`, `AssetDetailSheet.swift` |
| Income / expense overview | This-month income, expense, net and savings rate with animated progress bar; all values Decimal-derived | `MonthlyOverviewCard.swift` |
| Quick entry points | 记支出 / 记收入 / 转账 / 全部账单 in one white action card; each opens the correct flow | `QuickActionsCard.swift` |
| Recent transactions | Six latest real entries (including transfers) with category icon, title, relative date, account and signed amount; tap opens detail; “全部” links to the Transactions slot | `RecentTransactionsSection.swift`, `LedgerRow.swift`, `EntryDetailSheet.swift` |
| Centre `+` panel | Large-detent sheet with type switch, amount input, category picker, account menu, date/time, note, tags and single photo attachment; native glass controls and prominent save button | `AddTransactionSheet.swift`, `AddTransactionComponents.swift` |
| Spending trend | Swift Charts bars for 7 days, 30 days and this month, from real expense records | `SpendingTrendCard.swift` |
| Unified design system | Tokens and primitives in `FinFlowTheme.swift` / `FinFlowGlass.swift`; written contract in `DESIGN.md` | root `DESIGN.md` |
| Real local data | SwiftData store with Account, Category, Transaction, Transfer, UserProfile; seed once; balances never stored twice | `Models/`, `Data/` |
| Dark mode / compact screens | Dynamic light+dark tokens; QA mirror checked at 393×852, 375×812 and 430×932 | tokens + `preview/` |

### Deliberately out of Phase 1

Not implemented yet, and represented only by an honest “下一阶段” placeholder where a tab is required for navigation:

- Full bills list with grouping, calendar ledger, search and filters, edit flow
- Category / account CRUD screens, budgets, full Statistics hub and reports
- Savings goals, subscriptions, debt, AI assistant, import/export/backup, Face ID
- CloudKit sync

No fake charts, fake balances or fake AI analysis are shown in those slots. In particular, the current Statistics tab is this placeholder; `preview/native/statistics-light.png` and `statistics-dark.png` capture that honest placeholder and the real native Dock, not a finished Statistics dashboard. The Statistics hub and reports belong to Phase 3.

## 2. Native Liquid Glass policy

FinFlow uses Apple's official APIs on iOS 26:

- `View.glassEffect(_:in:)` with `.regular` and `.regular.interactive()`
- `GlassEffectContainer(spacing:)` to group shapes
- `PrimitiveButtonStyle.glass` via `.buttonStyle(.glass)`
- `PrimitiveButtonStyle.glassProminent` via `.buttonStyle(.glassProminent)`
- `.tint(_:)` on the prominent buttons
- `.buttonBorderShape(.circle)` for round controls

All uses are gated with `if #available(iOS 26.0, *)`. The fallback is a system `ultraThinMaterial` surface with an edge-light stroke on iOS 17–25, and an opaque surface when Reduce Transparency is on. No custom blur is used to pretend to be Liquid Glass.

**Why not native `TabView`?** A system tab bar could not provide FinFlow's required raised centre `+` as the primary action. The Dock is therefore a custom capsule that still uses the system glass API and `GlassEffectContainer`. This trade-off is intentional; the tabs, hit areas, selection traits and haptics are all real. If a future phase adopts `TabView` with `tabViewBottomAccessory`, the Dock visuals can be replaced without touching data or feature views.

**What is not glass:** balance card, content cards, list rows, amounts, category tiles, inputs and charts. Glass is restricted to navigation, toolbars, menus/sheets controls and primary actions.

## 3. Architecture

```
Presentation  SwiftUI views, reusable design components, HomeViewModel
Business      FinanceCalculator, AddTransaction validation, FinFlowFormat
Data          SwiftData @Model entities + single ModelContainer + SeedData
```

- `HomeView` uses `@Query` for accounts, transactions, transfers and profiles, builds a `HomeViewModel` struct and renders a `HomeSnapshot`.
- `HomeViewModel` owns no storage. It derives totals, month summaries, recent entries, account balances and the finance-pulse items.
- `FinanceCalculator` is pure and testable. Trend aggregation uses `Decimal` and exposes a `Double` only at the chart boundary.
- `SeedData.seedIfNeeded` uses a UserProfile as an initialised-store marker so deleting all accounts later does not resurrect sample data.

### Data invariants

1. Transactions store a positive magnitude and a kind of `.expense` or `.income`; transfers live in `Transfer`.
2. Income/expense summaries ignore transfers by construction.
3. Account balances are recomputed from initial balance + all transactions + all transfers.
4. Deleting a transaction or transfer only deletes that record; the next balance read naturally restores the two accounts.
5. Transfers require two distinct accounts (validated in the sheet and again in the save action).
6. Month and trend boundaries use an injected `Calendar`; tests run in UTC.
7. All money is `Decimal`; no floating-point accumulation.

## 4. Seed data (local only)

Reference date used by tests: **2026-12-15 20:00 UTC**.

| Metric | Value |
| --- | --- |
| Accounts | 4 (招行储蓄卡, 微信钱包, 支付宝, 现金) |
| Categories | 19 (12 expense, 7 income) |
| Transactions | 24 (current + previous month) |
| Transfers | 1 (¥500.00 招行储蓄卡 → 微信钱包) |
| Profiles | 1 (林溪, CNY) |
| Opening balances total | ¥23,100.00 |
| Previous-month net | ¥200.00 |
| Current-month income | ¥8,500.00 |
| Current-month expense | ¥3,240.00 |
| Current-month net | ¥5,260.00 |
| Current-month savings rate | 61.9% |
| Total balance | **¥28,560.00** |

Expected balances after seed: 招行储蓄卡 ¥25,500.00 · 微信钱包 ¥1,188.00 · 支付宝 ¥1,372.00 · 现金 ¥500.00. All are positive.

## 5. Tests included

`FinFlowTests/FinanceCalculatorTests.swift` (XCTest, @MainActor, in-memory SwiftData containers):

1. **Seed integrity + idempotence** — 4 accounts, 19 categories, 1 profile, 1 transfer; exact totals and account balances; 11 current-month transactions; recent feed sorted and limited.
2. **Transfer rules** — a ¥300 transfer and ¥200 expense: income 0, expense 200, net −200; source 500, destination 800, total 1,300. Transfer is not counted in either summary.
3. **Decimal precision** — 0.10 + 0.20 + 0.30 = 0.60 exactly; balance 1.00 − 0.60 = 0.40.
4. **Delete recovery** — account 100 − 40 = 60; deleting the transaction restores 100.
5. **7-day trend boundaries** — 7 buckets, Dec 8 expense excluded from a Dec 9–15 window, income ignored, total 50.

`FinFlowUITests/FinFlowUITests.swift` (XCUITest against the real app container):

6. **Add expense from the centre `+`** — taps the floating add button, types `35` into the amount field with the decimal keyboard, taps save, then waits for the live Home balance card label to contain `28,525.00`. It proves the sheet opens, defaults (category/account) make the form valid, SwiftData save succeeds, the sheet dismisses and the dashboard recomputes in the same session.

**Executed in macOS CI:** the latest full test run was run `50651813733` (commit `c5f3479`, push, success) on Xcode 26.6 / iOS 26.5 Simulator — 5 unit tests in 0.035 s and 1 XCUITest in 17.243 s — ending with `** TEST SUCCEEDED **`. The same UI test was run a second time while recording the simulator video and passed in 15.104 s. The later targeted build/capture run `50714218222` (commit `37ea067`) did not rerun the test suite.

## 6. Verification actually performed

Local environment: Windows 11, Node 26, no Xcode/Swift. Native verification runs through the private GitHub repository's macOS 26 runner (`.github/workflows/ios-ci.yml`).

| Check | Result |
| --- | --- |
| Runner / toolchain | GitHub-hosted `macos-26-arm64`, macOS 26.7.3, **Xcode 26.6 (17F113)**; project deployment target **iOS 17.0**, Swift language mode 5.0 |
| SDK | **iphonesimulator 26.5** (`iPhoneSimulator26.5.sdk`, build `23F81a`), recorded by `xcrun --sdk iphonesimulator --show-sdk-version` / `--show-sdk-path` in run `50714218222`; compile commands use `-target arm64-apple-ios17.0-simulator` |
| Device used | iPhone 17 Pro simulator, iOS 26.5 runtime (23F77), 402×874 pt; 1206×2622 px captures |
| Native app build | **Passed** — SwiftUI + SwiftData + Charts + native iOS 26 Liquid Glass APIs compile with the iOS 26.5 SDK; targeted Debug build also succeeded in run `50714218222` |
| Native XCTest | **Passed** — 5 unit tests, 0 failures, 0 unexpected, 0.035 s; `TEST SUCCEEDED` |
| Native XCUITest | **Passed** — 1 test: centre `+` → add sheet → type ¥35 → save → Home balance shows ¥28,525.00 (17.243 s; 15.104 s when rerun for recording) |
| Fixes found by CI | (1) XCTest also defines a `Category` type; tests now use `FinFlow.Category`. (2) My first UI-test assertion mistakenly expected an expense to increase the balance; the app correctly showed ¥28,525.00. Both were test-side fixes; the app target compiled on the first CI run. |
| Native simulator captures | Home light + dark; add-entry empty (disabled save), filled (¥35, enabled glass save), transfer, filled dark — captured with `xcrun simctl io screenshot` after a clean reinstall; Statistics placeholder light + dark captured in targeted run `50714218222` |
| CI runs | Latest full suite: **run `50651813733`** (commit `c5f3479`, push) — all steps **success**; 5 unit + 1 XCUITest passed, recording step passed. Targeted statistics capture: **run `50714218222`** (commit `37ea067`, `workflow_dispatch`) — `** BUILD SUCCEEDED **`, screenshots captured; test suite not rerun |
| Tree-sitter Swift parse | Current tree: **36 Swift files** (34 app + 1 unit + 1 UI), 0 syntax-error/missing nodes |
| `project.pbxproj` parse via `xcode` npm parser | Current tree: 3 targets (FinFlow, FinFlowTests, FinFlowUITests), 36 Swift file references, **0** `preview/` references |
| Project generator file coverage | 34 app Swift files + 1 unit test + 1 UI test + asset catalog |
| Seed arithmetic | Exact totals above pass in CI unit tests and the XCUITest balance assertion |
| Browser design-QA mirror | Home light/dark, add light/dark, transfer, 375×812 and 430×932 rendered and inspected on Windows; add flow verified with Playwright — supplementary only |

The organized native capture set is in `preview/native/`; see [`../preview/native/README.md`](../preview/native/README.md):

- `home-light.png`, `home-dark.png`
- `add-entry-empty-light.png` (empty, disabled save state)
- `add-entry-filled-light.png` (¥35 prefilled, enabled glass save state)
- `add-entry-transfer-light.png`
- `add-entry-filled-dark.png`
- `statistics-light.png`, `statistics-dark.png` — **current Statistics placeholder**, not a finished Statistics dashboard (Phase 3)
- `bottom-navigation-light.png`, `bottom-navigation-dark.png` — crops of the real Home captures
- `operation-add-expense.gif`, `operation-add-expense.mp4` — trimmed real simulator recording of the add-expense UI test

Home, add-entry captures and the recording come from run `50643895606` (commit `56fc279`). Earlier copies remain in `preview/screenshots/native-*.png`.

Still not verified:

- Physical iPhone hardware.
- iOS 17–25 native fallback rendering (CI runs on iOS 26.5 only).
- Reduce Transparency, Reduce Motion, VoiceOver and large accessibility Dynamic Type.
- Remaining UI automation: income and transfer entry, tags, `PhotosPicker`, date/time pickers, edit/delete, and transfer balance checks. The expense add flow and decimal-keyboard entry are covered.
- App relaunch persistence in the simulator (XCUITest verifies the in-session save and balance update; relaunch recovery and first-launch seeding are not yet asserted by UI automation).
- Release/archive signing and App Store validation.

Three `FINFLOW_DEBUG_*` environment hooks used for deterministic simulator captures — `FINFLOW_DEBUG_SELECT_TAB`, `FINFLOW_DEBUG_OPEN_ADD` and `FINFLOW_DEBUG_AMOUNT` — are compiled only under `#if DEBUG`; Release builds have no such route. The tab hook was added after the latest full test run and was compiled by the targeted build in run `50714218222`.

## 7. QA preview

`preview/index.html` is a browser mirror for layout review only. It uses CSS `backdrop-filter` and is **not** shipped in the iOS target. It supports:

- Light / dark themes (`?theme=dark`)
- Open on the add sheet (`?view=add&kind=expense|income|transfer`)
- Open on the finance pulse (`?view=pulse`)
- Placeholder tabs (`?view=transactions|statistics|profile`)
- Hide amounts (`?hide=1`)
- Dimensions (`?w=375&h=812`)
- Embedded screenshot mode (`?embed=1`)
- Real interactions: Dock tabs, add buttons, type switch, category selection, trend range, hide amounts, sheets and close buttons
- Functional add flow: typed amount + save updates the mirror's in-memory total, expense/net figures, trend display and recent row (`?amount=35` prefills the amount). Verified with Playwright; this state resets on reload and is not persisted.

The mirror's initial ledger values match the native seed (total ¥28,560.00, income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00, savings rate 61.9%); after adding a ¥35 expense it shows ¥28,525.00 / ¥3,275.00 / ¥5,225.00. The native app derives these from SwiftData and `Decimal`; the mirror uses a separate in-memory JS ledger with no access to the app's SwiftData store, so the two cannot overwrite each other. Browser fonts are fallbacks; the app uses SF Pro / system Chinese fonts. Native captures in `preview/native/` supersede the browser images as the Phase 1 visual evidence; the browser mirror stays useful for quick iteration on Windows.

## 8. Recommended next actions (in order)

1. Install on a physical iPhone and check the native glass, haptics, keyboard and PhotosPicker in the hand.
2. Extend the XCUITest target: income, transfer, tags, `PhotosPicker`, date/time, edit/delete, then relaunch and verify persistence.
3. Run the existing suite on iOS 17/18 simulator runtimes to exercise the non-glass fallback and a second device size.
4. Accessibility pass: Reduce Motion, Reduce Transparency, VoiceOver, large Dynamic Type, contrast.
5. Start Phase 2 (Transactions list, calendar ledger, filters, category management) on top of the same store and design primitives.
