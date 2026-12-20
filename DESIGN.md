# FinFlow Design System — v0.1 (Phase 1)

> Your Money, Beautifully Organized.
> 让每一笔收支都清晰可见。

This document is the design contract for FinFlow. Every screen and component in the app must use the tokens and rules below. The Phase 1 deliverable is the design system, the Home dashboard and the native add-entry sheet. Other modules reuse these primitives when they are built.

## 1. Direction

**Calm, precise personal finance with glass only where hands touch it.**

- FinFlow is a ledger first and a dashboard second. Numbers are dark, tabular and easy to scan. White cards carry the content. Liquid Glass is reserved for the interaction layer so it never competes with financial data.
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
| Income | `#16A34A` | `#4ADE80` | Income only |
| Expense | `#EF4444` | `#F87171` | Expense only |
| Transfer | `#6366F1` | `#818CF8` | Transfers only |
| Warning | `#F59E0B` | `#FBBF24` | Validation / warnings |

The balance card uses a navy gradient (`#1D3A75 → #172554 → #0D1B3E`) plus a mint ambient glow. It is intentionally **not** glass: it is the hero content surface.

### Type

- SF Pro throughout. Chinese falls back to the system Chinese face automatically.
- All monetary values use `.monospacedDigit()` and a one-line scale-down guard.
- Scale:

| Role | Size / weight |
| --- | --- |
| Display amount | 40–46 pt semibold |
| Page title | 22–24 pt bold |
| Section title | 17 pt semibold |
| Card heading | 15 pt semibold |
| Body | 15 pt regular |
| Secondary / row meta | 11.5–12 pt medium |
| Eyebrow / small caps | 11 pt semibold, tracking 1.2–1.4 |
| Tab label | 10 pt medium/semibold |

### Spacing, radius, elevation

- Page gutter: 20 pt. Card padding: 18 pt. Section gap: 24 pt. Stack gaps: 8 / 12 / 16 pt.
- Large card radius: 26–28 pt. Standard card: 22–24 pt. Inputs: 18–20 pt. Text fields / icons: 12–16 pt. Pills: full capsule.
- Cards use a 0.8 pt hairline border and a very soft ambient shadow (`black 5–6%`, radius 16–20, y 8). Do not add shadows to every nested element.
- Minimum hit target: 44 × 44 pt.

## 3. Liquid Glass rules (iOS 26 native API)

FinFlow uses Apple's official Liquid Glass API, not hand-painted blur imitations.

| Need | iOS 26+ implementation |
| --- | --- |
| Glass surface | `.glassEffect(.regular, in: ...)` / `.glassEffect(.regular.interactive(), in: ...)` |
| Group related glass effects | `GlassEffectContainer(spacing:)` |
| Secondary toolbar / close buttons | `.buttonStyle(.glass)` |
| Primary action button | `.buttonStyle(.glassProminent)` + `.tint(...)` |
| Shape | Capsules for bars and segmented tracks; circles for floating buttons |

Rules:

1. Glass is only on the top bar, bottom floating Dock, add-entry type switcher, close buttons, glass buttons and modal controls. Lists, amounts, charts and content cards remain opaque / white.
2. Never place more than one glass surface behind the same piece of text. Top bar buttons sit inside the bar's glass without a second glass layer.
3. `.glassEffect(.clear)` is intentionally reserved for future media-rich surfaces. Phase 1 controls sit over low-contrast, text-heavy backgrounds, so they use `.regular` to protect legibility.
4. The Dock is a custom floating capsule because FinFlow's primary action is the raised centre `+`. It is still rendered by the native glass API; `GlassEffectContainer` groups it. A stock `TabView` cannot express the required centre action without losing that affordance, so it is not used in Phase 1.
5. Reduce Transparency: `ffGlass` falls back to an opaque surface with a hairline border.
6. Reduce Motion: shared animations are disabled in the views that use them.
7. On iOS 17–25, the same modifier falls back to system `ultraThinMaterial`, an edge-light stroke and a restrained shadow. This is a compatibility fallback, not the primary design.
7. `.glassEffect` never covers the whole screen. Sheets use an opaque canvas and place glass only on controls.

## 4. Navigation

- Five visual slots: Home, Transactions, `+`, Statistics, Profile. The four tabs are text + SF Symbol; the centre slot is a raised brand-tinted glass prominent button.
- Dock: floating capsule, 68 pt tall, 18 pt side margins, 6 pt above the home indicator, content scrolls beneath it. Each tab gets a 44+ pt hit region and a selection trait for accessibility.
- Selected state: a white inner capsule that slides with `matchedGeometryEffect`, ink icon/label, light haptic. The selected icon uses brand-ink colour.
- Top toolbar: a floating glass capsule pinned with `safeAreaInset(edge: .top)`, containing monogram avatar, greeting/date, notifications and hide-amounts control. It keeps 16 pt side margins and does not cover content.
- Page transition: subtle cross-fade; no bounce. Tab selection uses a short spring.

## 5. Home information hierarchy

1. Top glass toolbar.
2. Greeting: “欢迎回来” + small data-aware subtitle.
3. Total balance card (navy hero): total assets, month-over-month asset change, income / expense / net savings. Tap opens asset details.
4. Quick actions: 记支出 / 记收入 / 转账 / 全部账单. One white card, four equal actions.
5. Monthly overview: income, expense, net, savings-rate bar. Masked with amounts.
6. Recent transactions: 6 latest entries from one real data source, including transfers. Tap opens details/delete. “全部” links to the bills module slot.
7. Spending trend: 7 days / 30 days / this month; native Swift Charts bars from real expense transactions. Total shown in the header.

Amounts can be hidden globally with the toolbar eye. Hidden state persists via `@AppStorage`.

## 6. Add-entry sheet

- Opaque canvas sheet, large detent, rounded top. Native drag indicator.
- Header: “记一笔” + native glass close button.
- Type switcher: native glass capsule with sliding ink-selected pill.
- Amount: large tabular input, decimal pad, inline sanitisation and Decimal parsing.
- Category: horizontally scrollable tiles, default category preselected per type.
- Accounts: native `Menu` pickers. Transfers require two distinct accounts.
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

Implemented: design tokens, shared UI primitives, native glass top bar and floating Dock, Home dashboard backed by SwiftData, add-entry sheet for expense/income/transfer, entry details + confirmed delete, asset details, derived finance pulse, minimal placeholders for the remaining tab slots.

Deliberately not implemented yet: full Transactions/calendar module, account/category management, budgets, statistics hub, savings goals, subscriptions, debt, AI assistant, import/export, Face ID. The tab slots for these show an honest “next phase” state rather than fake controls or fake numbers.
