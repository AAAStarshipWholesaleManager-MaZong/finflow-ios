# FinFlow

**Your Money, Beautifully Organized.**
让每一笔收支都清晰可见。

FinFlow is a native iOS personal-finance app built with **SwiftUI, SwiftData and Swift Charts**, using Apple's **iOS 26 Liquid Glass** APIs for its interactive surfaces. This repository contains the complete Phase 1 deliverable: the visual system, an interactive Home dashboard and a real add-entry sheet backed by a single local SwiftData store.

> **Phase 1 scope.** Home, the five-slot floating Dock, the top glass toolbar, the add-entry sheet for expense / income / transfer, entry details with confirmed delete, asset details and a derived finance-pulse sheet are implemented. The other tab slots are honest placeholders for later phases, not fake screens.

| Home · Light | Add entry · Light | Home · Dark |
| --- | --- | --- |
| ![Home light](preview/native/home-light.png) | ![Add entry light](preview/native/add-entry-filled-light.png) | ![Home dark](preview/native/home-dark.png) |

The images above are **real iOS Simulator captures** produced by the GitHub Actions macOS runner (macOS 26, Xcode 26.6, iOS 26.5 Simulator, iPhone 17 Pro). The Liquid Glass toolbar/Dock and `glassProminent` buttons are rendered by Apple's iOS 26 APIs.

