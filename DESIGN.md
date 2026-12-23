# FinFlow Design System — v0.1 (Phase 1)

> Your Money, Beautifully Organized.
> 让每一笔收支都清晰可见。

This document is the design contract for FinFlow. Every screen and component in the app must use the tokens and rules below. The Phase 1 deliverable is the design system, the Home dashboard and the native add-entry sheet. Other modules reuse these primitives when they are built.

## 1. Direction

**Calm, precise personal finance with glass only where hands touch it.**

- FinFlow is a ledger first and a dashboard second. Numbers are dark, tabular and easy to scan. Home sections sit directly on the continuous page background with hairlines and whitespace instead of white cards. Liquid Glass is reserved for the native tab bar and the controls hands touch, so it never competes with financial data.
- The reference material is used structurally, not visually: a calendar-ledger, a lightweight budget dashboard, a modern banking home and a complete fintech product. FinFlow unifies them with one brand system.
- Signature motif: **Flow Lines** — a few quiet, converging curves on the balance card. They represent money moving calmly and are not used as decoration anywhere else.
- Brand voice: short, factual, reassuring. No hype, no invented insights, no claims of bank connectivity or AI that is not present.

## 2. Design tokens

### Colour

| Role | Light | Dark | Notes |
| --- | --- | --- | --- |
| Canvas | `#F7F8FA` | `#070B14` | App background |
| Surface | `#FFFFFF` | `#101827` | Content cards |
| Surface elevated | `#FFFFFF` | `#162033` | Sheets / selected segments |
| Surface muted | `#F1F4F8` | `#1B2537` | Inputs, tracks |
| Ink | `#111827` | `#F8FAFC` | Primary text |
| Text secondary | `#6B7280` | `#94A3B8` | Supporting text |
| Text tertiary | `#9CA3AF` | `#64748B` | Axis labels, hints only |
| Hairline | `#E8ECF2` | `#223047` | Borders and dividers |
| Brand | `#10B981` | `#10B981` | Fills, charts, progress |
| Brand secondary | `#34D399` | `#34D399` | Gradient partner, glow |
| Brand ink | `#047857` | `#34D399` | Brand-coloured small text/icons; meets contrast better than #10B981 |
| Navy | `#172554` | `#172554` | Balance card, brand emphasis |
| Income | `#2F836B` | `#7CC6A4` | Desaturated income tint; income only |
| Expense | `#B85C5C` | `#E4A1A1` | Desaturated expense tint; expense only |
| Transfer | `#6366F1` | `#818CF8` | Transfers only |
| Warning | `#F59E0B` | `#FBBF24` | Validation / warnings |
| Hero income / expense | `#A8DCC4` / `#E6B3B3` | same | Content on the navy hero |
| Hero text / lines / pill | white 56–68% / 12% | same | Only tokens for content on the navy hero |

The balance card uses a navy gradient (`#1D3A75 → #172554 → #0C1838`) plus a mint ambient glow. It is intentionally **not** glass: it is the hero content surface. It has **no border stroke and no drop shadow**; it blends into the page instead of looking like a bordered white card. In degraded mode the same surface shows month spending instead of total assets.

### Type

- SF Pro throughout. Chinese falls back to the system Chinese face automatically.
- All monetary values use `.monospacedDigit()` and a one-line scale-down guard.
- Scale:

All text roles come from `FinFlowFont`; page code does not use ad-hoc type sizes (icon glyph sizes are component metrics).

| Token | Spec | Used for |
| --- | --- | --- |
| `FinFlowFont.amountLarge` | **34 pt bold rounded** | Hero amount (balance or month spending) |
| `FinFlowFont.title` | **20 pt semibold** | Page/section titles, hero title |
| `FinFlowFont.label` | 15 pt semibold | Row titles, metric values, buttons |
| `FinFlowFont.body` | **15 pt regular** | Body copy |
| `FinFlowFont.caption` | **12 pt medium** | Secondary copy, captions, eyebrows |
| Tab label | system UITabBar label (compact vertical icon + text; badge is native) | Native tab bar |

Monetary values use `.monospacedDigit()` and a one-line scale-down guard. Chinese falls back to the system Chinese face automatically.

### Spacing, radius, elevation

All page-level spacing comes from `FinFlowLayout` / `FinFlowSpacing`; all corner radii come from `FinFlowRadius`. Do not write page-specific numeric paddings.

