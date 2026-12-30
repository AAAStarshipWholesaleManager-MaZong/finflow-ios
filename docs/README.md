# FinFlow Documentation Hub

Welcome to the **FinFlow** documentation — an open-source native **iOS personal finance & expense tracker** built with **SwiftUI, SwiftData, Swift Charts, WidgetKit, App Intents and Live Activities**.

Start with the main [README](../README.md) for screenshots and a feature overview.

## Guides

| Guide | Description |
| --- | --- |
| [Architecture](ARCHITECTURE.md) | App layers, module map, SwiftData stores, authentication, design system, CI and testing strategy |
| [Auto-Recording Architecture](AUTO_RECORD_ARCHITECTURE.md) | Account initialization baseline, card-tail routing, bank SMS automation, WeChat/Alipay CSV bill import, order-screenshot OCR, pending queue, balance calibration and Live Activity |
| [Build & Test](BUILD_AND_TEST.md) | Clone, open in Xcode, configure Supabase auth, run unit/UI tests, CI workflows and troubleshooting |
| [Feature Guide](FEATURES.md) | What each screen does: Home, Transactions, Wallet, Budgets, Statistics, Profile, Receipt Scanner and Auto-Record |
| [Design System](DESIGN_SYSTEM.md) | Colors, typography, spacing, Liquid Glass usage, motion and interaction patterns |
| [Privacy & Security](PRIVACY_AND_SECURITY.md) | Local-first data, per-account stores, Face ID lock, automation compliance boundaries |
| [FAQ](FAQ.md) | Common questions about iOS limits, bill import, OCR, Shortcuts, Live Activities and widgets |
| [Release & Device](RELEASE_AND_DEVICE.md) | Historical release/device verification notes |

## Project at a glance

- **Language:** Swift 5
- **Minimum iOS:** 17.0, optimized for iOS 26 Liquid Glass
- **UI:** SwiftUI, UIKit bridges where native behavior matters
- **Storage:** SwiftData, one container per email account
- **Auth:** Supabase Auth (email OTP + email/password), Keychain session
- **Automation:** App Intents + Shortcuts, Vision OCR, CSV bill parser
- **Feedback:** WidgetKit summary widget + ActivityKit Live Activity
- **License:** MIT

## Quick links

- Repository: https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios
- Issues: https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios/issues
- Main README: https://github.com/AAAStarshipWholesaleManager-MaZong/finflow-ios#readme

If these docs help you build your own SwiftUI finance app, please **star the repository** — it helps more developers find FinFlow.
