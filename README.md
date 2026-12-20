# FinFlow

**Your Money, Beautifully Organized.**
让每一笔收支都清晰可见。

FinFlow is a native iOS personal-finance app built with **SwiftUI, SwiftData and Swift Charts**, using Apple's **iOS 26 Liquid Glass** APIs for its interactive surfaces. This repository contains the complete Phase 1 deliverable: the visual system, an interactive Home dashboard and a real add-entry sheet backed by a single local SwiftData store.

> **Phase 1 scope.** Home, the five-slot floating Dock, the top glass toolbar, the add-entry sheet for expense / income / transfer, entry details with confirmed delete, asset details and a derived finance-pulse sheet are implemented. The other tab slots are honest placeholders for later phases, not fake screens.

| Home · Light | Add entry · Light | Home · Dark |
| --- | --- | --- |
| ![Home light](preview/screenshots/home-light.png) | ![Add entry light](preview/screenshots/add-top-light.png) | ![Home dark](preview/screenshots/home-dark.png) |

The images above are from `preview/`, a browser mirror used for design QA on this machine. They are **not simulator captures**. The app itself is pure SwiftUI; see [Verification](#verification-in-this-environment) for what has and has not been run.

## What is in Phase 1

- **Design system** — `FinFlowTheme.swift`: colour, typography, spacing, radius, semantic income / expense / transfer tints, light + dark tokens. `DESIGN.md` is the written design contract.
- **Native Liquid Glass layer** — `FinFlowGlass.swift`:
  - `.glassEffect(.regular…)` and `.glassEffect(.regular.interactive(), in:)` on iOS 26.
  - `GlassEffectContainer` (through `FinFlowGlassGroup`) to group glass shapes.
  - `.buttonStyle(.glass)` for secondary icon buttons.
  - `.buttonStyle(.glassProminent)` + tint for the centre `+` and the save action.
  - Opaque `Reduce Transparency` fallback and an iOS 17–25 system-material fallback. The fallback is clearly separated from the iOS 26 path.
- **Floating Dock** — four tabs + raised centre `+`, 68 pt capsule, 18 pt side margins, 6 pt above the bottom safe area. A custom capsule is used instead of a stock `TabView` so the centre primary action can exist; the glass is still system-rendered.
- **Top glass toolbar** — avatar, time-aware greeting, date, finance-pulse button and a persisted hide-amounts eye.
- **Home** — greeting, navy total-balance hero card, quick actions, monthly overview with savings-rate progress, six recent entries, real Swift Charts 7-day / 30-day / this-month spending trend, privacy footnote.
- **Add-entry sheet** — type switcher, decimal amount input, horizontal category picker, account menu, date/time pickers, note, removable tags, single photo attachment via `PhotosPicker`, sticky native glass save button.
- **Real persistence** — expense, income and transfer records insert into SwiftData. Transfers update both accounts and never enter income/expense summaries. Deleting an entry restores derived balances.
- **Supporting sheets** — entry detail + confirmed delete, account/asset detail, and a “财务动态” sheet whose copy is computed from the actual ledger (no canned “AI” claims).
- **Tests** — `FinFlowTests/FinanceCalculatorTests.swift` (seed totals, transfer rules, Decimal precision, delete rollback, 7-day trend boundaries).

## Native Liquid Glass usage

| Surface | API |
| --- | --- |
| Top toolbar, Dock, add-sheet type switcher | `.glassEffect(.regular.interactive(), in: Capsule(style: .continuous))` |
| Sheet close buttons | `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` |
| Centre add button, save button | `.buttonStyle(.glassProminent)` + `.tint(FinFlowColor.brand)` |
| Grouped glass | `GlassEffectContainer(spacing:)` |
| Fallbacks | opaque surface when Reduce Transparency is on; `ultraThinMaterial` + edge highlight on iOS 17–25 |

The balance card, content cards, rows, amounts and charts are deliberately **not** glass. This keeps financial data legible and keeps glass on the interaction layer, as described in `DESIGN.md`.

## Architecture

```
FinFlow/
├─ FinFlow.xcodeproj/                 Open this in Xcode 26+
├─ FinFlow/
│  ├─ App/                            FinFlowApp, RootView
│  ├─ DesignSystem/                   tokens, glass modifier, shared press styles, FlowField, MoneyText
│  ├─ Models/                         Account, Category, Transaction, Transfer, UserProfile, LedgerEntry
│  ├─ Data/                           FinanceCalculator, SeedData, FinFlowFormat
│  ├─ Features/
│  │  ├─ Home/                        HomeView + HomeViewModel + dashboard cards + LedgerRow
│  │  ├─ AddTransaction/              sheet + pickers + category tile
│  │  ├─ Shared/                      asset, entry detail and finance-pulse sheets
│  │  ├─ Navigation/                  AppTab, FloatingTabBar
│  │  └─ Placeholder/                 honest next-phase tabs
│  └─ Resources/                      Assets.xcassets, AppIcon
├─ FinFlowTests/                      XCTest / SwiftData tests
├─ preview/                           HTML design-QA mirror + screenshots (not the app)
├─ design/app-icon.html               App icon source
├─ scripts/generate_xcodeproj.mjs     Reproducible project file generator
├─ DESIGN.md                          Design contract / tokens / glass rules
└─ docs/PHASE_1.md                    Detailed scope, verification and next steps
```

- **Presentation** — SwiftUI views, small components, `HomeViewModel` deriving a `HomeSnapshot` from the query arrays.
- **Business** — `FinanceCalculator` (pure money math) + add-sheet validation + formatting.
- **Data** — SwiftData models and repositories are the single source of truth. Every screen reads the same store; nothing holds a second copy of totals.
- **Money** — all stored amounts and balance math use `Decimal`. `Double` is only used for savings-rate display and Swift Charts plotting after `Decimal` aggregation.

### Data rules

```
account.balance = initialBalance
               + Σ income
               − Σ expense
               − Σ outgoing transfers
               + Σ incoming transfers
```

`TransactionKind.transfer` is not used for stored transactions; transfers have their own `Transfer` entity. This makes double-counting structurally impossible in the summary functions, not just a UI convention.

### Seed ledger

Inserted once, locally: 4 accounts, 19 categories, 24 transactions, 1 transfer, 1 profile. No network, no bank connection, no analytics SDK.

- Total balance **¥28,560.00**
- This month income **¥8,500.00**, expense **¥3,240.00**, net **¥5,260.00**, savings rate **61.9%**
- Previous month net **¥200.00** (income ¥7,800.00, expense ¥7,600.00)
- Account balances: 招行储蓄卡 ¥25,500.00 · 微信钱包 ¥1,188.00 · 支付宝 ¥1,372.00 · 现金 ¥500.00

## Open, run and test

Requirements:

- macOS with **Xcode 26 or newer** (the iOS 26 SDK is required for `.glassEffect`, `.glass` and `.glassProminent`).
- Deployment target: **iOS 17.0**; native glass on iOS 26+, system-material fallback on earlier systems.
- No third-party packages.

```bash
open FinFlow.xcodeproj
```

Select the **FinFlow** scheme and an iPhone simulator, then Run. For a physical device choose your team under Signing & Capabilities. Run tests with **Product › Test** (⌘U).

If source files are added or removed, regenerate the checked-in project:

```bash
node scripts/generate_xcodeproj.mjs
```

The project file is checked in; XcodeGen is not required.

## Verification in this environment

This work was produced in a **Windows** environment with **no Xcode, no macOS simulator and no Swift compiler**, so the native target has **not** been compiled or run here. That limitation is deliberate to state plainly.

What was actually checked here:

- All **35 Swift files** parse cleanly with a tree-sitter Swift grammar (0 syntax-error nodes).
- `FinFlow.xcodeproj/project.pbxproj` parses with the `xcode` npm parser: 2 native targets, 35 Swift file references, 6 build configurations.
- The Xcode project generator collected every Swift file in `FinFlow/` and `FinFlowTests/`.
- Design-QA screenshots were rendered and inspected at 393 × 852, 375 × 812 and 430 × 932, in light and dark, plus the add-entry sheet.
- Seed arithmetic and invariants were cross-checked in the test expectations and in the dashboard preview.

Still required on a Mac before calling Phase 1 shipped:

- Build in Xcode 26 with the iOS 26 SDK; fix anything the Swift compiler reports.
- Run `⌘U` and record XCTest results.
- Run on iOS 26 Simulator and at least one physical device; check actual `.glassEffect` appearance, scrolling under the Dock, keyboard and PhotosPicker behaviour, Reduce Motion / Reduce Transparency, and Dynamic Type at large sizes.
- Confirm first-launch seeding, relaunch persistence and transfer/delete balance consistency in the simulator.

The test suite is written and checked in but its results are **not** claimed here.

## Next phases

Phase 2: full Transactions tab with date-grouped list, calendar ledger, search and filters, category management, edit/delete flows.
Phase 3: accounts management, budgets (overall + category with alerts/history), asset calculations, statistics hub + monthly reports.
Phase 4: savings goals, subscriptions, debt/credit cards, AI assistant with explicit confirmation boundaries, import/export/backup.
Phase 5: consistency and UI test passes, performance, dark-mode, accessibility and data-recovery verification.

No AI bank-connectivity is claimed or implemented. No external bill upload happens without explicit user action.
