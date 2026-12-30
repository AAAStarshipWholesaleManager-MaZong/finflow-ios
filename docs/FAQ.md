# FinFlow FAQ — Frequently Asked Questions

## General

### Is FinFlow free and open source?
Yes. It is released under the MIT License. You can use, modify and distribute it.

### What iOS versions are supported?
The deployment target is iOS 17.0. iOS 26-specific Liquid Glass APIs are used where available with Material fallbacks on older systems.

### Is FinFlow available on the App Store?
This repository is the source project. You can build it yourself with Xcode; a public App Store release is not guaranteed.

### What makes FinFlow different from other iOS expense trackers?
It is a fully native SwiftUI/SwiftData implementation with Swift Charts, WidgetKit, Live Activities, App Intents, Vision OCR, Face ID and a complete auto-record workflow, released as open source for learning and reuse.

## Auto-recording

### Does FinFlow automatically sync with WeChat Pay or Alipay?
No. There is no public personal bill API for ordinary third-party apps. FinFlow does not scrape or pull data in the background. Use:
1. Official bill CSV import (preview + dedupe), and/or
2. Payment result screenshot sent through a Shortcut / share action to FinFlow for local OCR.

### How does bank SMS automation work?
You create a Shortcuts personal automation that forwards SMS text to FinFlow's `ImportBankSMSIntent`. FinFlow parses the text locally, matches the card's last four digits to your mapping, records a transaction, or puts uncertain entries into the pending queue.

### Can FinFlow read my SMS inbox or other apps' notifications?
No. iOS does not allow third-party apps to read the SMS inbox or other apps' notification content. Shortcuts automations are user-triggered and may depend on iOS version / availability.

### What if a bank SMS has no tail or an unregistered tail?
It goes to **待确认交易** instead of being posted to a guessed account. You can confirm it to an account (which learns the tail mapping) or ignore it.

### How is duplication prevented?
- SMS/pasted text: hash of the normalized message; same message returns "already recorded".
- Bill CSV: transaction ID first, otherwise weak key (time + amount + direction + merchant + payment method); preview and commit both dedupe.
- Screenshot: SHA-256 hash of image data; repeated same screenshot is skipped.
- Pending queue: identical redacted text/image hash doesn't enqueue twice.

### Does FinFlow upload my SMS, bill file or screenshot?
No. Parsing and OCR run on-device. Only redacted text/hash/parsed results are stored where needed; raw files/images are not uploaded by the app.

### Why don't I see a Live Activity?
Live Activities may be disabled in system settings. FinFlow also only updates locally while the app process is active; background APNs updates are not implemented. If an activity does not appear, open FinFlow and trigger again.

## Bills & OCR

### Which bill formats are supported?
CSV exports from WeChat/Alipay (UTF-8 BOM, UTF-16, UTF-8 and GB18030 encodings) with flexible header names. PDF/ZIP parsing is on the roadmap.

### Why did some CSV rows fail?
Rows with unparseable dates/amounts, empty/neutral directions (不计收支) or closed/failed statuses are counted as failed and their reasons are shown in the preview. They do not crash the import.

### Why did OCR fail on a screenshot?
Only clear payment-result/order screens with recognizable amounts work reliably. Failures create a pending record rather than a wrong transaction. Use the bill import for completeness.

## Auth

### Password login says my account has no password
Older accounts created through email codes only have no password. Log in with **验证码登录**, verify the emailed code, then set a password on the **设置登录密码** page. After that password login works.

### Are old local accounts visible to new email accounts?
No. Each email account uses an isolated store. Legacy local-account data remains in the main store and is not read by email accounts.

### Is there an email domain whitelist?
No. OTP is 6 digits, valid for 10 minutes, with a 60-second resend cooldown. Supabase custom SMTP has its own rate limits (default ~30 emails/hour), and mailbox providers may add their own anti-spam limits.

## Development

### Can I use FinFlow as a SwiftUI/SwiftData learning project?
Yes — see [ARCHITECTURE.md](ARCHITECTURE.md), [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) and [AUTO_RECORD_ARCHITECTURE.md](AUTO_RECORD_ARCHITECTURE.md).

### Why are GitHub Actions device builds unsigned?
CI cannot access maintainers' signing certificates. The workflow produces an unsigned Release IPA; install it with your own signing tool/team. See [BUILD_AND_TEST.md](BUILD_AND_TEST.md).

### How can I support the project?
Star the repository, report issues with reproducible steps, or contribute improvements via pull requests. ⭐
