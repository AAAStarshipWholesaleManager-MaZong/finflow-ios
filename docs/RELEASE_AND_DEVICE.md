# FinFlow — Release IPA pipeline and real-device verification

Date: 2026-12-21. This is the status record for the next-stage request: native project audit, Release Archive/IPA via GitHub Actions, signing, installation on the physical iPhone, and the automated development loop.

> **Update — native `UITabBar` redesign (commit `32c6f6c`):** the bottom navigation was replaced by a native UIKit `UITabBar` with 4 items plus an independent SwiftUI `.buttonStyle(.glass)` `+` button (badge `35` on 账单). Build 3 (Release run `50749132810`, artifact `finflow-ipa-3-1`) was installed on the iPhone 18 Pro Max / iOS 27.3 and verified. Details and new screenshot/video links are in section 8 and [`../preview/device/README.md`](../preview/device/README.md). Sections 1–7 otherwise describe the earlier build-1 run (`50739123927`) and remain as its record.

## 1. Project audit summary

The existing Phase 1 project was inspected without changing its architecture, data models or business logic.

| Area | Finding |
| --- | --- |
| Xcode project | 3 native targets (`FinFlow`, `FinFlowTests`, `FinFlowUITests`), 36 Swift files (34 app + 1 unit test + 1 UI test), shared `FinFlow` scheme, archive action set to **Release**. |
| Bundle ID | `com.finflow.app`; version `1.0`, build `1` by default; CI overrides the build number with the workflow run number. |
| Deployment target | **iOS 17.0**, Swift 5.0 language mode, `SDKROOT = iphoneos`, iPhone only, portrait only. |
| Signing in project | `CODE_SIGN_STYLE = Automatic`, empty `DEVELOPMENT_TEAM` — signing is injected by CI or local Sideloadly, never committed. |
| Info.plist / entitlements | Generated Info.plist, no custom entitlements file, no special capabilities declared. No special entitlements are needed for the current Phase 1 feature set. |
| App entry | `FinFlowApp` creates one SwiftData `ModelContainer` (on-disk), stores the schema once and seeds only when the store has no account/profile. No network or analytics dependencies. |
| Navigation | `RootView` owns `selectedTab`, presents the add sheet, and hosts `FloatingTabBar`: a native UIKit `UITabBar` (via `UIViewRepresentable`) with four items (首页、账单、统计、我的; badge `35` on 账单) plus an independent SwiftUI `.buttonStyle(.glass)` circular add button. 账单/统计/我的 are honest Phase 1 placeholders. |
| Liquid Glass | `FinFlowGlass.swift` wraps `.glassEffect` and `GlassEffectContainer`; `.buttonStyle(.glass)` / `.glassProminent` are used for round icon buttons, the independent add button and the save button. The bottom navigation's Liquid Glass capsule and selection lens are rendered by native `UITabBar` on iOS 26+. iOS 17–25 and Reduce Transparency fallbacks are preserved for the SwiftUI glass surfaces. |
| SwiftData models | `Account`, `Category`, `Transaction`, `Transfer`, `UserProfile`. Transactions store positive magnitudes and `.expense`/`.income`; transfers are a separate entity. |
| Balance logic | `FinanceCalculator`: account balance = initial + income − expense − outgoing transfers + incoming transfers. Income/expense summaries ignore transfers. All money math uses `Decimal`; charts convert only at the plot boundary. |
| Seed data | 4 accounts, 19 categories, 24 transactions, 1 transfer, 1 profile. Seed totals: total ¥28,560.00; month income ¥8,500.00; expense ¥3,240.00; net ¥5,260.00; savings rate 61.9%. |
| Tests | `FinFlowTests/FinanceCalculatorTests.swift`: 5 XCTests (seed, transfer rules, decimal precision, delete rollback, 7-day trend). `FinFlowUITests/FinFlowUITests.swift`: 2 XCUITests — add-expense flow (original build-1 run) and the native tab bar / independent add button flow added in commit `32c6f6c`. |
| GitHub workflows before this stage | `ios-ci.yml` (Xcode 26.6, macOS 26, simulator tests + captures) and dispatch-only `native-capture.yml`. No archive/IPA job. |
| Audit doc | `docs/NATIVE_AUDIT.md` covered source organization, Liquid Glass API locations and the Phase 1 simulator verification. It predates the release pipeline and real-device run documented here. |

## 2. Toolchain and target compatibility

