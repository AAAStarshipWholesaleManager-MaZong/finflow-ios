# FinFlow — Phase 2 & Phase 3 implementation and verification

This document records the Phase 2 (Transactions) and Phase 3 (Accounts, Budgets, Statistics) work, the interaction layer added in the same pass, and exactly what was verified on the simulator.

## 1. Scope delivered

| Area | Implementation |
| --- | --- |
| Transactions list | `Features/Transactions/TransactionsView.swift`: date-grouped ledger, day totals, summary strip, search across note/category/account/type/tags/amount, kind chips, category filter menu limited to the kind, reset, month navigator, empty states |
| Calendar ledger | Custom month grid in the same view: weekday headers respecting `Calendar.firstWeekday`, semantic dots (expense/income/transfer), today ring, selected day; selecting a day filters the ledger; entering calendar mode chooses the most recent day with entries (today if none) |
| Category management | `CategoryManagementView.swift`: expense/income sections, add/edit name/icon/colour/kind, swipe-delete non-default categories, confirmation explains entries become 未分类 |
| Edit / delete | `AddTransactionSheet` accepts `editingEntry`, keeps the type fixed, updates the existing `Transaction`/`Transfer` and saves; `EntryDetailSheet` adds “编辑这笔记录” above the confirmed delete. Entry detail from Transactions is pushed with a native zoom transition (iOS 18+) instead of a sheet |
| Account management | `Features/Accounts/AccountsView.swift`: tilting asset summary (total, positive assets, liabilities, calculation rule), derived balances, add/edit sheet with account type, signed initial balance (credit debt), colour and note, delete flow that detaches transactions and deletes related transfers |
| Budgets | `Models/Budget.swift` + `Features/Budgets/BudgetsView.swift`: overall and category monthly budgets (`startMonth` + latest active per scope), progress, status thresholds, remaining/overage, editor, delete, rotating glow border when near/over, six-month history chart and rows |
| Statistics | `Features/Statistics/StatisticsView.swift`: month navigator; tilt summary card; category donut (`SectorMark`, top 6 + 其他); magnetic scrub daily trend; six-month income/expense bars; elastic insights drawer |
| Monthly report | `Features/Statistics/MonthlyReportSheet.swift`: hero totals/savings/entry count, category bars, top 3 expenses, overall + category budget review |
| Profile hub | `Features/Profile/ProfileView.swift`: live account/budget/category summaries, sheet entry points, elastic local-data drawer |
| Finance data | `Data/FinanceCalculator.swift`: category breakdown, monthly totals, budget snapshot/status, expense/category totals, active-budget selection, monthly budget history; `SeedData` seeds three budgets |
| Interactions | `DesignSystem/FinFlowInteractions.swift`, `FinFlowCharts.swift`, updates to `FinFlowComponents.swift`; see section 2 |

No placeholder tabs remain. `PhasePlaceholderView.swift` is unused and retained only as historical code.

## 2. Interaction layer

1. **3D tilt + sheen + damped return** — `FFTiltPanel` measures natural content size via a preference key, tilts toward the drag (max 8°) around both axes, sweeps a soft sheen, and springs back on release. Applied to the Home hero, Accounts summary and Statistics summary.
2. **Fluid capsule → panel** — `FFFluidPanel` uses a matched surface and `FinFlowMotion.fluid` (response 0.56, damping 0.86) so the collapsed budget capsule (54 pt, capsule corners) expands into a full panel without swapping unrelated cards. Applied through `HomeBudgetCapsule`.
3. **Shared-element transition** — Transactions rows use `.matchedTransitionSource(id:in:)` and the detail destination uses `.navigationTransition(.zoom(sourceID:in:))` on iOS 18+, with a standard push on iOS 17.
4. **Magnetic cursor + rolling readout** — `FFScrubTrendChart` maps the drag x-coordinate through `ChartProxy` to the nearest `TrendPoint`, snaps selection (haptic on change), draws a RuleMark/PointMark, and updates a `MoneyText` readout with `.contentTransition(.numericText())`. Used on Home and Statistics.
5. **Damped elastic drawer** — `FFElasticDrawer` rubber-bands downward overscroll and upward pull, uses predicted end translation to choose the anchor and settles with `FinFlowMotion.drawer` (interpolating spring). Used for Statistics insights and Profile local data; both also toggle on tap.
6. **Dynamic diffused glow border** — `FFGlowBorder` draws a rotating angular gradient stroke through `TimelineView`, with blur and brand shadow halo; active only on near-limit/exceeded budgets and on Statistics/report summary cards. Disabled under Reduce Motion.
7. **Spring stagger** — `.ffStaggeredAppear(index)` applies opacity/offset/scale with a 55 ms cadence per item, capped at 8 steps, spring response 0.48 / damping 0.78. Applied on Home sections, ledger day rows, category legend rows, hub sections and Statistics sections.
8. **Elastic press + haptics** — `FFPressableStyle` presses to 0.96 (configurable), springs back with `FinFlowMotion.bouncy` (which overshoots past 1.0), and fires `.sensoryFeedback(.impact(weight: .light, intensity: 0.55))` while pressed; selection/success helpers are used on chips, calendar cells, capsule controls, add button, rows and actions.

