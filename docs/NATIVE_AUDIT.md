# FinFlow — Native source, Liquid Glass and verification audit

This document records what is actually in the native project, which Apple APIs the glass surfaces use, and what has been verified on the macOS CI runner. The local workspace is Windows and has no Xcode/Swift toolchain.

> **Release / real-device update (2026-12-21):** sections 1–6 below describe the Phase 1 simulator baseline. The new Xcode 27.3 Release Archive + IPA workflow, signing requirements and successful iPhone 18 Pro Max (iOS 27.3) verification are recorded in [`RELEASE_AND_DEVICE.md`](RELEASE_AND_DEVICE.md).

## 1. Native source organization

The Xcode project contains **36 Swift files**: 34 app sources, 1 XCTest file and 1 XCUITest file.

| Location | Contents |
| --- | --- |
| `FinFlow/App/` | `FinFlowApp` (single SwiftData container + seeding), `RootView` (tab shell, Dock, add sheet, DEBUG-only capture hooks) |
| `FinFlow/DesignSystem/` | Design tokens, native glass modifier/group, shared controls, money text, press styles |
| `FinFlow/Models/` | SwiftData models: `Account`, `AccountType`, `Category`, `Transaction`, `TransactionKind`, `Transfer`, `LedgerEntry`, `UserProfile` |
| `FinFlow/Data/` | `FinanceCalculator`, `SeedData`, `FinFlowFormat` |
| `FinFlow/Features/Home/` | `HomeView`, `HomeViewModel`, balance card, top glass toolbar, monthly overview, quick actions, recent rows, spending trend chart |
| `FinFlow/Features/AddTransaction/` | Add-entry sheet, type picker, category picker, inputs, validation, save bar |
| `FinFlow/Features/Shared/` | Entry detail, asset detail, finance pulse, sheet header |
| `FinFlow/Features/Navigation/` | `AppTab`, `FloatingTabBar` |
| `FinFlow/Features/Placeholder/` | Reusable honest “next phase” tab placeholder |
| `FinFlow/Resources/` | Asset catalog and app icon |
| `FinFlowTests/` | 5 XCTest cases over SwiftData + `FinanceCalculator` |
| `FinFlowUITests/` | 1 XCUITest add-expense flow |

`FinFlow.xcodeproj` is checked in and reproducible via `node scripts/generate_xcodeproj.mjs`.

Local structural checks on the current tree:

- `project.pbxproj` parses with the `xcode` npm parser.
- 3 native targets: `FinFlow`, `FinFlowTests`, `FinFlowUITests`.
- 36 Swift file references; **0** references to `preview/`.
- `IPHONEOS_DEPLOYMENT_TARGET = 17.0`; `SWIFT_VERSION = 5.0`.
- All 36 Swift files parse with the tree-sitter Swift grammar: **0 error/missing nodes**.

The browser mirror (`preview/index.html`, `preview.js`, `preview.css`, `serve.mjs`) and docs are not part of the app target.

## 2. Build environment and deployment settings

