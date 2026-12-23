# FinFlow Design System — v0.2 (Phases 1–3)

> Your Money, Beautifully Organized.
> 让每一笔收支都清晰可见。

This document is the design contract for FinFlow. Every screen and component in the app uses the tokens and rules below. Phases 1–3 cover the design system, Home, native add/edit entry, the full Transactions tab, category management, account management, budgets, the Statistics hub, monthly reports and the interaction layer.

## 1. Direction

**Calm, precise personal finance with glass only where hands touch it, and springy feedback where hands act.**

- FinFlow is a ledger first and a dashboard second. Numbers are dark, tabular and easy to scan. Home sections sit directly on the continuous page background with hairlines and whitespace instead of white cards. Liquid Glass is reserved for system-owned navigation and controls, so it never competes with financial data.
- The reference material is used structurally, not visually: a calendar-ledger, a lightweight budget dashboard, a modern banking home and a complete fintech product. FinFlow unifies them with one brand system.
- Signature motif: **Flow Lines** — a few quiet, converging curves on the hero surface. They represent money moving calmly and are not used as decoration anywhere else.
- Motion signature: **elastic, not decorative**. Press shrinks to 0.96 and overshoots back with a spring; lists stagger in with a 55 ms cadence; charts snap to the nearest day; drawers resist and settle at anchors; the budget capsule morphs into a panel with a high-damping spring. Everything respects Reduce Motion.
- Brand voice: short, factual, reassuring. No hype, no invented insights, no claims of bank connectivity or AI that is not present.

## 2. Design tokens

### Colour

| Role | Light | Dark | Notes |
| --- | --- | --- | --- |
| Canvas | `#F7F8FA` | `#070B14` | App background |
| Surface | `#FFFFFF` | `#101827` | Content cards, sheets, list containers |
| Surface elevated | `#FFFFFF` | `#162033` | Sheets / selected segments |
| Surface muted | `#F1F4F8` | `#1B2537` | Inputs, tracks |
| Ink | `#111827` | `#F8FAFC` | Primary text |
| Text secondary | `#6B7280` | `#94A3B8` | Supporting text |
| Text tertiary | `#9CA3AF` | `#64748B` | Axis labels, hints only |
| Hairline | `#E8ECF2` | `#223047` | Borders and dividers |
| Brand | `#10B981` | `#10B981` | Fills, charts, progress |
| Brand secondary | `#34D399` | `#34D399` | Gradient partner, glow |
| Brand ink | `#047857` | `#34D399` | Brand-coloured small text/icons |
| Navy | `#172554` | `#172554` | Hero surface, brand emphasis |
| Income | `#2F836B` | `#7CC6A4` | Desaturated income tint; income only |
| Expense | `#B85C5C` | `#E4A1A1` | Desaturated expense tint; expense only |
| Transfer | `#6366F1` | `#818CF8` | Transfers only |
| Warning | `#F59E0B` | `#FBBF24` | Warnings and near-limit budgets |
| Hero income / expense | `#A8DCC4` / `#E6B3B3` | same | Content on the navy hero |
| Hero text / lines / pill | white 56–68% / 12% | same | Only tokens for content on the navy hero |

The hero surface uses a navy gradient (`#1D3A75 → #172554 → #0C1838`) plus a mint ambient glow. It is intentionally **not** glass: it is the hero content surface. It has **no border stroke and no drop shadow**. In degraded mode the same surface shows month spending instead of total assets.

Budget status colours: on track uses brand, near limit uses warning, exceeded uses expense. The animated glow border (`FFGlowBorder`) is a rotating gradient stroke with a diffused halo; it is only active on near-limit / exceeded budgets and on Statistics / report summary cards (disabled under Reduce Motion).

### Type

- SF Pro throughout. Chinese falls back to the system Chinese face automatically.
- All monetary values use `.monospacedDigit()` and a one-line scale-down guard.
- All text roles come from `FinFlowFont`; page code does not use ad-hoc type sizes for content (icon glyph sizes are component metrics).