The old simulator pipeline uses Xcode 26.6 / iOS 26.5 SDK. The target device runs **iOS 27.3**, so the release pipeline was added on the GitHub-hosted **`xcode-27`** runner label (macOS 27 image).

| Item | Result on run 50739123927 |
| --- | --- |
| Xcode | **Xcode 27.3** (27C47), selected `/Applications/Xcode_27.3_Release_Candidate.app` |
| iphoneos SDK | **27.3** (`-sdk iphoneos27.3`) |
| iphonesimulator SDK | **27.3** |
| Test simulator | iPhone 18 Pro Max, **iOS 27.2** simulator runtime (the runner offered 27.0, 27.1 and 27.2 simulator runtimes; the iOS 27.3 Simulator runtime was not installed) |
| Unit tests | 5 passed, 0 failures, 0.036 s |
| UI test | `testAddExpenseFromCentreButtonUpdatesHomeBalance` passed in 21.628 s |
| Release archive | **ARCHIVE SUCCEEDED**, `-configuration Release`, `-destination generic/platform=iOS`, arm64, **iphoneos27.3** |
| Project deployment target | 17.0; no minimum-deployment-target error was raised |
| Real target device | iPhone 18 Pro Max, iOS 27.3; installed and ran the archive-built app successfully |

iOS 27.3 compatibility is therefore established at two levels: the archive was compiled against the iphoneos **27.3** SDK (Xcode 27.3), and the resulting arm64 Release build was installed and exercised on the real iOS 27.3 device. The simulator test run itself used iOS 27.2 because a 27.3 simulator runtime was not present on the runner.

## 3. Release pipeline and artifacts

New workflow: [`.github/workflows/ios-release.yml`](../.github/workflows/ios-release.yml).

It runs on pushes that touch the app, tests, project, scripts or the workflow; it can also be dispatched manually. Steps:

1. Select the newest Xcode 27 installation and print Xcode/SDK/project settings.
2. Run XCTest + XCUITest on the newest available iPhone simulator runtime (currently iOS 27.2).
3. Detect whether Apple Developer signing secrets are configured.
4. Build a **Release device Archive** with `-destination 'generic/platform=iOS'`.
   - With secrets: manual signing with the supplied certificate/profile, then `-exportArchive`.
   - Without secrets: `CODE_SIGNING_ALLOWED=NO` archive, then package the device `.app` into a clearly named **UNSIGNED** IPA.
5. Verify the IPA: bundle ID, version/build, `MinimumOSVersion`, arm64 architecture, `DTSDKName`, signature/profile checks (signed branch only), and write `release-metadata.txt`.
6. Upload artifacts:
   - `finflow-ipa-<run_number>-<run_attempt>` — `.ipa`, `.xcarchive`, `release-metadata.txt`.
   - `finflow-release-test-results-<run_number>-<run_attempt>` — `.xcresult`.
7. Write a run summary stating Signed or UNSIGNED and the required secrets.

The first release-pipeline run (commit `7d023b8`) succeeded on both workflows:

- **FinFlow Release IPA**: run [50739123927](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50739123927) — Xcode 27.3, 5 unit + 1 UI test passed, `ARCHIVE SUCCEEDED`.
- **FinFlow iOS CI (Xcode 26.6 baseline)**: run [50739123827](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50739123827) — success; it also re-ran the 5 unit tests and UI test on the iOS 26.5 simulator.

First run artifact (commit `7d023b8`):

- Artifact name `finflow-ipa-1-1`; files `FinFlow-Release-UNSIGNED-1.0-1.ipa` and `release-metadata.txt`.
- Verified metadata: bundle `com.finflow.app`, version `1.0` (build `1`), minimum OS `17.0`, architectures `arm64`, SDK `iphoneos27.3`, SHA-256 `9357a5385ee57675eb2205a8a74422b93c6f2b2020dc248c70e6c9a9c3a05408`.
- Artifact download URL (private repo, GitHub authentication required): <https://api.github.com/repos/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/artifacts/17411222993/zip>.
- Note: that first artifact did not include the `.xcarchive`; the workflow was updated immediately after to upload it as well. The next dispatched run carries the newer artifact including the archive.

The `ios-ci.yml` Xcode 26.6 simulator workflow was intentionally retained as the regression/capture baseline. A push of app code therefore runs both the Xcode 26.6 CI and the Xcode 27.3 Release pipeline.

## 4. Signing status — what is still required for a CI-signed IPA

