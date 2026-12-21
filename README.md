# FinFlow

**Your Money, Beautifully Organized.**
让每一笔收支都清晰可见。

FinFlow is a native iOS personal-finance app built with **SwiftUI, SwiftData and Swift Charts**, using Apple's **iOS 26 Liquid Glass** APIs for its interactive surfaces. This repository contains the complete Phase 1 deliverable: the visual system, an interactive Home dashboard and a real add-entry sheet backed by a single local SwiftData store.

> **Phase 1 scope.** Home, the four-item native Liquid Glass `UITabBar` with an independent glass `+` button, the top glass toolbar, the add-entry sheet for expense / income / transfer, entry details with confirmed delete, asset details and a derived finance-pulse sheet are implemented. The other tab slots are honest placeholders for later phases, not fake screens.

| Home · Light | Add entry · Light | Home · Dark |
| --- | --- | --- |
| ![Home light](preview/native/home-light.png) | ![Add entry light](preview/native/add-entry-filled-light.png) | ![Home dark](preview/native/home-dark.png) |

The images above are **real iOS Simulator captures** produced by the GitHub Actions macOS runner (macOS 26, Xcode 26.6, iOS 26.5 Simulator, iPhone 17 Pro). The Liquid Glass toolbar, native `UITabBar` capsule with its system selection lens, the `35` badge on 账单, and the independent `.glass` `+` button are rendered by Apple's iOS 26 APIs.

