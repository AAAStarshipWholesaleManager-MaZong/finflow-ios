# FinFlow native simulator captures

Everything in this folder was produced by the **native SwiftUI app running on an iOS Simulator** through `xcrun simctl`. Nothing here is a browser render or a CSS `backdrop-filter` mock-up.

The browser design-QA mirror lives separately at `../index.html`; its screenshots in `../screenshots/` are not native acceptance evidence.

## Environment

| Item | Value |
| --- | --- |
| CI runner | GitHub-hosted `macos-26-arm64`, macOS 26.7.3 |
| Xcode | **Xcode 26.6 (17F113)** |
| Simulator SDK | `iphonesimulator` **26.5** (`iPhoneSimulator26.5.sdk`, build `23F81a`) |
| Test / regular-CI simulator | iPhone 17 Pro, iOS 26.5 runtime (`23F77`) |
| Capture size | 1206 × 2622 px (402 × 874 pt) |
| Deployment target | **iOS 17.0** |
| Swift language mode | **5.0** |
| Native UI stack | SwiftUI, SwiftData, Swift Charts, UIKit (`UITabBar` via `UIViewRepresentable`) |
| Liquid Glass | Native `UITabBar` Liquid Glass capsule/lens on iOS 26+, plus `.glassEffect`, `GlassEffectContainer` helper, `.buttonStyle(.glass)`, `.buttonStyle(.glassProminent)` |

## Files

| File | Screen / content |
| --- | --- |
| `home-light.png` | Home tab, light mode, clean-install seed ledger (total ¥28,560.00, month income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00) |
| `home-dark.png` | Home tab, dark mode |
| `add-entry-empty-light.png` | Add-entry sheet, expense mode, empty amount, disabled save state |
| `add-entry-filled-light.png` | Add-entry sheet, expense mode, prefilled ¥35, enabled native glass save button |
| `add-entry-transfer-light.png` | Add-entry sheet, transfer mode |
| `add-entry-filled-dark.png` | Add-entry sheet, expense mode, ¥35 prefilled, dark mode |
| `statistics-light.png` | **Current Statistics tab — a Phase 1 placeholder**, light mode. It shows the “统计” title, the next-phase copy and the real native tab bar; it is not a finished statistics dashboard. |
| `statistics-dark.png` | Same placeholder, dark mode |
| `bottom-navigation-light.png` | Bottom 500 px crop of `home-light.png`, showing the native `UITabBar` capsule with its selection lens and the independent glass `+` button |
| `bottom-navigation-dark.png` | Bottom 500 px crop of `home-dark.png` |
| `operation-add-expense.mp4` | Trimmed segment of a real simulator recording of the XCUITest add-expense flow (home → add sheet → save → updated home, 540 × 1174, ~11.1 s) |
| `operation-add-expense.gif` | 360 × 783, ~11.1 s GIF derived from the same recording |

The “bottom navigation” images are crops of the real Home captures, not separate simulator screenshots. The GIF and MP4 are real recorded UI interaction, not a synthesized animation.

## Provenance

| Files | Source |
| --- | --- |
| `home-*`, `add-entry-*` | GitHub Actions run [50749132919](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132919) — **FinFlow iOS CI**, commit `32c6f6c`, success (Xcode 26.6 / iOS 26.5 SDK, iPhone 17 Pro). Captured with `xcrun simctl io screenshot` after a clean install. |
| `statistics-*` | GitHub Actions run [50751193566](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50751193566) — **FinFlow Native Capture (targeted)**, commit `32c6f6c`, success. The workflow built the app for the simulator and captured this tab in light and dark mode. It did **not** rerun the test suite. |
| `bottom-navigation-*` | Local crops of the new `home-light.png` / `home-dark.png`. |
| `operation-add-expense.mp4` / `.gif` | Trimmed/converted locally with ffmpeg from the raw `native-add-flow.mp4` recording in run 50749132919. |

Earlier native simulator images are retained under `../screenshots/native-*.png`; these, along with `../native-demo.gif`/`.mp4` and the legacy copies in `../screenshots/`, show the previous custom-dock design and are kept as historical evidence only. The current real-device evidence set is in [`../device/`](../device/README.md).

## Phase 1 scope note

Home, the add-entry sheet and the shared navigation are implemented. The Transactions, Statistics and Profile tabs are intentional placeholders for later phases. In particular, `statistics-*.png` documents the current tab shell and native Liquid Glass tab bar; it does not represent a finished statistics feature. The Statistics hub and monthly reports are scheduled for Phase 3.

For the toolchain, Liquid Glass API audit and test results, see [`../../docs/NATIVE_AUDIT.md`](../../docs/NATIVE_AUDIT.md).