| Token | Spec | Used for |
| --- | --- | --- |
| `FinFlowFont.amountLarge` | **34 pt bold rounded** | Hero amount (balance, month spending, month expense) |
| `FinFlowFont.title` | **20 pt semibold** | Page/section titles, hero title |
| `FinFlowFont.label` | 15 pt semibold | Row titles, metric values, buttons |
| `FinFlowFont.body` | **15 pt regular** | Body copy |
| `FinFlowFont.caption` | **12 pt medium** | Secondary copy, captions, eyebrows |
| Tab label | system UITabBar label | Native tab bar |

### Spacing, radius, elevation

All page-level spacing comes from `FinFlowLayout` / `FinFlowSpacing`; all corner radii come from `FinFlowRadius`. Page code does not introduce one-off page paddings.

| Token | Value |
| --- | --- |
| `FinFlowLayout.pageHorizontal` | **16 pt** page gutter |
| `FinFlowLayout.moduleSpacing` | **16 pt** between modules/sections |
| `FinFlowLayout.groupSpacing` / `tightSpacing` / `microSpacing` | **12 / 8 / 4 pt** |
| `FinFlowLayout.navigationHeight` | **64 pt** tab bar capsule height |
| `FinFlowLayout.addButtonDiameter` | **60 pt** independent glass circle |
| `FinFlowLayout.navigationSpacing` | **12 pt** gap between tab bar slot and add button |
| `FinFlowLayout.navigationBottomGap` | **6 pt** above the home indicator |
| `FinFlowLayout.contentBottomInset` | **70 pt** clear bottom inset for scrollable page content |
| `FinFlowLayout.tabBarGlassOverflow` | **24 pt** per side: the native tab bar is rendered wider than its HStack slot to offset UIKit's internal glass-capsule insets |
| `FinFlowLayout.addButtonOpticalLift` | **10 pt** upward optical compensation for the add circle (6 pt left a measured ~4 pt residual offset) |
| `FinFlowRadius.container` | **24 pt** large containers (hero, panels) |
| `FinFlowRadius.control` | **16 pt** small controls, inputs, tiles, icon containers |
| Pills / capsules | `Capsule(style: .continuous)` |

- Home has no white cards for quick actions, monthly overview, recent transactions, budget capsule or spending trend. They are borderless sections on the continuous page background, separated by 16 pt whitespace and 0.8 pt hairlines (`FinFlowDivider`). The hero is the only large coloured block.
- Home rows use a continuous list: no per-row card, 12 pt vertical padding, a hairline starting after the 42 pt icon.
- The top welcome area is lightweight: avatar, greeting, date and icon buttons sit directly on the page background; no glass/white capsule.
- Management sheets (Accounts, Budgets, Category editor, Add/Edit entry, Monthly report) use the same 16 pt gutter, 16 pt controls and 24 pt containers on an opaque canvas; only small controls use glass.
- Minimum hit target: 44 × 44 pt where practical; compact calendar cells are 44 pt tall and use a spring press scale.

## 3. Liquid Glass rules (iOS 26 native API)

FinFlow uses Apple's official Liquid Glass API, not hand-painted blur imitations.

| Need | iOS 26+ implementation |
| --- | --- |
| Glass surface | `.glassEffect(.regular, in: ...)` / `.glassEffect(.regular.interactive(), in: ...)` |
| Group related glass effects | `GlassEffectContainer(spacing:)` |
| Secondary toolbar / close buttons | `.buttonStyle(.glass)` |
| Primary action button | `.buttonStyle(.glassProminent)` + `.tint(...)` |
| Independent add button | `.ffGlassCircle(interactive: true)` → `.glassEffect(.regular.interactive(), in: Circle())`, 60 × 60 |
| Bottom navigation | Native UIKit `UITabBar` bridged with `UIViewRepresentable`; iOS 26 renders its own Liquid Glass capsule, selection lens and spring/inertia animation |
| Canonical glass shapes | `.ffGlassContainer` (24), `.ffGlassCapsule`, `.ffGlassCircle`; no ad-hoc white-opacity glass |
| Shape | Capsules for bars and segmented tracks; circles for floating buttons |

Rules:

