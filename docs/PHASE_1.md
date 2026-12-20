# FinFlow — Phase 1 Delivery Notes

**Phase 1 objective:** establish the FinFlow design system and a high-fidelity, interactive Home prototype, without pre-building half-finished feature modules.

**Status:** source complete; native build and simulator verification pending. See “Verification” below.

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

**Not executed here.** No Swift compiler or macOS runtime is available in this environment.

## 6. Verification actually performed

Environment: Windows; Node 26; Edge headless available for browser QA; no Xcode, no Swift toolchain.

| Check | Result |
| --- | --- |
| Tree-sitter Swift parse of all 35 `.swift` files | **0 syntax-error nodes** |
| `project.pbxproj` parse via `xcode` npm parser | OK — 2 targets (FinFlow, FinFlowTests), 35 Swift refs, 6 build configurations |
| Project generator file coverage | 34 app Swift files + 1 test Swift file + asset catalog |
| HTML design-QA mirror | Rendered and visually inspected: Home light 393×852, Home dark 393×852, Home current-month panel, Add light 393×852/1460, Add dark 1460, Home 375×812, Home 430×932 |
| Seed arithmetic | Cross-checked in tests and previews (totals above) |
| Native Xcode build | **Not run** — requires macOS + Xcode 26 |
| Native XCTest run | **Not run** |
| Simulator/device visual check | **Not run** — browser mirror is not a substitute |

Additional points that can only be confirmed in Xcode/simulator:

- Actual iOS 26 glass rendering and merging behaviour of the Dock, plus interaction under Reduce Transparency / Reduce Motion.
- SwiftData runtime behaviour of the `Account` ↔ `Transfer` two-inverse relationships and `[String]` tags.
- Sheet keyboard avoidance, `PhotosPicker` behaviour and compact DatePicker layout on device.
- Any type-checker issues not detectable by a grammar parser.
- Final Dynamic Type and VoiceOver pass at accessibility sizes.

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

The native project's sample ledger values and the preview's rendered numbers match for the reference date 2026-12-10. Browser fonts are fallbacks; the app uses SF Pro / system Chinese fonts. After changes to tokens or layout, update both the SwiftUI view and the mirror.

## 8. Recommended next actions (in order)

1. On a Mac with Xcode 26: open `FinFlow.xcodeproj`, run `⌘B`, then `⌘U`; fix compiler/runtime issues if any.
2. Run on iOS 26 simulator, inspect Home light/dark, add each entry type, delete an entry, and confirm balances.
3. Take native screenshots and replace the browser QA images in the final Phase 1 handoff after visual comparison.
4. Test Reduce Motion, Reduce Transparency, large Dynamic Type, small screens (iPhone SE class) and keyboard/PhotosPicker.
5. Start Phase 2 (Transactions list, calendar ledger, filters, category management) on top of the same store and design primitives.