| Item | Value | How verified |
| --- | --- | --- |
| Deployment target | **iOS 17.0** | `project.pbxproj` (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`) and `-target arm64-apple-ios17.0-simulator` in CI compile commands |
| Swift language mode | **Swift 5.0** | `project.pbxproj` (`SWIFT_VERSION = 5.0`) |
| Xcode | **Xcode 26.6 (17F113)** | Selected app `/Applications/Xcode_26.6.0.app`; `xcodebuild -version` in Actions logs |
| Simulator SDK | **iphonesimulator 26.5**, `iPhoneSimulator26.5.sdk` (build `23F81a`) | `xcrun --sdk iphonesimulator --show-sdk-version` / `--show-sdk-path` in run 50714218222 |
| Runner | GitHub-hosted `macos-26-arm64`, macOS 26.7.3 | Actions runner image / earlier verification |
| Test simulator | iPhone 17 Pro, iOS 26.5 runtime (23F77), 402 × 874 pt, 1206 × 2622 px captures | Actions run 50651813733 logs and image dimensions |
| Targeted capture simulator | iPhone 17 Pro (UDID `E532DC3C-...`), light and dark | Actions run 50714218222 logs and artifacts |

The deployment floor (iOS 17.0) and the build SDK (iOS 26.5) are intentionally different: the app builds with the iOS 26 SDK so it can call the Liquid Glass APIs, then gates those calls at runtime with `#available(iOS 26.0, *)` and below that uses system-material fallbacks.

## 3. Native Liquid Glass audit

All real Liquid Glass rendering goes through Apple's iOS 26 SwiftUI APIs. No custom blur or browser CSS is used by the app.

| Surface | Code location | iOS 26 API | Earlier-system fallback |
| --- | --- | --- | --- |
| Shared glass modifier | `FinFlow/DesignSystem/FinFlowGlass.swift:14–29` | Line 22: `glassEffect(interactive ? .regular.interactive() : .regular, in: shape)` under `#available(iOS 26.0, *)` at line 21 | `ultraThinMaterial` + tint + edge stroke + shadow at lines 23–28; opaque surface when Reduce Transparency is on at lines 16–20, checked before the availability branch |
| Glass grouping | `FinFlowGlass.swift:76–94` | Line 87: `GlassEffectContainer(spacing:)` under availability at line 86 | Content laid out unchanged |
| Floating bottom Dock | `FinFlow/Features/Navigation/FloatingTabBar.swift:17–28` | `FinFlowGlassGroup(spacing: 14)` (line 17) + `.ffGlass(in: Capsule(style: .continuous), interactive: true)` (line 27) | Same modifier's material fallback |
| Top toolbar | `FinFlow/Features/Home/HomeTopBar.swift:86` | `.ffGlass(in: Capsule(style: .continuous), interactive: true)` | Material fallback |
| Add-sheet type switcher | `FinFlow/Features/AddTransaction/AddTransactionComponents.swift:42` | `.ffGlass(in: Capsule(style: .continuous), interactive: true)` | Material fallback |
| Round close buttons | `FinFlow/DesignSystem/FinFlowComponents.swift:63–90` | Lines 75–76: `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` under availability at line 69 | Custom button with `.ffGlass(in: Circle(), interactive: true)` |
| Centre add (`+`) button | `FinFlow/Features/Navigation/FloatingTabBar.swift:83–99` | Lines 93–96: `.buttonStyle(.glassProminent)`, `.buttonBorderShape(.circle)`, `.controlSize(.large)`, `.tint(FinFlowColor.brand)` under availability at line 84 | Own gradient circle button |
| Add-sheet save button | `FinFlow/Features/AddTransaction/AddTransactionSheet.swift:439–462` | Lines 444–447: `.buttonStyle(.glassProminent)`, `.buttonBorderShape(.roundedRectangle(radius: 16))`, `.controlSize(.large)`, `.tint(FinFlowColor.brand)` under availability at line 440 | `FFPrimaryButtonStyle` |

Notes:

- `.glassEffect(.clear)` is deliberately not used; the app uses `.regular` / `.regular.interactive()` for legibility.
- The balance card, overview cards, list rows, inputs, category tiles and charts are intentionally solid surfaces (`ffCard`, `ffInputCard`, or system background). Glass is limited to the navigation, toolbar, sheet controls and primary actions.
- The Dock is a custom capsule inside `GlassEffectContainer` rather than a stock `TabView`, because Phase 1 needs a raised centre primary action. The glass is still system-rendered; taps, selection traits, haptics and safe-area layout remain app-managed.
- The browser mirror's CSS glass (`backdrop-filter` etc.) has no role in the native app and is not native acceptance evidence.

## 4. Checks actually run

### Latest full native test run

GitHub Actions **run 50651813733** — *FinFlow iOS CI*, push on `main`, commit `c5f3479`, job 156294853568, conclusion **success**:

- Xcode 26.6 (17F113), iOS 26.5 Simulator, iPhone 17 Pro.
- 5 XCTest cases in `FinanceCalculatorTests`: all passed, 0 failures, 0.035 s total.
- 1 XCUITest `testAddExpenseFromCentreButtonUpdatesHomeBalance`: passed in 17.243 s.
- The same UI test was run again while recording the simulator video: passed in 15.104 s.
- `** TEST SUCCEEDED **`.
- Build + clean-install simulator screenshots and recording completed.

This is the latest run in which the test suite itself was executed.

### Targeted native capture run

GitHub Actions **run 50714218222** — *FinFlow Native Capture (targeted)*, `workflow_dispatch`, commit `37ea067`, job 156491486205, conclusion **success**:

- The workflow recorded `iphonesimulator` SDK 26.5 and built the app for the simulator (`** BUILD SUCCEEDED **`). This build includes the DEBUG-only `FINFLOW_DEBUG_SELECT_TAB` hook in `RootView`.
- It captured `statistics-light.png` and `statistics-dark.png` from the real simulator and uploaded artifact `finflow-native-statistics-capture`.
- It did **not** run XCTest/XCUITest; the test results above remain from run 50651813733.

No remote macOS / noVNC workflow remains in the repository; that temporary attempt was stopped and its workflow removed.

### Local Windows checks (current tree)

- 36 Swift files parsed with tree-sitter Swift: 0 syntax errors.
- `project.pbxproj` parsed with the `xcode` package: 3 targets, 36 Swift references, 0 `preview/` references.
- Browser mirror interaction verified with Playwright: amount `35` → save → total ¥28,525.00, expense ¥3,275.00, net ¥5,225.00, and the recent list updates. This is a browser-only check.

### Not verified

- Physical iPhone hardware.
- iOS 17–25 fallback rendering (CI exercises iOS 26.5 only).
- Reduce Transparency / Reduce Motion, VoiceOver and large Dynamic Type.
- Income/transfer entry, tags, PhotosPicker, date/time pickers and edit/delete UI automation.
- Relaunch persistence / first-launch seeding in UI automation (the unit suite covers seed idempotence; the UI test covers in-session save + balance recomputation).
- Release/archive signing and App Store validation.

## 5. Screenshots and recording

The organized native evidence set is `preview/native/`; see [`../preview/native/README.md`](../preview/native/README.md) for the file list and provenance.

- Home, add-entry and the recording come from run **50643895606** (commit `56fc279`).
- Statistics light/dark (the current Phase 1 placeholder) come from run **50714218222** (commit `37ea067`).
- Bottom-navigation images are crops of the real Home captures.
- `statistics-*.png` is **not** a finished statistics dashboard: the Statistics hub is a Phase 3 feature and the current tab shows `PhasePlaceholderView`.

## 6. Browser mirror isolation and data parity

- `preview/` is static QA material and is excluded from the Xcode project (0 preview references in `project.pbxproj`).
- Native data lives only in the app's SwiftData store. Money is `Decimal`; account balances are derived from initial balance plus transactions and transfers. Seed totals: total **¥28,560.00**, income **¥8,500.00**, expense **¥3,240.00**, net **¥5,260.00**, savings rate 61.9%.
- The browser mirror keeps its own **in-memory** JS ledger. Its initial numbers match the native seed, and its add flow applies the same visible arithmetic (adding an expense lowers the total and raises expense). It has no SwiftData access, no persistence and resets on reload, so it cannot conflict with or mutate native app data.
- Browser QA screenshots and `preview/native/` captures are kept separate; only the latter are native simulator evidence.
