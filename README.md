# FinFlow

**Your Money, Beautifully Organized.**
让每一笔收支都清晰可见。

FinFlow is a native iOS personal-finance app built with **SwiftUI, SwiftData and Swift Charts**, using Apple's **iOS 26 Liquid Glass** APIs for its interactive surfaces. This repository contains the complete Phase 1 deliverable: the visual system, an interactive Home dashboard and a real add-entry sheet backed by a single local SwiftData store.

> **Phase 1 scope.** Home, the five-slot floating Dock, the top glass toolbar, the add-entry sheet for expense / income / transfer, entry details with confirmed delete, asset details and a derived finance-pulse sheet are implemented. The other tab slots are honest placeholders for later phases, not fake screens.

| Home · Light | Add entry · Light | Home · Dark |
| --- | --- | --- |
| ![Home light](preview/screenshots/native-home-light.png) | ![Add entry light](preview/screenshots/native-add-filled-light.png) | ![Home dark](preview/screenshots/native-home-dark.png) |

The images above are **real iOS Simulator captures** produced by the GitHub Actions macOS runner (macOS 26, Xcode 26.6, iOS 26.5 Simulator, iPhone 17 Pro). The Liquid Glass toolbar/Dock and `glassProminent` buttons are rendered by Apple's iOS 26 APIs. `preview/` still contains the earlier browser design-QA mirror and the full native screenshot set; see [Verification](#verification).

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
- **Tests** — `FinFlowTests/FinanceCalculatorTests.swift` (5 unit tests: seed totals, transfer rules, Decimal precision, delete rollback, 7-day trend boundaries) and `FinFlowUITests/FinFlowUITests.swift` (XCUITest: opens the centre `+`, enters ¥35, saves, and asserts the live Home balance drops to ¥28,525.00); **all 6 passed on the iOS 26.5 Simulator** in CI.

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
├─ FinFlowTests/                      XCTest / SwiftData tests (5)
├─ FinFlowUITests/                    XCUITest add-expense flow (1)
├─ .github/workflows/ios-ci.yml       macOS 26 + Xcode 26 CI, tests and simulator captures
├─ preview/                           Native simulator captures + browser design-QA mirror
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

## Verification

There is no macOS host in the local Windows workspace, so native iOS Simulator verification runs through GitHub Actions on a genuine Apple toolchain:

| Item | Verified result |
| --- | --- |
| Runner | GitHub-hosted `macos-26-arm64`, macOS 26.7.3 |
| Xcode | **Xcode 26.6** (17F113) |
| Simulator | iOS 26.5 runtime, iPhone 17 Pro (plus other iPhone 17-family devices available) |
| App target | Builds and launches successfully with the iOS 26 SDK |
| XCTest | 5 unit tests, 0 failures — `TEST SUCCEEDED` |
| XCUITest | 1 test passed — taps the centre `+`, enters ¥35, saves, and verifies the real Home balance falls from ¥28,560.00 to ¥28,525.00 |
| Native screenshots | Home light/dark, add-entry empty/filled/transfer light, add-entry filled dark — all captured with `simctl io screenshot` after a clean reinstall |
| Workflow | [`.github/workflows/ios-ci.yml`](.github/workflows/ios-ci.yml), run on every push to `main` |
| Latest verified run | [Actions run 50641451344](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50641451344) (commit `197681b`) |

The full native capture set is in `preview/screenshots/native-*.png`:

- `native-home-light.png`, `native-home-dark.png`
- `native-add-expense-light.png` (empty, disabled save state)
- `native-add-filled-light.png` (¥35 prefilled, enabled glass save state)
- `native-add-transfer-light.png`
- `native-add-expense-dark.png`

The CI history is useful to state precisely:

- First run: compiled the app but failed compiling the test file because XCTest also defines a `Category` type; tests now use `FinFlow.Category`.
- Second run: green unit tests, native Home captures.
- XCUITest run: the UI flow itself worked, but my assertion expected an expense to raise the balance; the app correctly showed ¥28,525.00. The assertion was fixed.
- Latest run (`197681b`): 5 unit tests + 1 XCUITest pass, and all six native simulator captures are produced from a clean install.

Local checks still performed on Windows:

- All 35 Swift files parse with a tree-sitter Swift grammar (0 syntax errors).
- `project.pbxproj` parses with the `xcode` npm parser: 2 native targets, 35 Swift references, 6 build configurations.
- Browser QA mirror screenshots were inspected at 393×852, 375×812 and 430×932, light and dark.
- JavaScript syntax checks for the preview and project generator pass.

Still **not** verified:

- A physical iPhone (only the iPhone 17 Pro / iOS 26.5 simulator has been exercised).
- iOS 17–25 fallback rendering; the CI run uses only iOS 26.5.
- Reduce Motion / Reduce Transparency, VoiceOver and large Dynamic Type at accessibility sizes.
- Remaining UI automation: income and transfer entry, tags, `PhotosPicker`, date/time pickers, edit/delete, and transfer balance checks. The expense add flow and decimal-keyboard entry are now covered by XCUITest.
- First-launch vs relaunch persistence in the simulator (XCUITest verifies the live in-session save and balance update; relaunch recovery is not yet asserted).
- Release/archive signing and App Store validation.

The two `FINFLOW_DEBUG_*` environment hooks used for deterministic simulator captures are compiled only under `#if DEBUG` and never run in Release.

## Next phases

Phase 2: full Transactions tab with date-grouped list, calendar ledger, search and filters, category management, edit/delete flows.
Phase 3: accounts management, budgets (overall + category with alerts/history), asset calculations, statistics hub + monthly reports.
Phase 4: savings goals, subscriptions, debt/credit cards, AI assistant with explicit confirmation boundaries, import/export/backup.
Phase 5: consistency and UI test passes, performance, dark-mode, accessibility and data-recovery verification.

No AI bank-connectivity is claimed or implemented. No external bill upload happens without explicit user action.
