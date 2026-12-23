# FinFlow — Native source, Liquid Glass and verification audit

This document records what is actually in the native project, which Apple APIs the glass surfaces use, and what has been verified on the macOS CI runner. The local workspace is Windows and has no Xcode/Swift toolchain.

> **Release / real-device update (2026-12-21):** sections 1–6 below describe the Phase 1 audit. The Xcode 27.3 Release Archive + IPA workflow, signing requirements and successful iPhone 18 Pro Max (iOS 27.3) verification are recorded in [`RELEASE_AND_DEVICE.md`](RELEASE_AND_DEVICE.md).
>
> **Native tab bar redesign (commit `32c6f6c`, 2026-12-21):** the custom SwiftUI floating Dock has been replaced by a native UIKit `UITabBar` (four items) bridged with `UIViewRepresentable`, plus an independent SwiftUI `.buttonStyle(.glass)` circular `+` button. The 账单 tab uses `tabBarItem.badgeValue = "35"`. The tables and notes below have been updated for that change; real-device evidence for the new bar is in [`../preview/device/README.md`](../preview/device/README.md).
>
> **Phase 2/3 update (commit `7335ef0`, 2026-12-23):** Transactions, Statistics and Profile are now real screens backed by SwiftData (no placeholder tabs). The navigation width/height fix, budgets, accounts, category management, monthly report and interaction layer are verified in section 8; phase history notes in sections 1–7 that mention placeholders apply only to earlier commits. See [`PHASE_2_3.md`](PHASE_2_3.md).

## 1. Native source organization

The Xcode project contains **36 Swift files**: 34 app sources, 1 XCTest file and 1 XCUITest file.

| Location | Contents |
| --- | --- |
| `FinFlow/App/` | `FinFlowApp` (single SwiftData container + seeding), `RootView` (tab shell with `@State selectedTab`, native tab bar, add sheet, DEBUG-only capture hooks) |
| `FinFlow/DesignSystem/` | Design tokens, native glass modifier/group, shared controls, money text, press styles |
| `FinFlow/Models/` | SwiftData models: `Account`, `AccountType`, `Category`, `Transaction`, `TransactionKind`, `Transfer`, `LedgerEntry`, `UserProfile` |
| `FinFlow/Data/` | `FinanceCalculator`, `SeedData`, `FinFlowFormat` |
| `FinFlow/Features/Home/` | `HomeView`, `HomeViewModel`, balance card, top glass toolbar, monthly overview, quick actions, recent rows, spending trend chart |
| `FinFlow/Features/AddTransaction/` | Add-entry sheet, type picker, category picker, inputs, validation, save bar |
| `FinFlow/Features/Shared/` | Entry detail, asset detail, finance pulse, sheet header |
| `FinFlow/Features/Navigation/` | `AppTab`, `FloatingTabBar` (now the native `UITabBar` bridge + independent SwiftUI add button) |
| `FinFlow/Features/Placeholder/` | Reusable honest “next phase” tab placeholder |
| `FinFlow/Resources/` | Asset catalog and app icon |
| `FinFlowTests/` | 5 XCTest cases over SwiftData + `FinanceCalculator` |
| `FinFlowUITests/` | 2 XCUITest flows: add expense + native tab bar / add button |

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

All real Liquid Glass rendering goes through Apple's iOS 26 SwiftUI or UIKit APIs. No custom blur, hand-drawn lens or browser CSS is used by the app. The bottom navigation is a native UIKit `UITabBar`; on iOS 26+ linked against the iOS 26 SDK, UIKit draws its Liquid Glass capsule, selection lens and motion. The independent `+` button uses SwiftUI's native `.buttonStyle(.glass)`.

| Surface | Code location | iOS 26 API | Earlier-system fallback |
| --- | --- | --- | --- |
| Shared glass modifier | `FinFlow/DesignSystem/FinFlowGlass.swift:14–29` | Line 22: `glassEffect(interactive ? .regular.interactive() : .regular, in: shape)` under `#available(iOS 26.0, *)` at line 21 | `ultraThinMaterial` + tint + edge stroke + shadow at lines 23–28; opaque surface when Reduce Transparency is on at lines 16–20, checked before the availability branch |
| Glass grouping | `FinFlowGlass.swift:76–94` | Line 87: `GlassEffectContainer(spacing:)` under availability at line 86 | Content laid out unchanged |
| Bottom navigation | `FinFlow/Features/Navigation/FloatingTabBar.swift:14–42` (layout) and `108–190` (`NativeTabBar`) | Native `UITabBar` through `UIViewRepresentable`; 4 `UITabBarItem`s; `tabBar.delegate = context.coordinator`; `item.badgeValue = "35"` on 账单 (line 148); system-rendered Liquid Glass capsule and selection lens on iOS 26 | UIKit system tab bar appearance on older iOS (no glass); independent add button falls back to a gradient circle under iOS 26 |
| Top toolbar | `FinFlow/Features/Home/HomeTopBar.swift:86` | `.ffGlass(in: Capsule(style: .continuous), interactive: true)` | Material fallback |
| Add-sheet type switcher | `FinFlow/Features/AddTransaction/AddTransactionComponents.swift:42` | `.ffGlass(in: Capsule(style: .continuous), interactive: true)` | Material fallback |
| Round close buttons | `FinFlow/DesignSystem/FinFlowComponents.swift:63–90` | Lines 75–76: `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` under availability at line 69 | Custom button with `.ffGlass(in: Circle(), interactive: true)` |
| Independent add (`+`) button | `FinFlow/Features/Navigation/FloatingTabBar.swift:45–102` | Lines 58–59: `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` under the iOS 26 availability branch; `controlSize(.large)` and brand tint; `accessibilityIdentifier("addButton")` | Own gradient circle button |
| Add-sheet save button | `FinFlow/Features/AddTransaction/AddTransactionSheet.swift:439–462` | Lines 444–447: `.buttonStyle(.glassProminent)`, `.buttonBorderShape(.roundedRectangle(radius: 16))`, `.controlSize(.large)`, `.tint(FinFlowColor.brand)` under availability at line 440 | `FFPrimaryButtonStyle` |

