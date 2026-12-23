# FinFlow native simulator captures

Everything in this folder was produced by the **native SwiftUI app running on an iOS Simulator** through `xcrun simctl`. Nothing here is a browser render or a CSS `backdrop-filter` mock-up.

The browser design-QA mirror lives separately at `../index.html`; its screenshots in `../screenshots/` are not native acceptance evidence.

## Environment

| Item | Value |
| --- | --- |
| CI runner | GitHub-hosted `macos-26-arm64`, macOS 26.7.3 |
| Xcode | **Xcode 26.6 (17F113)** |
| Simulator SDK | `iphonesimulator` **26.5** |
| Simulator | iPhone 17 Pro, iOS 26.5 runtime, 402 × 874 pt |
| Capture size | 1206 × 2622 px |
| Deployment target | **iOS 17.0**, `SWIFT_VERSION = 5.0` |
| Native UI stack | SwiftUI, SwiftData, Swift Charts, UIKit (`UITabBar` via `UIViewRepresentable`) |
| Liquid Glass | Native `UITabBar` Liquid Glass capsule/lens on iOS 26+, `.glassEffect`, `GlassEffectContainer` helper, `.buttonStyle(.glass)`, `.buttonStyle(.glassProminent)` |

## Files (verified run `51250340040`, commit `7335ef0`)

| File | Screen / content |
| --- | --- |
| `home-light.png` | Home, light, clean-install seed ledger (total ¥28,560.00; month income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00); hero tilt panel, budget capsule, borderless sections |
| `home-dark.png` | Home, dark |
| `home-spending-light.png` / `home-spending-dark.png` | Degraded everyday-spending Home (`FINFLOW_DEBUG_NO_ASSETS=1`) |
| `add-entry-empty-light.png` | Add-entry sheet, expense mode, empty amount, disabled save |
| `add-entry-filled-light.png` | Add-entry sheet, expense mode, ¥35 prefilled, enabled glass save |
| `add-entry-transfer-light.png` | Add-entry sheet, transfer mode |
| `add-entry-filled-dark.png` | Add-entry sheet, expense mode, ¥35 prefilled, dark |
| `transactions-light.png` / `transactions-dark.png` | Phase 2 Transactions list, current month, search/filter/segmented mode, month navigator, summary strip, date groups |
| `transactions-calendar-light.png` | Transactions calendar mode: month grid, semantic dots, today ring, selected day |
| `statistics-light.png` / `statistics-dark.png` | Phase 3 Statistics hub: month navigator, summary card, donut + legend (real data, no placeholder) |
| `report-light.png` | Monthly report sheet: hero totals, category bars, top expenses |
| `profile-light.png` / `profile-dark.png` | Profile hub: account/budget/category rows, local-data drawer collapsed, privacy card |
| `accounts-light.png` | Accounts management sheet with total/assets/liabilities summary and derived balances |
| `budgets-light.png` | Budgets sheet: overall + category budgets, near-limit glow, history section, fixed bottom action |
| `categories-light.png` | Category management sheet |
| `bottom-navigation-light.png` / `bottom-navigation-dark.png` | Bottom 500 px crops of `home-light.png` / `home-dark.png`, showing the width/height-corrected native `UITabBar` capsule, selection lens and independent glass `+` |
| `operation-add-expense.mp4` | Real simulator recording of the XCUITest add-expense flow (home → sheet → save → updated home) from the verified run |
| `operation-add-expense.gif` | Earlier-build GIF of the same flow (kept as illustration; the current MP4 above is from the verified run) |

The “bottom navigation” images are crops of the real Home captures, not separate simulator screenshots.

## Provenance

| Files | Source |
| --- | --- |
| All `home-*`, `transactions-*`, `statistics-*`, `report-*`, `profile-*`, `accounts-*`, `budgets-*`, `categories-*`, add-entry screenshots, `operation-add-expense.mp4` | GitHub Actions run [51250340040](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340040) — **FinFlow iOS CI**, commit `7335ef0`, **success** (Xcode 26.6 / iOS 26.5, iPhone 17 Pro). Captured with `xcrun simctl io screenshot` after a clean install. |
| `bottom-navigation-*` | Local 500 px crops of the updated `home-light.png` / `home-dark.png` from the run above. |
| `operation-add-expense.gif` | Earlier-build GIF retained from run 50749132919 (the current recording is the MP4 above). |

The verified test results for this run: 7 unit tests and 4 XCUITests, 0 failures (`** TEST SUCCEEDED **`). Xcode 27.3 Release pipeline run [51250340024](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340024) also passed the same 7 + 4 tests on the iOS 27.2 simulator and archived an unsigned IPA (`finflow-ipa-9-1`, artifact id `17627419141`).

## Current scope note

Transactions, Statistics and Profile are no longer placeholders; all files above show the real Phase 2/3 screens. The verified captures are top-of-screen views; off-screen sections (scrolled history chart, expanded elastic drawers, zoom transition mid-flight) were not all captured in this run. A follow-up polish commit (`21133d2`) adds calendar default-day selection, more UI-test steps and DEBUG scroll hooks, but its GitHub Actions run was blocked before starting by the account billing/spending limit, so screenshots for those increments are not in this folder yet.

For the toolchain, Liquid Glass audit and full verification history, see [`../../docs/PHASE_2_3.md`](../../docs/PHASE_2_3.md), [`../../docs/NATIVE_AUDIT.md`](../../docs/NATIVE_AUDIT.md) and [`../../docs/RELEASE_AND_DEVICE.md`](../../docs/RELEASE_AND_DEVICE.md).