1. Glass is only on the native bottom tab bar, independent add button, add-entry type switcher, close buttons, glass buttons and modal controls. Lists, amounts, charts, cards and Home sections are content on the page background.
2. Never place more than one glass surface behind the same piece of text. Do not simulate glass with plain white-opacity backgrounds; use the canonical `.ffGlass*` helpers (the single `.glassEffect` implementation plus the separated material fallback).
3. `.glassEffect(.clear)` is intentionally reserved for future media-rich surfaces. Current controls sit over text-heavy backgrounds, so they use `.regular`.
4. The bottom navigation is a **native UIKit `UITabBar`** with four items (首页、账单、统计、我的). UIKit owns the Liquid Glass capsule, selected lens, press lift and stretch/inertia behavior. The app does not draw its own lens, mask animation or SwiftUI `TabView` glass imitation. The primary `+` action is a separate SwiftUI glass circle outside the `UITabBar`; selection is reported through `UITabBarDelegate`.
5. Reduce Transparency: `ffGlass` falls back to an opaque surface with a hairline border.
6. Reduce Motion: shared press/tilt/glow/drawer/list animations are disabled or simplified in the views that use them.
7. On iOS 17–25, the same modifier falls back to system `ultraThinMaterial`, an edge-light stroke and a restrained shadow. The native `UITabBar` uses UIKit's system appearance. These are compatibility fallbacks, not the primary design.
8. `.glassEffect` never covers the whole screen. Sheets use an opaque canvas and place glass only on controls.

## 4. Navigation

- Four native `UITabBarItem`s: 首页, 账单, 统计, 我的 (text + SF Symbol; selected/unselected variants). The 账单 item carries the native `badgeValue = "35"` demo badge.
- Layout: a single `HStack(spacing: 12)` with **16 pt** page margins and centered layout. The native capsule is **64 pt** tall and occupies the flexible left slot; the independent glass `+` is a 60 × 60 pt circle. **Width compensation:** UIKit draws the glass capsule narrower than its frame because of internal insets, so the `UITabBar` is rendered `slotWidth + 2 × tabBarGlassOverflow` (24 pt per side) inside a clipping-free slot-width ZStack. **Height alignment:** the native `UITabBar` draws its glass capsule above the vertical center of its 64 pt frame. Pixel measurement of the verified captures showed that the add circle with a 6 pt lift was still ~4 pt lower than the capsule, so the current code uses an optical `y = -10 pt` lift to put both visual centers on one line (pending a fresh simulator capture after GitHub Actions billing is restored). Row bottom gap is 6 pt. The badge is rendered by UIKit at the icon's top-right.
- Selected state: UIKit renders the Liquid Glass lens, press feedback and spring/inertia lens motion. Selected tint is desaturated brand ink (brighter in dark mode); unselected items use the secondary text colour.
- Content clearance: `RootView` places `FloatingTabBar` through `.safeAreaInset(edge: .bottom)`. Because that inset does not propagate into every `NavigationStack` scroll view, every scrollable tab (Home, Transactions, Statistics, Profile) applies `.safeAreaInset(edge: .bottom)` / `.ffBottomNavigationClearance()` with `FinFlowLayout.contentBottomInset` (70 pt). Sheets are presented modally and use `.safeAreaInset` or bottom padding inside their own scroll views.
- Top rows: Home, Transactions, Statistics and Profile each pin a lightweight page header on the page background (no white/glass capsule) with 16 pt horizontal gutter.
- Page transition: subtle cross-fade while the native tab bar lens animation remains system-owned.

## 5. Home information hierarchy

1. Lightweight welcome row (not a glass capsule): avatar, greeting, date, pulse and hide-amount buttons.
2. Greeting: “欢迎回来” + data-aware subtitle.
3. Navy hero inside `FFTiltPanel` (3D touch tilt + light sheen + spring return): personal-assets mode shows total assets, month-over-month asset change, income / expense / net; tapping opens asset details. Degraded mode shows the every-spending hero.
4. Quick actions: 记支出 / 记收入 / 转账 / 全部账单 on the page background. Transfer is hidden in degraded mode.
5. Budget capsule (`HomeBudgetCapsule`): compact capsule with used % and remaining amount; tapping morphs it into an expanded panel via `FFFluidPanel` with alerts for near-limit/exceeded category budgets and a “管理预算” entry. Hidden/empty state offers setting a budget.
6. Monthly overview (personal-assets mode only): borderless section with income, expense, net and savings-rate bar. Hidden in degraded mode because the hero carries the same metrics.
7. Recent transactions: continuous borderless list of six latest entries from real data, including transfers. Tap opens details (with edit and confirmed delete). “全部” switches to the Transactions tab.
8. Spending trend: 7 days / 30 days / this month; Swift Charts bars with **magnetic scrub cursor** (`FFScrubTrendChart`): dragging snaps to the nearest day and the readout rolls with numeric transition. Borderless section.
9. Privacy footnote.