Notes:

- `.glassEffect(.clear)` is deliberately not used; the app uses `.regular` / `.regular.interactive()` for legibility.
- The balance card, overview cards, list rows, inputs, category tiles and charts are intentionally solid surfaces (`ffCard`, `ffInputCard`, or system background). Glass is limited to the navigation, toolbar, sheet controls and primary actions.
- The bottom navigation is a native `UITabBar` with exactly 4 items (首页、账单、统计、我的). The tab bar frame is `screen width − 2 × 18 pt side margin − 58 pt add button − 10 pt gap`; the independent SwiftUI add button sits to its right. The system owns the Liquid Glass capsule, lens, press and spring/inertia behavior. `UITabBarDelegate.tabBar(_:didSelect:)` maps the native item back to `AppTab` and updates the SwiftUI `@State selectedTab` used to drive content.
- `tabBarItem.badgeValue = "35"` is set on the 账单 item (a requested demo badge; it is not yet derived from ledger data). Content uses explicit bottom padding (Home 124 pt; placeholders 108 pt) so scrolled content clears the 64 pt tab bar and its 68 pt container.
- The browser mirror's CSS glass (`backdrop-filter` etc.) has no role in the native app and is not native acceptance evidence. The browser mirror still depicts the earlier custom dock; it has not been updated to the native tab bar.

## 4. Checks actually run

### Phase 1 baseline full native test run (historical)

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

The organized native simulator evidence set is `preview/native/`; see [`../preview/native/README.md`](../preview/native/README.md) for the file list and provenance. The current set was refreshed for the native tab bar redesign (see section 7); the earlier notes below are kept as Phase 1 history.

- Historical captures: Home, add-entry and recording from run **50643895606** (commit `56fc279`); Statistics light/dark from run **50714218222** (commit `37ea067`). Both are superseded by the run IDs in section 7.
- Bottom-navigation images are crops of the real Home captures.
- `statistics-*.png` is **not** a finished statistics dashboard: the Statistics hub is a Phase 3 feature and the current tab shows `PhasePlaceholderView`.

## 6. Browser mirror isolation and data parity

- `preview/` is static QA material and is excluded from the Xcode project (0 preview references in `project.pbxproj`).
- Native data lives only in the app's SwiftData store. Money is `Decimal`; account balances are derived from initial balance plus transactions and transfers. Seed totals: total **¥28,560.00**, income **¥8,500.00**, expense **¥3,240.00**, net **¥5,260.00**, savings rate 61.9%.
- The browser mirror keeps its own **in-memory** JS ledger. Its initial numbers match the native seed, and its add flow applies the same visible arithmetic (adding an expense lowers the total and raises expense). It has no SwiftData access, no persistence and resets on reload, so it cannot conflict with or mutate native app data.
- Browser QA screenshots and `preview/native/` captures are kept separate; only the latter are native simulator evidence. The browser mirror still depicts the previous custom dock and has not been updated to the native `UITabBar`.

## 7. Native `UITabBar` redesign verification (commit `32c6f6c`)

The bottom navigation was replaced with a native UIKit `UITabBar` bridged by `UIViewRepresentable` (`FinFlow/Features/Navigation/FloatingTabBar.swift`). It has exactly four `UITabBarItem`s (首页、账单、统计、我的) with `badgeValue = "35"` on 账单; the independent SwiftUI `.buttonStyle(.glass)` circular add button is positioned to its right. No SwiftUI `TabView` glass simulation or custom lens exists.