| Token | Value |
| --- | --- |
| `FinFlowLayout.pageHorizontal` | **16 pt** page gutter |
| `FinFlowLayout.moduleSpacing` | **16 pt** between modules/sections |
| `FinFlowLayout.groupSpacing` / `FinFlowLayout.tightSpacing` / `microSpacing` | **12 / 8 / 4 pt** |
| `FinFlowLayout.navigationHeight` | **64 pt** tab bar capsule height (and navigation row height) |
| `FinFlowLayout.addButtonDiameter` | **60 pt** independent glass circle |
| `FinFlowLayout.navigationSpacing` | **12 pt** gap between tab bar and add button |
| `FinFlowLayout.navigationBottomGap` | **6 pt** above the home indicator |
| `FinFlowLayout.contentBottomInset` | **70 pt** clear bottom inset for scrollable page content |
| `FinFlowRadius.container` | **24 pt** large containers (hero) |
| `FinFlowRadius.control` | **16 pt** small controls, inputs, tiles, icon containers |
| Pills / capsules | `Capsule(style: .continuous)` |

- Home has no white cards for quick actions, monthly overview, recent transactions or spending trend. They are borderless sections on the continuous page background, separated by 16 pt whitespace and 0.8 pt hairlines (`FinFlowDivider`). The hero is the only large coloured block.
- Rows on Home use a continuous list: no per-row card, 12 pt vertical padding, a hairline starting after the 42 pt icon. Income and expense tints are desaturated.
- The top welcome area is lightweight: avatar, greeting, date and icon buttons sit directly on the page background; there is no glass/white capsule around it. The pinned top-backing uses the page background token, not a glass surface or white opacity.
- Minimum hit target: 44 × 44 pt. Sheets retain the same 16 pt horizontal gutter and rounded 16 pt inputs.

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
| Canonical glass shapes | `.ffGlassContainer` (rounded rect radius **24**), `.ffGlassCapsule`, `.ffGlassCircle`; no ad-hoc white-opacity glass |
| Shape | Capsules for bars and segmented tracks; circles for floating buttons |

Rules:

1. Glass is only on the native bottom tab bar, independent add button, add-entry type switcher, close buttons, glass buttons and modal controls. The top welcome row is intentionally **not** glass or a white capsule. Lists, amounts, charts and Home sections are borderless content on the page background.
2. Never place more than one glass surface behind the same piece of text. Do not simulate glass with plain white opacity backgrounds; use the canonical `.ffGlass*` helpers (the single `.glassEffect` implementation plus the separated material fallback).
3. `.glassEffect(.clear)` is intentionally reserved for future media-rich surfaces. Current controls sit over text-heavy backgrounds, so they use `.regular` to protect legibility.
4. The bottom navigation is a **native UIKit `UITabBar`** with four items (首页、账单、统计、我的), embedded through `UIViewRepresentable`. UIKit owns the Liquid Glass capsule, selected lens, press lift and stretch/inertia behavior. The app does not draw its own lens, mask animation or SwiftUI `TabView` glass imitation. The primary `+` action is a separate SwiftUI glass circle outside the `UITabBar`; selecting a tab is reported through `UITabBarDelegate` and drives the SwiftUI `@State` content switch.
5. Reduce Transparency: `ffGlass` falls back to an opaque surface with a hairline border.
6. Reduce Motion: shared animations are disabled in the views that use them.
7. On iOS 17–25, the same modifier falls back to system `ultraThinMaterial`, an edge-light stroke and a restrained shadow. The native `UITabBar` uses UIKit's system appearance. These are compatibility fallbacks, not the primary design.
8. `.glassEffect` never covers the whole screen. Sheets use an opaque canvas and place glass only on controls.

## 4. Navigation

- Four native `UITabBarItem`s: 首页, 账单, 统计, 我的 (text + SF Symbol; selected/unselected symbol variants). The 账单 item carries the native `badgeValue = "35"` demo badge.
- Layout: a single `HStack(spacing: 12)` with **16 pt** horizontal page margins and centered layout. The native capsule is **64 pt** tall and takes the flexible left width; the independent glass `+` is a **60 × 60 pt** circle with its center on the same vertical line. Row bottom gap is 6 pt. The 4 items use compact vertical icon + text, equal distribution; the `35` badge is rendered by UIKit at the icon's top-right, not inside the title layout.
- Selected state: UIKit renders the Liquid Glass lens, press feedback and spring/inertia lens motion. The selected tint is desaturated brand ink (brighter in dark mode), unselected items use the secondary text colour. The app does not draw, mask-animate or fake the lens.
- Content clearance: `RootView` places `FloatingTabBar` through `.safeAreaInset(edge: .bottom)`. Scrollable Home content additionally reserves a clear `.safeAreaInset(edge: .bottom)` of `FinFlowLayout.contentBottomInset` (70 pt) inside its NavigationStack so the last transaction and footnote stay above the bar. Borderless placeholders are centred within the remaining safe area; they no longer use hard-coded bottom paddings.
- Top welcome row: a lightweight pinned row containing monogram avatar, greeting/date, notification and hide-amount buttons; it sits on a solid page-background backing (no white/glass capsule) and uses 16 pt horizontal gutter.
- Page transition: subtle cross-fade; tab content changes via a short ease-in-out transition while the native tab bar lens animation remains system-owned.