The organized simulator evidence set is [`preview/native/`](preview/native/README.md): Home (light/dark), add-entry sheet (empty, filled, transfer, dark), the current **Statistics placeholder** (light/dark), bottom-navigation crops and the operation GIF/MP4. The Statistics tab is an intentional Phase 1 placeholder, not a finished statistics dashboard. Real-device photos/screenshots are in [`preview/device/`](preview/device/README.md). The separate browser design-QA mirror in `preview/` uses CSS glass and is **not** native acceptance evidence. See [Verification](#verification), [`docs/NATIVE_AUDIT.md`](docs/NATIVE_AUDIT.md) and [`docs/RELEASE_AND_DEVICE.md`](docs/RELEASE_AND_DEVICE.md).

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
├─ .github/workflows/native-capture.yml  Dispatch-only: build + capture one tab when a capture is missing
├─ .github/workflows/ios-release.yml  Xcode 27 Release Archive + IPA (signed if secrets configured, otherwise unsigned)
├─ preview/native/                    Organized native simulator screenshots + operation GIF/MP4
├─ preview/device/                    Real iPhone 18 Pro Max (iOS 27.3) verification screenshots + iCast live window
├─ preview/                           Browser design-QA mirror (separate from the app) + legacy native copies
├─ design/app-icon.html               App icon source
├─ scripts/generate_xcodeproj.mjs     Reproducible project file generator
├─ DESIGN.md                          Design contract / tokens / glass rules
├─ docs/PHASE_1.md                    Detailed scope, verification and next steps
├─ docs/NATIVE_AUDIT.md               Liquid Glass API audit, source map and simulator verification evidence
└─ docs/RELEASE_AND_DEVICE.md         Release Archive/IPA pipeline, signing requirements, real-device results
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

There is no macOS host in the local Windows workspace, so native iOS builds and simulator verification run through GitHub Actions on a genuine Apple toolchain. The baseline simulator table below uses Xcode 26.6; the Xcode 27.3 Release/real-device pipeline is documented after it.

| Item | Verified result |
| --- | --- |
| Runner | GitHub-hosted `macos-26-arm64`, macOS 26.7.3 |
| Xcode | **Xcode 26.6** (17F113) |
| Xcode build SDK | **iphonesimulator 26.5** (`iPhoneSimulator26.5.sdk`) |
| Simulator | iPhone 17 Pro, iOS 26.5 runtime (23F77), 402 × 874 pt; captures are 1206 × 2622 px |
| Deployment target | **iOS 17.0**; `SWIFT_VERSION = 5.0` |
| App target | Builds and launches successfully with the iOS 26.5 SDK |
| XCTest | 5 unit tests, 0 failures — `TEST SUCCEEDED` |
| XCUITest | 1 test passed (16.324 s; 15.280 s when rerun for the recording) — taps the centre `+`, enters ¥35, saves, and verifies the real Home balance falls from ¥28,560.00 to ¥28,525.00 |
| Latest Xcode 26.6 CI run | [Actions run 50739123827](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50739123827) — commit `7d023b8`, push, **success**; 5 unit + 1 XCUITest pass, simulator captures and recording |
| Xcode 27.3 Release pipeline | [Actions run 50739123927](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50739123927) — commit `7d023b8`, **success**. Xcode **27.3 (27C47)**, **iphoneos 27.3**; 5 unit + 1 XCUITest passed on iOS 27.2 simulator (iPhone 18 Pro Max); `ARCHIVE SUCCEEDED` for Release / generic iOS. Artifact `finflow-ipa-1-1` is **unsigned** (no Apple Developer signing secrets configured yet). |
| Real-device verification | **Passed on iPhone 18 Pro Max, iOS 27.3** — local Sideloadly signing of the Release archive, installed as `com.finflow.app.SM72878BYQ`; launch, Home, add expense, balance update, persistence, bottom navigation, Liquid Glass, dark mode and layout checked. Evidence: [`preview/device/`](preview/device/README.md). |
| Targeted build/capture run | [Actions run 50714218222](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50714218222) — commit `37ea067`, `workflow_dispatch`, **success**; built the Debug app and captured the Statistics tab in light/dark. The test suite was **not** rerun. |

Release/signing details, required GitHub Actions secrets and the local fallback are in [`docs/RELEASE_AND_DEVICE.md`](docs/RELEASE_AND_DEVICE.md). The first CI artifact (commit `7d023b8`) is downloaded from [the artifact API](https://api.github.com/repos/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/artifacts/17411222993/zip) with GitHub authentication. The workflow now also uploads the `.xcarchive`; the next dispatched run produces the updated artifact.

The organized native capture set is in `preview/native/` (see its [README](preview/native/README.md) for provenance):

- `home-light.png`, `home-dark.png`
- `add-entry-empty-light.png` (empty, disabled save state)
- `add-entry-filled-light.png` (¥35 prefilled, enabled glass save state)
- `add-entry-transfer-light.png`
- `add-entry-filled-dark.png`
- `statistics-light.png`, `statistics-dark.png` — **the current Statistics placeholder**, not a finished statistics dashboard (Phase 3)
- `bottom-navigation-light.png`, `bottom-navigation-dark.png` — bottom crops of the real Home captures
- `operation-add-expense.gif`, `operation-add-expense.mp4` — trimmed real simulator recording of the XCUITest add-expense flow

Home, add-entry screenshots and the raw recording come from run `50643895606` (commit `56fc279`). The earlier native files remain available under `preview/screenshots/native-*.png`. Bottom-navigation images are crops, not separate simulator captures.

Local checks on the current tree:

- All **36** Swift files (34 app + 1 unit test + 1 UI test) parse with a tree-sitter Swift grammar: 0 syntax errors.
- `project.pbxproj` parses with the `xcode` npm parser: **3** native targets, **36** Swift references, and **0** references to `preview/`.
- CI compile commands show `-target arm64-apple-ios17.0-simulator`; the project file sets `IPHONEOS_DEPLOYMENT_TARGET = 17.0`.
- Browser QA mirror screenshots were inspected at 393×852, 375×812 and 430×932, light and dark.
- JavaScript syntax checks for the preview and project generator pass.

Still **not** verified:

- iOS 17–25 fallback rendering; CI runs on Xcode 26.6 / iOS 26.5 and Xcode 27.3 / iOS 27.2 simulators, and the real device is iOS 27.3.
- Reduce Motion / Reduce Transparency, VoiceOver and large Dynamic Type at accessibility sizes.
- Remaining UI automation: income and transfer entry, tags, `PhotosPicker`, date/time pickers, edit/delete, and transfer balance checks. The expense add flow and decimal-keyboard entry are covered by XCUITest.
- In-simulator relaunch persistence automation (the real-device relaunch was verified via native tooling; the XCTest UI flow still asserts only the in-session save).
- **CI-signed IPA** — the workflow currently exports an unsigned Release IPA because no Apple Developer signing secrets are configured. Local Sideloadly signing produced an installable build for the real-device checks.
- App Store validation/upload and long-duration stability on device.

Three `FINFLOW_DEBUG_*` environment hooks used for deterministic simulator captures are compiled only under `#if DEBUG` and never run in Release: `FINFLOW_DEBUG_SELECT_TAB` (choose the initial tab), `FINFLOW_DEBUG_OPEN_ADD` (open the add sheet) and `FINFLOW_DEBUG_AMOUNT` (prefill an amount). Both the Xcode 26.6 CI run and the Xcode 27.3 Release run on commit `7d023b8` executed the tests with these hooks present; the simulator screenshots use the tab/open/amount hooks.

## Browser design-QA mirror

[`preview/index.html`](preview/index.html) is a **separate browser mirror** for layout review on Windows. It is excluded from the Xcode target (0 references in `project.pbxproj`) and its CSS `backdrop-filter` is not native Liquid Glass.

```bash
cd preview
node serve.mjs        # http://127.0.0.1:4173/
```

The mirror keeps its own in-memory JS ledger that resets on reload. It matches the native seed values, and the add flow updates the visible total, expense and recent row (verified with Playwright: input `35` → save → total ¥28,525.00, expense ¥3,275.00, net ¥5,225.00). It cannot read or mutate the app's SwiftData store, so it cannot conflict with native data. Native simulator evidence lives only in `preview/native/` and the legacy native captures; real-device evidence lives in `preview/device/`.

## Next phases

Phase 2: full Transactions tab with date-grouped list, calendar ledger, search and filters, category management, edit/delete flows.
Phase 3: accounts management, budgets (overall + category with alerts/history), asset calculations, statistics hub + monthly reports.
Phase 4: savings goals, subscriptions, debt/credit cards, AI assistant with explicit confirmation boundaries, import/export/backup.
Phase 5: consistency and UI test passes, performance, dark-mode, accessibility and data-recovery verification.

No AI bank-connectivity is claimed or implemented. No external bill upload happens without explicit user action.