Amounts can be hidden globally with the toolbar eye; hidden state persists via `@AppStorage` and applies to Hero, Profile hub summaries and formatting helpers.

### Home states

| State | Trigger | What changes |
| --- | --- | --- |
| Personal assets | At least one `Account` exists | Hero shows `TOTAL BALANCE`, account count and taps into asset detail; monthly overview section is visible; transfer quick action is available. |
| Everyday spending (degraded) | No `Account` records | Hero becomes **本月日常花销概览 / 本月花销**: large number is month expense, no `TOTAL BALANCE` or account count, tap-to-assets removed. It keeps income, expense, net and savings rate. The separate monthly section and transfer quick action are hidden. |

The degraded state does not change the SwiftData schema. `Transaction.account` is already optional, so expenses/income can still be saved with `account == nil`. Existing accounts/bookkeeping behavior and the seed ledger are unchanged. A DEBUG-only environment hook (`FINFLOW_DEBUG_NO_ASSETS=1`) presents the degraded state for UI tests/screenshots; it is compiled out of Release.

## 6. Add / edit entry sheet

- Opaque canvas sheet, large detent, rounded top. Native drag indicator.
- Header: “记一笔” (or “编辑账单” when editing) + native glass close button.
- Type switcher: native glass capsule with sliding ink-selected pill. Hidden when editing; an existing record keeps its type.
- Amount: large tabular input, decimal pad, inline sanitisation and Decimal parsing.
- Category: horizontally scrollable tiles, default category preselected per type. Category management creates/edits/deletes custom categories (defaults cannot be deleted; deleting a used category keeps entries and marks them 未分类).
- Accounts: native `Menu` pickers. Transfers require two distinct accounts. When no accounts are configured (degraded mode), expense/income use a lightweight “日常记账 · 未配置个人资产” notice instead of an account menu and save with `account == nil`. Editing an account-less record keeps `account == nil` unless the user chooses one.
- Date/time: native compact `DatePicker`s sharing one state.
- Note, removable tags, single photo attachment via `PhotosPicker`.
- Sticky bottom save bar: `.buttonStyle(.glassProminent)` with brand tint on iOS 26; a solid brand fallback below 26. Disabled until valid.
- Create inserts into SwiftData; edit mutates the existing transaction or transfer in place and saves; failed saves show an inline error and roll back. Entry detail exposes “编辑这笔记录” and “删除这笔记录” with confirmation.

## 7. Transactions (Phase 2)

- **List mode**: entries grouped by calendar day, newest first. Each day header shows the day/weekday and the day's income/expense totals; rows show category/account/subtitle/amount and hairline separators. Summary strip shows income / expense / net for the current filtered set.
- **Calendar mode**: month grid with weekday headers (respecting `Calendar.firstWeekday`), day cells with up to three semantic dots (expense / income / transfer), today ring and selected day fill. Selecting a day filters the ledger below. Entering calendar mode auto-selects the most recent day with entries (or today when the month has none), so the first view shows real data.
- **Search**: matches note, category, account, type, tags and formatted amount; clear button.
- **Filters**: kind chips (全部/支出/收入/转账), category menu limited to the current kind, and a reset action when any filter/search is active. Month navigator with previous/next and “回到本月”.
- **Category management**: sheet with expense and income sections; add/edit name, kind (new only), icon and colour; swipe-to-delete non-default categories; confirmation explains entries are kept as uncategorised.
- **Detail transition**: rows use `NavigationLink` + `matchedTransitionSource` and the detail destination uses `navigationTransition(.zoom(sourceID:in:))` on iOS 18+, giving a native shared-element zoom from the tapped row into entry detail (standard push on iOS 17). The detail view is reused from the sheet implementation and supports edit and delete.
- Empty states explain whether the month has no entries or the filters match nothing.