The repository currently has **no GitHub Actions secrets or variables configured**. The release pipeline therefore produced an unsigned Release IPA; the actual installable build was signed locally with Sideloadly.

### Required GitHub Actions configuration (for CI-signed IPA)

Add under **GitHub → repository → Settings → Secrets and variables → Actions**. Never commit a certificate, private key, password or profile to the repository.

| Secret | Required | Contents |
| --- | --- | --- |
| `APPLE_TEAM_ID` | Yes | 10-character Apple Developer Team ID. |
| `IOS_SIGNING_CERTIFICATE_BASE64` | Yes | Base64 of a `.p12` containing the signing certificate and private key. Use an **Apple Development** certificate for `development` export, or **Apple Distribution** for `ad-hoc`. |
| `IOS_SIGNING_CERTIFICATE_PASSWORD` | Yes | Password used when exporting the `.p12`. |
| `IOS_PROVISIONING_PROFILE_BASE64` | Yes | Base64 of a `.mobileprovision` for App ID `com.finflow.app` under that team, containing the target iPhone UDID. |
| `TARGET_DEVICE_UDID` | Recommended | The target iPhone UDID. The workflow checks it is included in the profile before archiving. (Also useful for troubleshooting; treat it as sensitive.) |

Optional repository **variable** (not a secret):

| Variable | Values | Effect |
| --- | --- | --- |
| `IOS_EXPORT_METHOD` | `development` (default) or `ad-hoc` | Chooses the IPA export method. `development` requires an Apple Development certificate + development profile; `ad-hoc` requires an Apple Distribution certificate + ad-hoc profile. |

The target iPhone UDID must be registered in the Apple Developer portal and present in the provisioning profile for either directly installable method. Profile requirements checked by the workflow:

- Team ID matches `APPLE_TEAM_ID`.
- App ID covers `com.finflow.app` (`TEAM.com.finflow.app` or `TEAM.*`).
- Profile is not expired.
- `ProvisionedDevices` exists and contains `TARGET_DEVICE_UDID` when that secret is set.
- The exported app's embedded profile matches the installed profile UUID, and `codesign --verify --deep --strict` passes.
- Exported IPA's bundle ID/version/minimum OS/arm64 architecture match expectations.

**App-specific entitlements:** none are required for the current app (no push, iCloud, HealthKit, App Groups or associated domains). Standard signing is enough. If capabilities are added later, an `.entitlements` file and matching App ID capabilities/profile must be added then.

### Current local fallback (already used successfully)

Because no CI signing secrets exist, the downloaded unsigned IPA was signed locally with **Sideloadly v0.80** using the already-signed-in free Apple ID. Sideloadly installed the app on the device as `com.finflow.app.SM72878BYQ` (it appends the team suffix), with a 7-day provisioning profile valid until 2026-12-28. This is a valid installable build, but it is **not** an Apple-Developer-CI-signed artifact and must be re-signed when the free profile expires.

To use secure CI signing, configure the secrets/variable above and re-run the `FinFlow Release IPA` workflow; no Swift source change is required. Without them the workflow remains usable for local signing and is explicitly labelled UNSIGNED.

## 5. Real-device verification performed

Device: **iPhone 18 Pro Max, iOS 27.3**, connected by USB to iCast on Windows. Installed build: local Sideloadly-signed variant of CI run 50739123927 (commit `7d023b8`), bundle ID `com.finflow.app.SM72878BYQ`.

> The check table in this section records the **build 1** run. Files in `preview/device/` were later refreshed with build 3 evidence for the native tab bar redesign; see section 8 for the current build-3 results and evidence names.