Reduce Motion disables tilt/sheen, glow animation, drawer/tilt/fluid springs and press scale/haptics where implemented; Reduce Transparency still routes glass through the opaque fallback.

## 3. Data and navigation changes

- **New SwiftData entity** `Budget` with `amount`, `startMonth`, optional `category`; inverse `Category.budgets` uses cascade delete. `Budget` is added to the app schema and test container schema. This is an additive model change; no destructive migration was needed for the tested in-memory test containers and fresh simulator installs.
- **Navigation** (final layout in `FloatingTabBar.swift`):
  - The `UITabBar` is rendered at `slotWidth + 2 × 24 pt` inside a slot-width ZStack so UIKit's internal glass insets no longer shrink the visible capsule; the add button keeps its 60 pt slot.
  - Height alignment: the native capsule is drawn above the vertical center of its 64 pt frame. The first fix lifted the 60 pt add circle by 6 pt, but pixel measurement of the verified crop showed it still sat ~12 px (~4 pt at 3x) lower than the capsule. `addButtonOpticalLift` is now **10 pt**, which should center the circle (not yet simulator-verified; see section 5).
  - The four native tab items and badge `"35"` remain unchanged; no SwiftUI glass imitation.
  - All scrollable tabs clear the bar with `FinFlowLayout.contentBottomInset` (70 pt).
- **Home** adds the budget capsule between quick actions and the monthly overview; hero wrapped in `FFTiltPanel`; sections stagger in; content still clears the bar.

## 4. Tests

### Unit tests — 7 total (`FinFlowTests/FinanceCalculatorTests.swift`)
Existing 6 tests plus new `testCategoryBreakdownBudgetStatusAndHistory`, which asserts:
- expense/income breakdown ordering, amount and 75% share;
- budget status: exceeded (ratio 1.5, clamped progress 1, remaining −50), near limit at 80%, on track at 50%;
- active budgets list (overall first, count 2), no history before start month, current-month history spend ¥200 vs budget ¥500;
- monthly totals for two months (previous expense 999; current income 1,000 / expense 200 / net 800).
The seed test additionally asserts 3 budgets and exactly 1 overall budget.

### UI tests — 4 total (`FinFlowUITests/FinFlowUITests.swift`)
Verified in CI at commit `7335ef0`:
1. `testAddExpenseFromCentreButtonUpdatesHomeBalance` — add ¥35 expense → Home balance ¥28,525.00.
2. `testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable` — native tab bar exists with 4 identifiers; real Transactions / Statistics / Profile screens load with search, calendar mode, category management, report trigger and hub entry points; independent `+` still opens the sheet.
3. `testDegradedEverydaySpendingModeHidesAssetsAndTransfer` — degraded hero shows 本月花销; hides TOTAL BALANCE, 本月概览 and 转账; keeps actions and income/expense/net/savings-rate labels.
4. `testTransactionsSearchCalendarStatisticsReportAndBudgetHub` — calendar/list toggle; search 房租 surfaces matching row; income filter surfaces 工资到账; Statistics → 月报 sheet opens and closes; Profile → 预算管理 and 账户管理 sheets open, show content, and close.

### Xcode 26.6 / iOS 26.5 Simulator CI — run [51250340040](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340040), commit `7335ef0`, **success**
- `Executed 7 tests, with 0 failures` (unit) in 0.071 s.
- `Executed 4 tests, with 0 failures` (UI, 81.839 s total): add-expense 17.534 s, degraded 6.783 s, native tabs 22.063 s, phase 2/3 flow 35.460 s.
- `** TEST SUCCEEDED **`; fallback add-expense recording step passed (15.229 s).
- 20 simulator screenshots + 1 add-flow recording uploaded as `finflow-ios-ci-artifacts` (artifact id `17628950527`).
- Screenshots visually inspected: Home light/dark, Transactions list/dark, Calendar, Statistics light/dark, Profile light/dark, Accounts, Budgets, Categories, Monthly report, Add-entry set, bottom-nav crops.