## 8. Accounts, budgets and Statistics (Phase 3)

### Accounts
- Sheet with a tilting summary card: total assets = sum of derived balances; assets (positive balances) and liabilities (negative balances) split; explanation of the calculation.
- Each row shows icon, name, type/note, derived balance, tap-to-edit and a menu with edit/delete.
- Account editor: name, type chips (cash, debit, bank, WeChat, Alipay, credit, investment, custom), signed initial balance (credit cards accept negative debt), colour, note. Icons follow the account type.
- Deleting an account detaches its transactions as account-less entries first, then deletes transfers that reference it, then deletes the account, preventing accidental cascade loss of ledger history.

### Budgets
- New SwiftData entity `Budget`: `amount`, `startMonth`, `category` (nil = overall). Budgets are monthly recurring; the latest budget per scope started by the month end is active.
- Overall budget card: spent, limit, remaining/overage, status chip (正常 / 接近上限 / 已超支), progress bar, edit, animated glow border for near/over. Category budget cards show category icon/name, spent/limit, percentage, remaining/overage, status, menu edit/delete, glow border for near/over.
- Budget editor: new budget chooses overall or an expense category and a monthly limit; editing is fixed to its scope. Creating a duplicate scope for the active month updates the existing active budget rather than duplicating it.
- History: last 6 months bar chart of actual spending plus dashed line for the overall budget active in each month, plus per-month rows with status. Budgets with no data render an honest empty state.
- Home capsule alerts list near-limit/exceeded category budgets (max 3) and overall status.
- Budget thresholds: `ratio >= 0.8` → near limit; `spent > limit` → exceeded; otherwise on track. `ratio = spent/limit`; `progress` is clamped to 0...1 for UI.

### Statistics
- Pinned header with month navigator and “月报” action.
- Monthly summary card inside `FFTiltPanel` with animated glow border: month expense, comparison vs previous month, savings rate, income, net, entry count.
- Category donut (Swift Charts `SectorMark`) with centre total; top 6 categories plus “其他”; legend rows with share and amount. Empty state when no expenses.
- Daily spending trend uses the same magnetic scrub chart (`FFScrubTrendChart`) as Home.
- Six-month income vs expense grouped bar chart with legend.
- **Elastic insights drawer** (`FFElasticDrawer`): collapsed summary; drag or tap to expand/collapse with rubber-band resistance and velocity/anchor snapping; shows top category, largest single expense, daily average, month-over-month delta and overall budget status.
- **Monthly report sheet**: hero totals/savings/entry count, category distribution bars (top 8), top 3 expenses, overall + category budget review, privacy footnote.
- Empty months are handled honestly; no fabricated data.

## 9. Interaction system

All primitives live in `FinFlowInteractions.swift`, `FinFlowComponents.swift` and `FinFlowCharts.swift`; Reduce Motion is checked in each.

| Interaction | Primitive / applied where |
| --- | --- |
| 3D tilt + sheen + damped return | `FFTiltPanel` measures natural content size, tilts up to 8° toward the drag, sweeps a light sheen, springs back on release. Used on Home hero, Accounts summary, Statistics summary. |
| Fluid capsule → panel | `FFFluidPanel` with matched surface; high-damping `FinFlowMotion.fluid` spring. Used by `HomeBudgetCapsule`. |
| Shared-element transition | iOS 18+ `.matchedTransitionSource` → `.navigationTransition(.zoom(sourceID:in:))` from Transactions rows to `EntryDetailSheet`; iOS 17 falls back to push. |
| Magnetic cursor + rolling readout | `FFScrubTrendChart`: drag snaps to nearest `TrendPoint`, haptic per change, selection rule/point, `MoneyText` + `contentTransition(.numericText())`; used on Home and Statistics. |
| Damped elastic drawer | `FFElasticDrawer`: rubber-band resistance, predicted-velocity anchor selection, `FinFlowMotion.drawer` settle. Used in Statistics insights and Profile local-data panel. |
| Animated diffused glow border | `FFGlowBorder`: rotating angular gradient stroke, blurred underlay/shadow halo; near/over budgets, Statistics summary, monthly report. |
| Spring stagger | `.ffStaggeredAppear(index)`: 55 ms cadence capped at 8 steps, spring response 0.48 / damping 0.78. Applied to Home sections, ledger rows, category rows, management hub sections, Statistics. |
| Elastic press + haptics | `FFPressableStyle`: press scale 0.96, bouncy spring overshoot on release, `.sensoryFeedback(.impact(...))` + selection/success helpers. Used on rows, chips, calendar cells, capsule controls, add button, actions. |