The organized simulator evidence set is [`preview/native/`](preview/native/README.md): Home (light/dark), add-entry sheet (empty, filled, transfer, dark), the current **Statistics placeholder** (light/dark), bottom-navigation crops and the operation GIF/MP4. The Statistics tab is an intentional Phase 1 placeholder, not a finished statistics dashboard. Real-device photos/screenshots are in [`preview/device/`](preview/device/README.md). The separate browser design-QA mirror in `preview/` uses CSS glass and is **not** native acceptance evidence. See [Verification](#verification), [`docs/NATIVE_AUDIT.md`](docs/NATIVE_AUDIT.md) and [`docs/RELEASE_AND_DEVICE.md`](docs/RELEASE_AND_DEVICE.md).

## What is in Phase 1

- **Design system** — `FinFlowTheme.swift`: colour, typography, spacing, radius, semantic income / expense / transfer tints, light + dark tokens. `DESIGN.md` is the written design contract.
- **Native Liquid Glass layer** — `FinFlowGlass.swift`:
  - `.glassEffect(.regular…)` and `.glassEffect(.regular.interactive(), in:)` on iOS 26.
  - `GlassEffectContainer` (through `FinFlowGlassGroup`) as a design-system helper for grouping glass shapes; the bottom navigation is now a native `UITabBar` and no longer needs it.
  - `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` for secondary icon buttons and the independent add button.
  - `.buttonStyle(.glassProminent)` + tint for the add-sheet save action.
  - Opaque `Reduce Transparency` fallback and an iOS 17–25 system-material fallback for the SwiftUI glass surfaces. The native `UITabBar` uses UIKit's system appearance on every OS version.
- **Native Liquid Glass tab bar** — a UIKit `UITabBar` embedded through `UIViewRepresentable` with exactly four `UITabBarItem`s: 首页、账单、统计、我的. On iOS 26+ the system draws the Liquid Glass capsule, selected lens, press lift and stretch/inertia animation; the app does not use SwiftUI `TabView` glass imitation or draw the lens itself. The 账单 item shows the native badge `35`. The `+` is a separate SwiftUI `.buttonStyle(.glass)` circular button placed to the right (58 pt, 10 pt gap, 18 pt side margins); the tab bar frame reserves that width. A `UITabBarDelegate` callback updates the SwiftUI `selectedTab` state. Content keeps extra bottom padding (Home 124 pt, placeholders 108 pt) so the last rows scroll clear of the bar.
- **Top glass toolbar** — avatar, time-aware greeting, date, finance-pulse button and a persisted hide-amounts eye.
- **Home** — greeting, navy total-balance hero card, quick actions, monthly overview with savings-rate progress, six recent entries, real Swift Charts 7-day / 30-day / this-month spending trend, privacy footnote.
- **Add-entry sheet** — type switcher, decimal amount input, horizontal category picker, account menu, date/time pickers, note, removable tags, single photo attachment via `PhotosPicker`, sticky native glass save button.
- **Real persistence** — expense, income and transfer records insert into SwiftData. Transfers update both accounts and never enter income/expense summaries. Deleting an entry restores derived balances.
- **Supporting sheets** — entry detail + confirmed delete, account/asset detail, and a “财务动态” sheet whose copy is computed from the actual ledger (no canned “AI” claims).
- **Tests** — `FinFlowTests/FinanceCalculatorTests.swift` (5 unit tests: seed totals, transfer rules, Decimal precision, delete rollback, 7-day trend boundaries) and `FinFlowUITests/FinFlowUITests.swift` (2 XCUITests: opens the independent `+`, enters ¥35, saves, and asserts the live Home balance drops to ¥28,525.00; and verifies the native `UITabBar` contains the four tabs, switches content, and keeps the independent add button available). **All 7 tests passed** in both the Xcode 26.6 / iOS 26.5 and Xcode 27.3 / iOS 27.2 simulator CI runs on commit `32c6f6c`.

## Native Liquid Glass usage

| Surface | API |
| --- | --- |
| Top toolbar, add-sheet type switcher | `.glassEffect(.regular.interactive(), in: Capsule(style: .continuous))` |
| Bottom navigation | Native UIKit `UITabBar` via `UIViewRepresentable`; iOS 26+ renders its own Liquid Glass capsule and selection lens. `badgeValue = "35"` on 账单 |
| Sheet close buttons | `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` |
| Independent add button | `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` + `.controlSize(.large)` |
| Save button | `.buttonStyle(.glassProminent)` + `.tint(FinFlowColor.brand)` |
| Grouped glass helper | `GlassEffectContainer(spacing:)` in `FinFlowGlassGroup` (not used by the native tab bar) |
| Fallbacks | opaque surface when Reduce Transparency is on; `ultraThinMaterial` + edge highlight on iOS 17–25 for the SwiftUI glass surfaces |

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
├─ FinFlowUITests/                    XCUITests: add-expense flow + native tab bar (2)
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
| XCUITest | 2 tests passed — add-expense flow (18.124 s; 15.897 s when rerun for recording) and native tab bar flow (19.404 s): verifies `app.tabBars` exists with four tab identifiers, switches 账单/统计/我的/首页, and checks the independent add button opens the sheet |
| Latest Xcode 26.6 CI run | [Actions run 50749132919](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132919) — commit `32c6f6c`, push, **success**; 5 unit + 2 XCUITest pass, new native-tab-bar simulator captures and recording |
| Xcode 27.3 Release pipeline | [Actions run 50749132810](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132810) — commit `32c6f6c`, **success**. Xcode **27.3 (27C47)**, **iphoneos 27.3**; 5 unit + 2 XCUITest passed on iOS 27.2 simulator (iPhone 18 Pro Max); `ARCHIVE SUCCEEDED` for Release / generic iOS. Artifact `finflow-ipa-3-1` is **unsigned** (no Apple Developer signing secrets configured yet) and contains the `.ipa`, `.xcarchive` and metadata. |
| Real-device verification | **Passed on iPhone 18 Pro Max, iOS 27.3**, build 3 — local Sideloadly signing of the Release archive, installed as `com.finflow.app.SM72878BYQ`; native 4-tab `UITabBar` + independent `.glass` add button rendered, tabs switch with the native selection lens, add sheet opens, scrolled content clears the bar, dark mode verified. Evidence: [`preview/device/`](preview/device/README.md). |
| Targeted stats capture | [Actions run 50751193566](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50751193566) — commit `32c6f6c`, `workflow_dispatch`, **success**; captured the Statistics tab light/dark with the new native tab bar. The test suite was **not** rerun. |

Release/signing details, required GitHub Actions secrets and the local fallback are in [`docs/RELEASE_AND_DEVICE.md`](docs/RELEASE_AND_DEVICE.md). The latest CI artifact (commit `32c6f6c`, run `50749132810`) is downloaded from [the artifact API](https://api.github.com/repos/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/artifacts/17415776844/zip) with GitHub authentication. It is still **unsigned**, because no Apple Developer signing secrets are configured; the device build was signed locally with Sideloadly.

The organized simulator capture set is in `preview/native/` (see its [README](preview/native/README.md) for provenance):

- `home-light.png`, `home-dark.png` — new native `UITabBar` with badge `35` and independent glass `+`
- `add-entry-empty-light.png` (empty, disabled save state)
- `add-entry-filled-light.png` (¥35 prefilled, enabled glass save state)
- `add-entry-transfer-light.png`
- `add-entry-filled-dark.png`
- `statistics-light.png`, `statistics-dark.png` — **the current Statistics placeholder** (Phase 3), now with the native tab bar
- `bottom-navigation-light.png`, `bottom-navigation-dark.png` — bottom 500 px crops of the new Home captures showing the native tab bar
- `operation-add-expense.gif`, `operation-add-expense.mp4` — trimmed real simulator recording of the XCUITest add-expense flow on the new build

Home/add screenshots and the add-flow recording come from run `50749132919` (commit `32c6f6c`); the Statistics captures come from run `50751193566`. Bottom-navigation images are crops, not separate simulator captures. Earlier simulator evidence remains under `preview/screenshots/` and `preview/screenshots/native-*.png`.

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
- Automated assertions for the native lens animation curve — XCUITest asserts the native tab bar, tab switching and independent add button; the system-rendered lens stretch/squeeze is evidenced by the real-device screen recording (`preview/device/native-tabbar-lens.mp4`) and simulator captures.

Three `FINFLOW_DEBUG_*` environment hooks used for deterministic simulator captures are compiled only under `#if DEBUG` and never run in Release: `FINFLOW_DEBUG_SELECT_TAB` (choose the initial tab), `FINFLOW_DEBUG_OPEN_ADD` (open the add sheet) and `FINFLOW_DEBUG_AMOUNT` (prefill an amount). Both the Xcode 26.6 CI run (`50749132919`) and the Xcode 27.3 Release run (`50749132810`) on commit `32c6f6c` executed the tests with these hooks present; the simulator screenshots use the tab/open/amount hooks.

## Browser design-QA mirror

[`preview/index.html`](preview/index.html) is a **separate browser mirror** for layout review on Windows. It is excluded from the Xcode target (0 references in `project.pbxproj`) and its CSS `backdrop-filter` is not native Liquid Glass.

```bash
cd preview
node serve.mjs        # http://127.0.0.1:4173/
```

The mirror keeps its own in-memory JS ledger that resets on reload. It matches the native seed values, and the add flow updates the visible total, expense and recent row (verified with Playwright: input `35` → save → total ¥28,525.00, expense ¥3,275.00, net ¥5,225.00). It cannot read or mutate the app's SwiftData store, so it cannot conflict with native data. The browser mirror still depicts the earlier custom-dock prototype; it has not been updated to the native `UITabBar` design and remains supplementary only. Native simulator evidence lives only in `preview/native/` and the legacy native captures; real-device evidence lives in `preview/device/`.

## Next phases

Phase 2: full Transactions tab with date-grouped list, calendar ledger, search and filters, category management, edit/delete flows.
Phase 3: accounts management, budgets (overall + category with alerts/history), asset calculations, statistics hub + monthly reports.
Phase 4: savings goals, subscriptions, debt/credit cards, AI assistant with explicit confirmation boundaries, import/export/backup.
Phase 5: consistency and UI test passes, performance, dark-mode, accessibility and data-recovery verification.

No AI bank-connectivity is claimed or implemented. No external bill upload happens without explicit user action.