### Xcode 27.3 / iphoneos 27.3 Release pipeline — run [51250340024](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340024), commit `7335ef0`, **success**
- Tests passed on the newest installed iPhone simulator (iOS 27.2; the runner has no 27.3 simulator runtime).
- Steps succeeded through “Detect Apple Developer signing configuration”, “Archive Release for iPhone (unsigned)”, “Package unsigned IPA”, “Verify bundle, build and signature”, “Upload test results”, “Upload Release IPA”.
- Artifacts: `finflow-ipa-9-1` (id `17627419141`, **unsigned**; no signing secrets configured) and `finflow-release-test-results-9-1` (id `17628587716`).

### What the captures show / do not show

Verified captures (in `preview/native/`, from the simulator run above):
- `home-light.png`, `home-dark.png`, `home-spending-light.png`, `home-spending-dark.png`
- `transactions-light.png`, `transactions-dark.png`, `transactions-calendar-light.png`
- `statistics-light.png`, `statistics-dark.png`, `report-light.png`
- `profile-light.png`, `profile-dark.png`, `accounts-light.png`, `budgets-light.png`, `categories-light.png`
- add-entry set and bottom-navigation crops; operation recording.

The verified `statistics-*.png` captures show the real Statistics hub (not a placeholder). The calendar capture in the verified run selects today (no entries that day) while dots mark days with entries; follow-up commit `21133d2` changes the default to the latest day with entries, but that commit was not CI-run because of the billing limit.

## 5. Unverified follow-up commits, navigation alignment and billing limit

After the verified runs, commit `21133d2` was pushed with:
- calendar mode auto-selecting the most recent day with entries;
- extra UI-test steps: Home budget capsule expansion → Budgets sheet; tapping a ledger row → 账单详情 with edit button → close/pop;
- DEBUG-only scroll hooks to capture expanded Statistics/Profile drawers, plus CI capture commands;
- removal of a redundant outer accessibility identifier on the Home budget capsule.

The GitHub Actions runs for `21133d2` (CI run `51252493157`, Release run `51252493161`) both failed **before starting any job**. The check-run annotation says:

> The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings

A later visual review of the user-supplied bottom-navigation crop confirmed the independent `+` was still obviously lower than the native capsule. Pixel measurement of the verified 1206-px captures found the capsule surface center at ~251.5 px and the add circle center at ~263.5 px — a ~12 px gap (3x scale = ~4 pt). Since the existing lift was 6 pt, the current fix raises `addButtonOpticalLift` to **10 pt**. This correction is in current HEAD and has not been simulator-verified; the verified captures in `preview/native/` still show the old 6 pt lift.

The same billing block applies to the whole account, so no macOS runner could be used to re-verify these commits in this round. The code changes were manually reviewed for syntax and behavior, and `node scripts/generate_xcodeproj.mjs` was not needed (no new files). All **47** Swift files in the current tree parse with `tree-sitter-swift` 0.7.4 with **0 syntax errors**, and the generator reports 45 app sources + 1 unit test file + 1 UI test file. This is syntax-only validation; type-checking, XCTest/XCUITest and simulator capture still require the macOS runner. The verified source, screenshots and artifacts remain those of commit `7335ef0`.

To close this gap: resolve the GitHub billing/spending limit, then re-run `FinFlow iOS CI` and `FinFlow Release IPA` on current `main`. Check the corrected `+` alignment in the new Home capture (it should be level with the native capsule), then update this document and copy `native-profile-drawer-light.png` / the scrolled `native-statistics-drawer-light.png` into `preview/native/`.

## 6. Limitations

- No physical-device verification this round, per request. Existing `preview/device/` evidence is from earlier builds (build 3 / build 5) and does not include the new Phase 2/3 screens.
- Release IPA is unsigned: no Apple Developer secrets are configured. The workflow produces an unsigned archive/IPA for local signing; earlier device builds used a free Apple ID via Sideloadly (7-day profile). Do not describe this as a CI-signed IPA.
- iOS 17–25 fallback rendering, Reduce Motion/Transparency, VoiceOver and large Dynamic Type were not exercised by automation in this round. Code paths exist and are reviewed, but not device/simulator verified.
- Animation curves (tilt, fluid morph, drawer velocity settling, zoom transition, haptic intensity) are implemented against SwiftUI APIs and covered by logic/flow tests where practical; XCUITest does not assert frame-by-frame curves. The screenshots and the verified UI tests demonstrate the baseline layouts and flows, not every spring parameter.
- The budget model is additive; migration of an existing on-device store from the build-5 schema was not tested in this round (simulator CI starts from a clean install; the Release build compiles the same schema).
- The browser mirror in `preview/` is stale and uses CSS glass; it must not be used as native acceptance evidence.