| Check | Result |
| --- | --- |
| Xcode 26.6 / iOS 26.5 Simulator CI | Run [50749132919](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132919), commit `32c6f6c`, **success**. 5 unit tests + 2 XCUITests passed (`testAddExpenseFromCentreButtonUpdatesHomeBalance` 18.124 s; `testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable` 19.404 s). New simulator screenshots show the native glass capsule, lens, badge and separate plus button. |
| Xcode 27.3 / iphoneos 27.3 Release pipeline | Run [50749132810](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132810), commit `32c6f6c`, **success**. 5 unit + 2 UI tests passed on the iOS 27.2 simulator, Release device archive succeeded; artifact `finflow-ipa-3-1` includes the unsigned `.ipa`, `.xcarchive` and metadata (bundle `com.finflow.app`, build 3, min OS 17.0, arm64, SDK `iphoneos27.3`, SHA-256 `0158aba5e2098df5f8cfb8e432f2d01c5e33ba2065ad9f8186c6e8be1247e4fe`). |
| Targeted simulator capture | Run [50751193566](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50751193566), commit `32c6f6c`, **success**; refreshed `statistics-light.png` / `statistics-dark.png` with the native tab bar. |
| Real iPhone 18 Pro Max / iOS 27.3 | Build 3 signed locally with Sideloadly and installed as `com.finflow.app.SM72878BYQ`. Native tab bar rendered in light/dark, all four tabs switch content, system selection lens stretches during rapid switching, badge `35` visible, the independent add button opens the add sheet, and the bottom of Home scrolls clear of the bar. Evidence: [`../preview/device/`](../preview/device/README.md) including `native-tabbar-lens.mp4`. |
| UI test for new behavior | `testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable` asserts `app.tabBars.firstMatch` exists with `tab.home` / `tab.transactions` / `tab.statistics` / `tab.profile` identifiers, tab content switching, independent add button, and that it opens the add-entry sheet. Passed in both Xcode 26.6 and Xcode 27.3 CI runs. |

Real-device interactions were performed through CoreDevice HID (`core-device hid` / `universal-hid-service`) and captured with `core-device screen-capture`; iCast was verified as the live viewer in `preview/device/icast-live-window.png`. The system-owned lens animation was recorded on the device, and the recording was inspected frame-by-frame (contact sheet included in `preview/device/`). Exact animation curves are not asserted by automated tests.

## 8. Phase 2/3 verification and navigation polish (commit `7335ef0`)

Sections 1–7 above are the Phase 1 / native tab bar history. The verified Phase 2/3 feature run is:

| Check | Result |
| --- | --- |
| Xcode 26.6 / iOS 26.5 Simulator CI | [Run 51250340040](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340040), commit `7335ef0`, **success**. 7 unit tests + 4 XCUITests, 0 failures. 20 simulator screenshots and the add-flow recording uploaded (`finflow-ios-ci-artifacts`, id `17628950527`). |
| Xcode 27.3 / iphoneos 27.3 Release pipeline | [Run 51250340024](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340024), commit `7335ef0`, **success**. Tests passed on iOS 27.2 simulator; Release archive + unsigned IPA uploaded as `finflow-ipa-9-1` (id `17627419141`); test results `finflow-release-test-results-9-1` (id `17628587716`). |
| Navigation width fix | In `FloatingTabBar.swift`, the native `UITabBar` is rendered `slotWidth + 2 × 24 pt` inside a slot-width ZStack. Verified visually in `preview/native/home-light.png`, `home-dark.png` and `bottom-navigation-*.png`: the glass capsule fills the left slot and the four tab items have comfortable spacing. |
| Navigation height alignment | The run-verified captures used a 6 pt upward lift; pixel measurement (capsule center ~251.5 px vs add-circle center ~263.5 px at 3x) showed the `+` was still ~4 pt too low. Current HEAD raises `addButtonOpticalLift` to **10 pt**. This correction is not yet simulator-verified because of the Actions billing block (see below). |
| Shared-element navigation | Transactions rows use `.matchedTransitionSource` + `.navigationTransition(.zoom(sourceID:in:))` on iOS 18+; UI test only asserts the destination appears, not the mid-transition frames. |
| New models/schema | Additive `Budget` entity included in app and test schemas; seed inserts 3 budgets. Clean simulator installs passed; migration of an existing on-device store was not tested this round. |
| Release bundle signing | Still **unsigned** in CI (no Apple Developer secrets). No real-device deployment was performed for this round, per request. |

### Billing-limited follow-up (`21133d2`)

Commit `21133d2` ("Polish calendar selection and verify interaction flows") adds calendar default selection, extra XCUITest steps for the Home budget capsule and entry-detail navigation, DEBUG scroll hooks for expanded drawer captures, and CI capture updates. Its runs (`51252493157` CI, `51252493161` Release) failed before any job started. The check-run annotation is:

> The job was not started because recent account payments have failed or your spending limit needs to be increased.

The verified source/evidence therefore corresponds to `7335ef0`. Re-run the workflows after the account spending limit is resolved; see [`PHASE_2_3.md`](PHASE_2_3.md) for what the follow-up changes and what still needs capture.