## 10. Data & finance rules

- Money is `Decimal`; floating point is only used for display ratios and chart plotting after Decimal aggregation.
- Account balance = initial balance + income − expense − outgoing transfers + incoming transfers.
- Transfers update two accounts and are excluded from income/expense totals.
- Deleting a transaction or transfer restores balances because all balances are derived from the single SwiftData store.
- Month boundaries use the active `Calendar`; seed data and all screens use the same interval helpers.
- Category breakdown groups expenses/income by category id, with a “未分类” bucket for nil categories; shares sum to 1 when total > 0.
- Budget active selection = latest `startMonth` per scope with `startMonth < monthEnd`; ties break on `createdAt`.
- Seed data (fresh install): 4 accounts, 19 categories, 24 transactions, 1 transfer, 1 profile, 3 budgets (overall ¥3,800; 餐饮美食 ¥300; 购物消费 ¥450). Total balance ¥28,560.00; current month income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00; previous month net ¥200.00. Overall budget is 85% used (near limit) so the alert state is visible.

## 11. Accessibility

- Text and backgrounds follow the token pairs above; secondary text never drops below `#6B7280` on white.
- Amounts are labelled with their semantic meaning; hidden amounts announce “金额已隐藏”.
- Selected tabs, categories, transfer sources and calendar day expose `.isSelected`; calendar cells announce date and daily totals.
- Charts have accessibility labels/values and the scrub chart an accessibility hint; drawers and cards use `.accessibilityElement(children: .contain/.combine)` appropriately.
- Reduce Transparency, Reduce Motion and Dynamic Type are handled at the components listed above.
- Controls are native buttons/menus/pickers; gestures supplement rather than replace buttons where semantics require a button.

## 12. Phase boundaries

Implemented: design tokens, shared UI primitives, native glass controls, native `UITabBar` bottom navigation with width/height corrections, Home (personal-assets and degraded modes), add/edit entry, entry details with confirmed delete, asset details, finance pulse, Transactions (list, calendar, search, filters, categories, edit/delete, zoom transition), Accounts management, Budgets (overall/category, alerts, history, editor), Statistics hub, monthly report, and the interaction layer (tilt, fluid morph, zoom transition, magnetic chart scrub, elastic drawer, glow border, stagger, spring press/haptics).

Deliberately not implemented yet: savings goals, subscriptions, debt/credit card modules beyond account type, AI assistant, import/export/backup, Face ID, cloud sync. No fake controls or fabricated numbers are present.

### Verification notes

- The Phase 2/3 feature code at commit `7335ef0` passed 7 unit tests and 4 XCUITests on both Xcode 26.6 / iOS 26.5 Simulator and Xcode 27.3 / iOS 27.2 Simulator (Release pipeline). Simulator captures were inspected; the bottom navigation width correction, calendar, budgets and report layouts were verified there.
- Screenshot review after that run found the independent `+` button sat visibly (~4 pt) lower than the native capsule with the 6 pt lift. Current HEAD raises `addButtonOpticalLift` to 10 pt; this vertical alignment correction is not yet simulator-verified.
- A follow-up polish commit (`21133d2`) improves calendar default selection and adds more UI-test steps / DEBUG screenshot hooks. Its GitHub Actions run (and later pushes, including the lift correction) did not start because the account's Actions billing/spending limit was hit; treat those commits as source/syntax-reviewed but not CI-verified until the billing limit is resolved. The verified build and captures in `preview/native/` come from `7335ef0` and show the old 6 pt lift.