| Check | Result | Evidence |
| --- | --- | --- |
| App launches normally | **Passed** — launched via CoreDevice and brought to foreground; no crash | WDA source/screenshot; `preview/device/home-light.png` |
| Home displays normally | **Passed** — greeting, balance card, quick actions, monthly overview, recent entries and Dock all rendered | `home-light.png`, `home-after-save-light.png` |
| Add entry saves | **Passed** — opened the centre `+`, typed `35` (save enabled), tapped save; sheet closed | `add-entry-empty-light.png`, `add-entry-filled-light.png` |
| Asset amounts change correctly | **Passed** — total ¥28,560.00 → **¥28,525.00**; month expense ¥3,240.00 → **¥3,275.00**; net ¥5,260.00 → **¥5,225.00**; savings rate 61.9% → 61.5%; new recent row `餐饮美食、今天 · 招行储蓄卡、−¥35.00` | accessibility source + `home-after-save-light.png` |
| Values persist after relaunch | **Passed** — killed app and relaunched; Home still showed ¥28,525.00 / ¥3,275.00 / ¥5,225.00 | `home-light.png` |
| Bottom navigation works | **Passed** — tapped 首页 / 账单 / 统计 / 我的; each tab showed its selected state and correct content (账单/统计/我的 are Phase 1 placeholders) | `tab-*.png` |
| Liquid Glass renders | **Passed** — top toolbar, Dock capsule, selected pill, add-sheet type switcher and save button rendered with native iOS 27 Liquid Glass; no browser/CSS involvement | light/dark screenshots |
| Dark mode | **Passed** — switched in Settings → 外观 → 深色; Home and add sheet rendered correctly in dark; restored to light through Control Center | `home-dark.png`, `add-entry-empty-dark.png` |
| Layout | **Passed at 440 × 956 pt** — no clipping/overlap observed; with the numeric keyboard open the save button moves above the keyboard | `add-entry-filled-light.png` |
| iCast live view | **Passed** — iCast window showed the live FinFlow Home with ¥28,525.00 | `icast-live-window.png` |

Verification notes:

- Interaction was performed through `pymobiledevice3 developer core-device hid` / `universal-hid-service` (CoreDevice HID from Apple's device services), while screenshots and accessibility structure came from WebDriverAgent on the device. The separate iCast control session was not required for the checks; iCast was verified as the live viewer.
- iPhone was restored to light appearance and left running FinFlow after verification.
- The ¥35 test entry remains in the app's local SwiftData store.
- Not covered: VoiceOver, large Dynamic Type, Reduce Motion/Reduce Transparency, rotation (app is portrait-only), physical-device UI test bundle execution (no Mac attached to the device), and long-duration stability.

Full evidence index: [`preview/device/README.md`](../preview/device/README.md).

## 6. Automated development loop — current and remaining steps

Current loop that works on every code push:

1. Modify SwiftUI/Swift files in the existing project.
2. Commit and push to `main`.
3. GitHub Actions runs the Xcode 27.3 Release pipeline (`ios-release.yml`): installs toolchain, compiles, runs XCTest/XCUITest on the newest simulator (iOS 27.2 on the runner), archives Release for `generic/platform=iOS`.
4. If Apple Developer signing secrets are configured, the workflow exports a real signed IPA; otherwise it produces a clearly named unsigned Release IPA plus the `.xcarchive`.
5. Download the `finflow-ipa-<run>-<attempt>` artifact from the run page.

Remaining human/credential-dependent steps:

- **CI-signed IPA**: add the Apple Developer secrets/variable in section 4. This is the only blocker to an end-to-end signed IPA artifact from GitHub Actions.
- **Local install**: when the CI artifact is unsigned, downloading it and signing/installing through Sideloadly is currently a local manual step (Apple ID sign-in/2FA cannot and should not be automated in this repository). With CI signing configured, the signed IPA can be installed without Sideloadly re-signing.
- **iCast final check**: with iCast running and the iPhone mirrored to `ZJK`, inspection can be done live; after installing a new IPA, repeat the checks in section 5.

No Apple ID, certificate, private key or password is present in the repository or in workflow files.

## 8. Native `UITabBar` redesign — build 3 verification

Commit **`32c6f6c`** ("Use native UITabBar for Liquid Glass bottom navigation") replaces the custom SwiftUI floating dock with:

- a four-item native `UITabBar` embedded with `UIViewRepresentable`, with 首页 / 账单 / 统计 / 我的 items (`SF Symbols`) and `tabBarItem.badgeValue = "35"` on 账单;
- `UITabBarDelegate.tabBar(_:didSelect:)` reporting the selected item back to the SwiftUI `@State selectedTab` content switch;
- a tab bar frame of `screen width − 2 × 18 pt − 58 pt − 10 pt`, leaving room on the right for a separate SwiftUI `.buttonStyle(.glass)` circular `+` button (`.buttonBorderShape(.circle)`, `.controlSize(.large)`);
- unchanged Home / placeholder bottom content padding (124 pt / 108 pt) so the last rows scroll clear of the 64 pt tab bar;
- no custom Liquid Glass lens, no SwiftUI `TabView` glass imitation, and no change to SwiftData models or finance calculations.

### CI runs

| Pipeline | Run | Result |
| --- | --- | --- |
| Xcode 26.6 / iOS 26.5 Simulator CI | [50749132919](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132919) | **Success** — 5 unit tests + 2 XCUITests passed (add-expense 18.124 s; native tab bar 19.404 s); simulator screenshots and add-flow recording refreshed. |
| Xcode 27.3 / iphoneos 27.3 Release pipeline | [50749132810](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50749132810) | **Success** — 5 unit + 2 XCUITests passed on iOS 27.2 Simulator; Release device archive succeeded; unsigned IPA + `.xcarchive` + metadata uploaded as artifact `finflow-ipa-3-1` (artifact id `17415776844`). |
| Targeted Statistics simulator capture | [50751193566](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/50751193566) | **Success** — refreshed Statistics light/dark screenshots with the native tab bar (no test rerun). |

Build 3 IPA metadata: bundle `com.finflow.app`, version `1.0` (build `3`), minimum OS `17.0`, arch `arm64`, SDK `iphoneos27.3`, SHA-256 `0158aba5e2098df5f8cfb8e432f2d01c5e33ba2065ad9f8186c6e8be1247e4fe`. Artifact API download (authentication required): <https://api.github.com/repos/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/artifacts/17415776844/zip>. It remains **UNSIGNED** in CI because Apple Developer secrets are still not configured.

`testNativeTabBarSwitchesTabsAndKeepsAddButtonAvailable` asserts the native tab bar (`app.tabBars.firstMatch`) exists, has the four item identifiers, switches content through all four tabs, and keeps the independent add button available and able to open the add-entry sheet.

### Real-device verification (build 3)

The unsigned build-3 IPA was signed locally with Sideloadly and installed as `com.finflow.app.SM72878BYQ` on the iPhone 18 Pro Max, iOS 27.3. Verification:

- Native 4-tab Liquid Glass `UITabBar` + separate glass circular `+` button render in light and dark mode; selected icon/text tint and badge `35` are visible.
- All four tabs switch the SwiftUI content correctly; 账单/统计/我的 remain Phase 1 placeholders.
- Tapping the independent `+` opens the add-entry sheet.
- Home scrolled to the bottom keeps the recent rows, trend card and privacy footnote above the tab bar.
- Rapid/slow tab switching was recorded on the device; the native lens stretches/squeezes with system inertia. Evidence: `preview/device/native-tabbar-lens.mp4`, `native-tabbar-lens.gif`, and `tabs-lens-transition-contact.png`.
- iCast live window shows the new build on the desktop (`preview/device/icast-live-window.png`).
- Real-device interactions used CoreDevice HID, not a browser or simulator.

Updated simulator evidence in `preview/native/` (`home-*`, `add-entry-*`, `statistics-*`, `bottom-navigation-*`, `operation-add-expense.*`) comes from the runs above. The CI-signed IPA remains blocked on the Apple Developer secrets listed in section 4; local Sideloadly signing is the current fallback.

## 9. Phase 2/3 build — Release pipeline run 9 (commit `7335ef0`)

The Phase 2/3 feature work (Transactions list/calendar/search/filters/categories/edit, Accounts, Budgets, Statistics hub, monthly report, interaction layer, navigation width/height fix) was validated with:

| Pipeline | Run | Result |
| --- | --- | --- |
| FinFlow iOS CI (Xcode 26.6 / iOS 26.5 simulator) | [51250340040](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340040) | **Success** — 7 unit tests + 4 XCUITests, 0 failures; 20 simulator screenshots + add-flow recording; artifact `finflow-ios-ci-artifacts` id `17628950527`. |
| FinFlow Release IPA (Xcode 27.3 / iphoneos 27.3) | [51250340024](https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/actions/runs/51250340024) | **Success** — same 7 unit + 4 UI tests passed on iOS 27.2 simulator; Release archive and unsigned IPA succeeded; artifact **`finflow-ipa-9-1`** (id `17627419141`) and test results `finflow-release-test-results-9-1` (id `17628587716`). |

No Apple Developer signing secrets are configured, so `finflow-ipa-9-1` is **UNSIGNED**. No physical-device install was performed for this round (simulator-only request). Real-device verification in section 8 remains historical for builds 3/5 and does not include the Phase 2/3 screens.

A follow-up polish commit `21133d2` and its workflow runs (`51252493157`, `51252493161`) failed before any job started because the GitHub account hit its Actions billing/spending limit ("The job was not started because recent account payments have failed or your spending limit needs to be increased"). Re-run the workflows after resolving the limit; the verified artifacts above are from `7335ef0`. See [`PHASE_2_3.md`](PHASE_2_3.md).
