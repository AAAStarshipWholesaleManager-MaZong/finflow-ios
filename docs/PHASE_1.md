# FinFlow — Phase 1 Delivery Notes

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

No fake charts, fake balances or fake AI analysis are shown in those slots.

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

**Executed in macOS CI:** all 6 tests passed on Xcode 26.6 / iOS 26.5 Simulator — 5 unit tests in 0.1 s and 1 XCUITest in 16.1 s — ending with `** TEST SUCCEEDED **` in run `50641451344` (commit `197681b`).

## 6. Verification actually performed

Local environment: Windows 11, Node 26, no Xcode/Swift. Native verification runs through the private GitHub repository's macOS 26 runner (`.github/workflows/ios-ci.yml`).

| Check | Result |
| --- | --- |
| Runner / toolchain | GitHub-hosted `macos-26-arm64`, macOS 26.7.3, **Xcode 26.6 (17F113)**, iOS 26.5 Simulator |
| Device used | iPhone 17 Pro simulator (402×874 pt; 1206×2622 px captures) |
| Native app build | **Passed** — SwiftUI + SwiftData + Chart + native iOS 26 Liquid Glass APIs compile with the iOS 26 SDK |
| Native XCTest | **Passed** — 5 unit tests, 0 failures, 0 unexpected; `TEST SUCCEEDED` |
| Native XCUITest | **Passed** — 1 test: centre `+` → add sheet → type ¥35 → save → Home balance shows ¥28,525.00 (16.1 s) |
| Fixes found by CI | (1) XCTest also defines a `Category` type; tests now use `FinFlow.Category`. (2) My first UI-test assertion mistakenly expected an expense to increase the balance; the app correctly showed ¥28,525.00. Both were test-side fixes; the app target compiled on the first CI run. |
| Native simulator captures | Home light + dark; add-entry empty, filled (¥35, enabled save), transfer; add-entry dark. All via `xcrun simctl io screenshot`, taken after uninstall/reinstall so the documented seed amounts are restored. |
| CI runs | After the `Category` fix, unit tests passed. After adding XCUITest, the first UI assertion failed only on the wrong expected total; the corrected assertion passed and the run went green. Latest: run `50641451344` (commit `197681b`), all steps **success**. |
| Tree-sitter Swift parse | 0 syntax-error nodes across the pre-CI source set (35 Swift files at that checkpoint; later additions are `FinFlowUITests` and the debug hooks) |
| `project.pbxproj` parse via `xcode` npm parser | OK after adding the UI test target — 3 targets (FinFlow, FinFlowTests, FinFlowUITests), 3 source phases, 2 target dependencies, 2 container proxies |
| Project generator file coverage | 34 app Swift files + 1 unit test + 1 UI test + asset catalog |
| Seed arithmetic | Exact totals above pass in CI unit tests and the XCUITest balance assertion |
| Browser design-QA mirror | Home light/dark, add light/dark, transfer, 375×812 and 430×932 rendered and inspected on Windows — supplementary only |

Native captures are stored in `preview/screenshots/native-*.png`:

- `native-home-light.png`, `native-home-dark.png`
- `native-add-expense-light.png` (empty, disabled save state)
- `native-add-filled-light.png` (¥35 prefilled, enabled glass save state)
- `native-add-transfer-light.png`
- `native-add-expense-dark.png`

Still not verified:

- Physical iPhone hardware.
- iOS 17–25 native fallback rendering (CI runs on iOS 26.5 only).
- Reduce Transparency, Reduce Motion, VoiceOver and large accessibility Dynamic Type.
- Remaining UI automation: income and transfer entry, tags, `PhotosPicker`, date/time pickers, edit/delete, and transfer balance checks. The expense add flow and decimal-keyboard entry are covered.
- App relaunch persistence in the simulator (XCUITest verifies the in-session save and balance update; relaunch recovery and first-launch seeding are not yet asserted by UI automation).
- Release/archive signing and App Store validation.

Two `FINFLOW_DEBUG_*` environment hooks used for deterministic simulator captures are compiled only under `#if DEBUG`; Release builds have no such route.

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

The native project's sample ledger values and the preview's rendered numbers match for the reference date 2026-12-10. Browser fonts are fallbacks; the app uses SF Pro / system Chinese fonts. Native captures in `preview/screenshots/native-*` supersede the browser images as the Phase 1 visual evidence; the browser mirror stays useful for quick iteration on Windows.

## 8. Recommended next actions (in order)

1. Install on a physical iPhone and check the native glass, haptics, keyboard and PhotosPicker in the hand.
2. Extend the XCUITest target: income, transfer, tags, `PhotosPicker`, date/time, edit/delete, then relaunch and verify persistence.
3. Run the existing suite on iOS 17/18 simulator runtimes to exercise the non-glass fallback and a second device size.
4. Accessibility pass: Reduce Motion, Reduce Transparency, VoiceOver, large Dynamic Type, contrast.
5. Start Phase 2 (Transactions list, calendar ledger, filters, category management) on top of the same store and design primitives.
