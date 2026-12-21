# FinFlow real-device evidence — native UITabBar build

These screenshots and the screen recording were captured from the **physical iPhone** (iPhone 18 Pro Max, iOS 27.3) after installing the Release build containing the native `UITabBar` bottom navigation on 2026-12-21.

The simulator-only evidence lives in `../native/`; this folder is the real-device verification set.

## Build installed

| Item | Value |
| --- | --- |
| Build source | GitHub Actions run [50749132810](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132810), commit `32c6f6c` |
| Xcode to build the archive | Xcode 27.3 (27C47), iphoneos SDK 27.3 |
| Archive configuration | Release, device SDK, arm64 |
| App version | 1.0 (build 3) |
| Project bundle ID | `com.finflow.app` |
| App bundle ID after local signing | `com.finflow.app.SM72878BYQ` (Sideloadly appends the free-team suffix) |
| Local signing | Sideloadly v0.80 with the saved free Apple ID; 7-day provisioning profile |
| Device | iPhone 18 Pro Max, iOS 27.3 (440 × 956 pt; 1320 × 2868 px device screenshots) |

The CI archive on this run was **unsigned** because no Apple Developer signing secrets are configured in the repository. The unsigned CI IPA (`FinFlow-Release-UNSIGNED-1.0-3.ipa`) was signed locally with Sideloadly for installation. See `../../docs/RELEASE_AND_DEVICE.md` for the signing configuration needed for a CI-signed IPA.

## Files

| File | What it shows |
| --- | --- |
| `home-light.png` | Home in light mode with the native 4-tab `UITabBar` capsule on the left and the independent glass add button on the right. The 账单 tab has the native badge `35`. |
| `home-dark.png` | Same layout in system dark mode: translucent dark-grey native glass capsule, highlighted selected item. |
| `home-bottom-scrolled-light.png` | Home scrolled to the bottom: the last recent rows, spending-trend card and privacy footnote stay above the tab bar and are not obscured. |
| `add-entry-empty-light.png` | The independent glass add button opened the native add-entry sheet. |
| `tab-transactions-light.png` | 账单 tab selected; the system selection lens sits under the second item. |
| `tab-statistics-light.png` | 统计 tab selected (Phase 1 placeholder). |
| `tab-profile-light.png` | 我的 tab selected (Phase 1 placeholder). |
| `tabs-lens-transition-contact.png` | Contact sheet of bottom-bar frames sampled from the device recording; shows the native lens stretching between items during rapid tab switches. |
| `native-tabbar-lens.mp4` | 12 s screen recording captured from the device (`h264`, 1320 × 2868, ~59 fps) while switching tabs slowly and rapidly. |
| `native-tabbar-lens.gif` | Bottom-navigation crop of the same recording (8 s, scaled) for quick review. |
| `icast-live-window.png` | iCast window on the Windows desktop showing the live iPhone screen with FinFlow and the new native tab bar. |

## Verification notes

- Device screenshots were taken with `pymobiledevice3 developer core-device screen-capture`; the video was captured with `core-device screen-capture record`; the iCast image is a `PrintWindow` capture of the iCast window.
- UI interaction (tab taps, plus-button sheet, scrolling, dark-mode switch) was performed on the device through Apple's CoreDevice HID services (`core-device hid` / `universal-hid-service`). No browser mirror or simulator was used for these results.
- The native `UITabBar` selection lens, press behavior and transition animation are rendered by iOS; the app only supplies the four items, their delegate callback, native badge values and a constrained frame that leaves room for the separate SwiftUI add button. No custom lens or mask animation exists in the app.
- The verification also confirmed that the tabs switch content correctly: 首页, 账单, 统计, 我的 (the non-Home tabs are still honest Phase 1 placeholders).
- Dark mode was activated from Control Center and the phone was restored to light afterwards.
- The ¥35 test expense from the earlier build remains in the app's SwiftData store; the total shown is ¥28,525.00.
- Not covered here: VoiceOver, large Dynamic Type, Reduce Motion/Reduce Transparency, rotation (app is portrait-only), and long-running stability. Automated tests assert native `UITabBar` presence, four item identifiers and tab switching; exact animation curves are system-owned and are shown in the recording rather than asserted numerically.
