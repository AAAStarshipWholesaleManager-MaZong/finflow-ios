# FinFlow real-device evidence

These screenshots were captured from the **physical iPhone** (iPhone 18 Pro Max, iOS 27.3) after installing the FinFlow release build on 2026-12-21.

The simulator-only evidence remains in `../native/`; this folder is the real-device verification set.

## Build installed

| Item | Value |
| --- | --- |
| Build source | GitHub Actions run [50739123927](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50739123927), commit `7d023b8` |
| Xcode to build the archive | Xcode 27.3 (27C47), iphoneos SDK 27.3 |
| Archive configuration | Release, device SDK, arm64 |
| App version | 1.0 (build 1) |
| Project bundle ID | `com.finflow.app` |
| App bundle ID after local signing | `com.finflow.app.SM72878BYQ` (Sideloadly appends the free-team suffix) |
| Local signing | Sideloadly v0.80 with the already-signed-in free Apple ID; 7-day provisioning profile |
| Device | iPhone 18 Pro Max, iOS 27.3 (440 × 956 pt; 1320 × 2868 px screenshots) |

The CI archive on this run was **unsigned** because no Apple Developer signing secrets are configured in the repository. The unsigned CI IPA was signed locally with Sideloadly for installation. See `../../docs/RELEASE_AND_DEVICE.md` for the signing configuration needed for a CI-signed IPA.

## Files

| File | What it shows |
| --- | --- |
| `home-after-save-light.png` | Home immediately after saving a ¥35 expense: total ¥28,525.00, expense ¥3,275.00, net ¥5,225.00 |
| `home-light.png` | Home after killing and relaunching the app: the ¥35 expense persisted |
| `home-dark.png` | Home in system dark mode |
| `add-entry-empty-light.png` | Native add-entry sheet, light mode, save disabled |
| `add-entry-filled-light.png` | Add-entry sheet with `35` typed, save enabled, keyboard open |
| `add-entry-empty-dark.png` | Add-entry sheet, dark mode, save disabled |
| `tab-transactions-light.png` | 账单 tab (Phase 1 placeholder) |
| `tab-statistics-light.png` | 统计 tab (Phase 1 placeholder) |
| `tab-profile-light.png` | 我的 tab (Phase 1 placeholder) |
| `icast-live-window.png` | iCast window on the Windows desktop showing the live iPhone screen with FinFlow at ¥28,525.00 |

## Verification notes

- Screenshots were taken with WebDriverAgent's `/screenshot` endpoint against the physical device; the iCast image is a `PrintWindow` capture of the iCast window.
- UI interaction (tap, text entry, save, tab switching, dark-mode switch) was performed on the device through Apple's CoreDevice HID service (`pymobiledevice3 developer core-device hid` / `universal-hid-service`). No browser mirror or simulator was used for these results.
- Dark mode was enabled in **Settings → Appearance → Dark** and then restored to light from Control Center. The final `home-light.png` is the restored light mode after a relaunch.
- The other tabs remain honest Phase 1 placeholders; the screenshots document the real rendered tab shell, not completed feature pages.
- The ¥35 test expense remains in the app's local SwiftData store on this device.
- Not covered here: VoiceOver, Dynamic Type accessibility sizes, Reduce Motion/Reduce Transparency, and long-running stability.