## 5. Home information hierarchy

1. Lightweight welcome row (not a glass capsule).
2. Greeting: “欢迎回来” (20 pt semibold) + small data-aware subtitle (12 pt medium).
3. Navy hero, borderless/continuous: total assets, month-over-month asset change, income / expense / net savings. Tap opens asset details.
4. Quick actions: 记支出 / 记收入 / 转账 / 全部账单 on the page background (no white card). Transfer is hidden in degraded mode.
5. Monthly overview: borderless section with income, expense, net and savings-rate bar. Masked with amounts. Hidden in degraded mode because the hero carries the same metrics.
6. Recent transactions: continuous borderless list of 6 latest entries from one real data source, including transfers. Rows have hairlines, no per-row card. Tap opens details/delete. “全部” links to the bills module slot.
7. Spending trend: 7 days / 30 days / this month; native Swift Charts bars from real expense transactions. Borderless section, no white card. Total shown in the header.

Amounts can be hidden globally with the toolbar eye. Hidden state persists via `@AppStorage`.

### Home states

| State | Trigger | What changes |
| --- | --- | --- |
| Personal assets | At least one `Account` exists | Hero shows `TOTAL BALANCE`, account count and taps into asset detail; monthly overview section is visible; transfer quick action is available. |
| Everyday spending (degraded) | No `Account` records | Hero becomes **本月日常花销概览 / 本月花销**: large number is month expense, no `TOTAL BALANCE` or account count, tap-to-assets removed. It keeps income, expense (large amount), net and savings rate. The separate monthly section is hidden and transfer quick action is hidden. |

The degraded state does not change the SwiftData schema. `Transaction.account` is already optional, so expenses/income can still be saved with `account == nil`. Existing accounts/bookkeeping behavior and the seed ledger are unchanged. A DEBUG-only environment hook (`FINFLOW_DEBUG_NO_ASSETS=1`) presents the degraded state for UI tests/screenshots; it is compiled out of Release.

## 6. Add-entry sheet

- Opaque canvas sheet, large detent, rounded top. Native drag indicator.
- Header: “记一笔” + native glass close button.
- Type switcher: native glass capsule with sliding ink-selected pill.
- Amount: large tabular input, decimal pad, inline sanitisation and Decimal parsing.
- Category: horizontally scrollable tiles, default category preselected per type.
- Accounts: native `Menu` pickers. Transfers require two distinct accounts. When no accounts are configured (degraded mode), expense/income use a lightweight “日常记账 · 未配置个人资产” notice instead of an account menu and save with `account == nil`.
- Date/time: native compact `DatePicker`s sharing one state.
- Note, removable tags, single photo attachment via `PhotosPicker`.
- Sticky bottom save bar: `.buttonStyle(.glassProminent)` with brand tint on iOS 26; a solid brand fallback below 26. Disabled until valid.
- Saving inserts into SwiftData and dismisses; a failed save shows an inline error, not a crash. No automatic mutation from AI or external sources exists in Phase 1.

## 7. Data & finance rules

- Money is `Decimal`; floating point is only used for display ratios and chart plotting after Decimal aggregation.
- Account balance = initial balance + income − expense − outgoing transfers + incoming transfers.
- Transfers update two accounts and are excluded from income/expense totals.
- Deleting a transaction or transfer restores balances because all balances are derived from the single SwiftData store.
- Month boundaries use the active `Calendar`; seed data uses the same interval helpers as the UI.
- Seed data is local sample data for the prototype: total balance ¥28,560.00, this month income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00, previous-month net ¥200.00. It is inserted once on first launch.

## 8. Accessibility

- Text and backgrounds follow the token pairs above; secondary text never drops below `#6B7280` on white.
- Amounts are labelled with their semantic meaning; hidden amounts announce “金额已隐藏”.
- Selected tabs, categories and transfer sources expose `.isSelected`.
- Reduce Transparency, Reduce Motion and Dynamic Type are handled at the components listed above.
- All controls are native buttons/menus/pickers; no tap gesture substitutes for a button where a button is semantically correct.

## 9. Phase 1 boundaries

Implemented: design tokens, shared UI primitives, native glass top bar and native `UITabBar` bottom navigation, Home dashboard backed by SwiftData, add-entry sheet for expense/income/transfer, entry details + confirmed delete, asset details, derived finance pulse, minimal placeholders for the remaining tab slots.

Deliberately not implemented yet: full Transactions/calendar module, account/category management, budgets, statistics hub, savings goals, subscriptions, debt, AI assistant, import/export, Face ID. The tab slots for these show an honest “next phase” state rather than fake controls or fake numbers.
