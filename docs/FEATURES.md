# FinFlow Feature Guide

A walkthrough of every screen in FinFlow — an open-source **iOS expense tracker, budget planner and personal finance app** built with SwiftUI and SwiftData.

## 1. Home Dashboard

- **Personal assets mode**: shows total balance, account count, monthly income / expense / net and savings rate on the black-gold hero card. Touch tilt drives 3D rotation, highlight sheen and a refraction bloom.
- **Everyday spending mode**: when no accounts are configured, Home switches to a plain "monthly spending overview" without total assets; bookkeeping still works with account-less transactions.
- Quick actions: **记支出 / 记收入 / 转账 / 钱包** (transfers are hidden when fewer than two accounts exist).
- Monthly budget capsule, spending trend chart with 7-day / 30-day / month ranges, recent transactions, savings goal section.
- Bell opens **Finance Pulse** insights; eye button hides amounts everywhere.

## 2. Transactions

- Date-grouped ledger with daily totals.
- Calendar mode with semantic dots for expense/income/transfer and day filter.
- Search across notes, categories, accounts, tags, kinds and amounts.
- Filter chips (全部/支出/收入/转账), category filter, month navigation, reset.
- Tap a row to open entry detail (pushed with native zoom transition in Transactions; sheet from Home); edit or delete with confirmation.
- Category management: add/edit/delete categories, choose icon and color.

## 3. Add / Edit Entry

- Entry type switch (expense / income / transfer) for new records.
- Decimal amount input, category tiles, account picker, date/time, note, tags, optional receipt photo attachment.
- Sticky save button; editing preserves record kind and account-less state.
- Receipt scanning: camera → Vision text recognition → prefilled amount/merchant/date.

## 4. Wallet & Accounts

- Overview shows total assets, liabilities and account count with hide-balances option.
- Account types: debit card, credit card, bank card, WeChat Pay, Alipay, PayPal, cash, investment, custom.
- 20+ card themes: original art (obsidian, deep ocean, cobalt orbit, titanium, emerald architecture, pearl linework, polyhedral, graphite, vermilion gold) plus procedural brand palettes for major Chinese banks and WeChat Pay / Alipay.
- Account editor: name, type, initial balance / credit limit, issuer, custom issuer, network, theme, currency, last-four tail, note, color.
- **Account initialization baseline** flow in the auto-record hub guides new cards through balance, bank, tail and confirmation; optional WeChat/Alipay bill import follows account creation.
- Account detail shows card, balance, data source, last sync/calibration time and links to automation/calibration.

## 5. Budgets & Savings Goals

- Overall and per-category monthly budgets with warning at 80% and over-limit state.
- Progress bars, rotating glow border near/over limit, six-month budget history, monthly rows.
- Savings goals with target amount, progress and monthly planning.

## 6. Statistics & Monthly Reports

- Monthly expense, month-over-month change, savings rate, income, net, entry count.
- Category donut chart (top categories + other) with legend.
- Daily trend chart with magnetic scrubbing and haptic ticks.
- Six-month income/expense comparison bars.
- Insights drawer (top category, largest expense, daily average, month delta, budget status).
- Monthly report sheet with category bars, top 3 expenses and budget review.

## 7. Profile & Personal Space

- Centered avatar over the glass arch header, name, verified email, edit-profile button.
- Flowing soft light background (no line art) with optional custom photo background.
- Sections: financial management (accounts, budgets/goals, categories, consumption auto-record), preferences (language & region, report currency, appearance, background), security & privacy (Face ID/Touch ID, account security, about).
- Red sign-out confirmation; local settings remain available in guest mode.

## 8. Authentication

- **Password login** is the default tab; **email code login** is the second tab.
- Registration: email + agreements → send code → verify code → nickname + password + confirm password → optional Face ID onboarding.
- Existing accounts without a password are offered a **设置登录密码** page after verifying an email code.
- Language switch on the auth screen; legal document sheets for terms and privacy.
- Smooth entrance: shared breathing mark, flowing light background (no line art) with two breathing light pools that move when switching login method.

## 9. Consumption Auto-Record (消费自动记录)

Open **我的 → 消费自动记录**.

### Toggles
- **消费自动记录** master switch.
- **支付后截图记账** switch.

### Account baseline & balance
- List accounts with tail, data source, last sync and calibration state.
- **初始化账户**: type, name, initial balance, bank name, 4-digit tail, SMS sender (optional), confirmation summary, done screen; bank tail conflicts are rejected.
- **校准**: enter actual balance; FinFlow compares against computed balance and writes a calibration transaction for the difference.

### Official bill import
- **导入微信账单 / 导入支付宝账单**: pick an official exported CSV; preview shows new / duplicate / failed counts, time range, income/expense totals and failure reasons.
- Confirm to create transactions and an import batch; raw file is not stored.
- Dedupe: transaction ID first, then weak key (time + amount + direction + merchant + payment method); repeated import shows duplicates and writes nothing.

### Text / SMS recognition
- Paste bank SMS, WeChat or Alipay payment text; engine parses amount, direction, time, balance, tail and merchant.
- Bank SMS with a mapped tail routes to that card; missing/unknown tails go to **待确认交易**.
- WeChat/Alipay text routes to the matching wallet account (created on demand).

### Collections & tools
- **尾号映射管理**: list/add/delete tail mappings, bank, account, card type, SMS sender, merge-to-main-account flag; conflicts blocked.
- **待确认交易**: source, reason, amount, merchant, tail, time, redacted text; confirm to account, change category + confirm, batch confirm or ignore. Confirming a previously unknown tail learns the mapping.
- **快捷指令配置**: step-by-step guidance for bank SMS automation, screenshot automation and official bill fallback.

### Live Activity
- Entry recorded / pending / duplicate shows a compact Lock Screen + Dynamic Island card with title, subtitle, amount and phase color; automatically ends after several seconds. Local updates only; no APNs backend.

## 10. Guest Mode

- Browse Home, Transactions, Statistics and Profile with empty data.
- Profile mirrors the signed-in layout: centered visitor avatar, arch header, guest name and login/create-account buttons; local preferences (language, appearance, background, about) remain usable.

## 11. Widget & Live Activity

- Home Screen summary widget driven by a snapshot synced from the app.
- Live Activity feedback for auto-record outcomes (success / pending / duplicate).

## 12. Privacy controls

- Local SwiftData ledger; per-account stores; guest in-memory store.
- Face ID/Touch ID/passcode lock with real system authentication.
- No background sync with WeChat/Alipay/banks; no SMS inbox or other-app notification access.
- Raw bill files, SMS text and screenshots are parsed locally and not uploaded by default.

See [AUTO_RECORD_ARCHITECTURE.md](AUTO_RECORD_ARCHITECTURE.md) and [PRIVACY_AND_SECURITY.md](PRIVACY_AND_SECURITY.md) for details.
