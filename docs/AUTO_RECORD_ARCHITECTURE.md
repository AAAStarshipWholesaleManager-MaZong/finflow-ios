# FinFlow Auto-Recording Architecture — Account Baseline, Bank SMS, Bill Import, OCR & Live Activities

Implementation: FinFlow 1.0 (SwiftData, iOS 17+, Swift 5). This document covers the account initialization baseline, auto-recording engine, App Intents, bill import, screenshot OCR, pending queue, balance calibration and Live Activity feedback.
本文所有“自动”能力都遵守同一个边界：**不后台拉取微信/支付宝/银行数据，不读取系统短信收件箱或其他 App 的通知**。自动记账 = 用户预先配置自动化后，对单笔支付事件做本地解析，进入自动入账或待确认队列。

---

## 1. 总体架构和模块划分

```
Presentation
├─ AutoRecordSettingsView        自动化中心（总开关、账户基线、账单导入、粘贴识别、工具入口）
├─ AccountInitializationView     首次账户初始化（类型/余额/尾号映射/确认/跳过或导入账单）
├─ BillImportPreviewView         账单导入预览（新增/重复/失败、时间范围、收支合计）
├─ PendingItemsView              待确认队列（确认到账户、改分类确认、批量确认、忽略）
├─ BalanceCalibrationView        余额校准（系统余额 → 实际余额 → 差额流水）
├─ CardTailMappingView           尾号映射管理（新增、冲突检测、删除）
├─ ShortcutGuideView             快捷指令配置引导
└─ AccountDetailView             账户详情中的来源、上次同步、校准与入口

Coordination
├─ FinFlowAutoRecordEngine       唯一写入口：解析 → 路由 → 幂等 → Transaction / PendingItem
└─ FinFlowLiveActivityManager    识别成功/待确认的 Live Activity 本地反馈

Parsing (纯本地，可单测)
├─ FinFlowBankSMSParser          BankSMSParser：模板化银行短信解析
├─ FinFlowBillFileParser         BillFileParser：编码探测 + CSV 表头映射
├─ FinFlowOrderTextParser        订单 OCR 文本 → 金额/商户/时间/支付方式
├─ FinFlowOrderScreenshotParser  ScreenshotParser：Vision OCR + 文本解析
└─ FinFlowParserTemplateDefaults 内置模板与版本化种子

Persistence (SwiftData)
├─ Account / Transaction（扩展来源、外部单号、批次、状态）
├─ CardTailMapping / ImportBatch / PendingItem
├─ BalanceAdjustment / ParserTemplate / ScreenshotParseRecord
└─ ImportBatch + Transaction.importBatchId（撤销导入）

Integration
├─ App Intents: RecordPaymentTextIntent / RecordPaymentIntent
│               ImportBankSMSIntent / ImportOrderScreenshotIntent
├─ Shortcuts provider（App Shortcuts 短语）
├─ Share / document import: 账单 CSV 通过 fileImporter 进入预览
└─ WidgetKit extension: FinFlowLiveActivityWidget（Dynamic Island + 锁屏）
```

写入路径只有 `FinFlowAutoRecordEngine`。UI、Intent、粘贴文本都调用它，避免多套记账逻辑产生重复流水。

---

## 2. 数据模型定义

SwiftData 模型位于 `FinFlow/Features/AutoRecord/AutoRecordModels.swift`，`FinFlowSchema` 已注册全部模型；新增字段均为可选，旧本地库可轻量迁移。

### Account（扩展）
`id, typeRaw, name, bankName, initialBalance, lastFourDigits, cardThemeID, autoRecordEnabled, lastCalibratedAt, dataSourceRaw, lastSyncedAt, …`
当前余额仍由 `FinanceCalculator.balances(accounts:transactions:transfers:)` 实时推导，不存冗余当前余额，避免账本与余额字段不一致；`lastBalance` 仅记录最近一次校准填写值。

### Transaction（扩展）
`id, account, category, amount, kindRaw, occurredAt(date), note, tags, attachmentData, sourceRaw, externalTransactionId, importBatchId, statusRaw, rawReference`
- `source`: manual / shortcutText / bankSMS / wechatBill / alipayBill / orderScreenshot / balanceAdjustment
- `externalTransactionId`: 去重键（账单交易号、`sms|hash`、`screenshot|hash`、`pending|uuid`）
- `rawReference`: 弱去重键或脱敏原文引用

### CardTailMapping
`id, bankName, tailNumber, accountID, cardType, smsSender, mergeToMainAccount, createdAt`

### ImportBatch
`id, sourceTypeRaw, fileHash, parserVersion, importedAt, newCount, duplicateCount, failedCount, rawFileDeleted, fileName, accountID, reverted`

### PendingItem
`id, sourceTypeRaw, rawTextRedacted, parsedAmount, parsedTime, parsedTail, parsedMerchant, parsedDirectionRaw, parsedPaymentMethod, reasonRaw, statusRaw, imageHash, ocrTextRedacted, createdAt, resolvedTransactionID`

### BalanceAdjustment
`id, accountID, expectedBalance, actualBalance, difference, createdAt, transactionID`

### ParserTemplate
`id, bankName, version, regexRules(JSON), enabled, builtIn, updatedAt`
每个账户库首次准备时写入内置模板（招行、工行、建行、中行、农行、通用银行，version 2）。

### ScreenshotParseRecord
`id, imageHash, ocrTextRedacted, parsedAmount, parsedMerchant, parsedTime, sourceApp, statusRaw, isDuplicate, createdAt, pendingItemID`

### 隐私与删除
- 原始 CSV 文件只在 `fileImporter` 的 security-scoped 访问期间读取，不落盘保存，`ImportBatch.rawFileDeleted = true`。
- 截图默认只在内存中做 Vision OCR；持久化 `imageHash` + 脱敏 OCR 文本，不保存原图。原图由系统截图/照片 App 管理，用户删除即可。
- 短信只持久化脱敏文本（尾号掩码、8 位以上数字串掩码），完整短信文本不写入日志。
- 云同步能力当前仍只上传账户摘要（`finflow_ledger`）到用户自己的 Supabase `user_metadata`，不上传账单文件、短信原文、截图或 OCR 全文。

---

## 3. 首次初始化流程和状态机

```
[form] --下一步--> [confirm] --确认初始化--> [done]
  ^                    |                       |
  |------返回----------|                       |--导入微信/支付宝账单--> BillImportPreviewView
                                                |--跳过/完成--> dismiss
```

- `form`：账户类型（借记卡/信用卡/微信/支付宝/现金/其他）、名称、初始余额；银行卡填写银行名称、4 位尾号、短信发送号码（可选）；微信/支付宝提示可导入官方账单或跳过。
- `confirm`：展示账户、类型、初始余额、银行、尾号映射摘要；尾号冲突在写库前检查：
  - 已有 `CardTailMapping.tailNumber` 相同 → 拒绝并显示当前绑定账户；
  - 已有账户（旧数据）同尾号且同银行 → 拒绝。
- 写入：`Account(lastCalibratedAt = now, dataSource = .manual)`；银行卡同时插入 `CardTailMapping`。
- `done`：展示当前来源、上次同步、是否已校准；微信/支付宝提供“导入账单”按钮（`fileImporter` → 预览 → 写入批次），银行卡可跳过；余额可在账户详情/自动化中心校准。
- 兼容旧的新增账户表单 `AccountEditorSheet`：保存时同样解析银行名、写 `bankName`、做尾号冲突检测并创建/更新尾号映射；这样从“钱包”手动加卡也能被短信路由识别。

### 快捷指令配置（对应需求 5）
- 打开“快捷指令”→“自动化”→ 新建个人自动化 → “信息”触发器，发送者填银行短信号码（如 95555）。
- 添加操作 “App” → FinFlow → “通过短信自动化记录银行卡消费”；
  “短信内容”= 短信正文变量；“发送号码”= 发送者/号码变量。
- “支付后截图记账”：iOS 27+ 可尝试“截屏时”自动化；旧系统用共享菜单或快捷指令 App 手动运行 “支付后截个图，自动记一笔”，把截图图片传入“订单截图”。
- 通知自动化（iOS 27+“收到通知时”）属于可选增强，可能漏记；完整性由定期账单导入兜底，不作为唯一数据源。
- App Intents 字段细节：
  - `ImportBankSMSIntent(smsText: String, sender: String?)` → `processText`
  - `ImportOrderScreenshotIntent(image: IntentFile)` → `processScreenshot`
  - `RecordPaymentTextIntent(text: String)` / `RecordPaymentIntent(amount: Double, merchant: String, source, cardTail?, isIncome)`
  - `PrepareAutoRecordIntent` 创建默认微信/支付宝钱包账户
- 若系统限制后台执行/进程被挂起，记录会在恢复时由 Intent 重试执行或进入待确认；快捷指令结果对话框会提示“已记录/待确认/已跳过”。

---

## 4. 账单导入解析流程与去重策略

```
fileImporter(CSV)
  → Data(contentsOf: security-scoped URL)       // 仅在内存
  → decode: UTF-8 BOM / UTF-16 / UTF-8 / GB18030
  → csvLines + 表头定位（前 60 行含“交易时间”+“金额”）
  → columnMap（微信/支付宝列名兼容）
  → 行解析：时间、收支方向、金额、对方、商品、支付方式、状态、交易单号
  → previewBill: 与已有 Transaction 去重 → newRows / duplicateCount / failures
  → 用户确认 → commitBill 写入 Batch + Transactions（再次去重）
```

- 支持列名：交易时间/付款时间、交易对方、商品/商品说明、收/支、金额(元)/金额、支付方式/收/付款方式、当前状态/交易状态、交易单号/交易订单号/交易号。
- 编码：UTF-8 BOM、UTF-16 LE/BE、UTF-8、GB18030（GBK 超集）。
- 金额清洗 `¥/￥/,/元`；日期格式 `yyyy-MM-dd HH:mm:ss`、`yyyy/MM/dd HH:mm:ss` 等。
- 跳过规则行 `---`、空行；状态含“关闭/失败”或“不计收支/空方向”的行计入失败并保留原因（行号+原因+行预览），不崩溃。
- 去重优先级：
  1. 有交易单号：`"<source>|id|<交易单号>"` 作为 `externalTransactionId`；
  2. 无交易单号：弱去重键 `"<source>|weak|<时间>|<金额>|<方向>|<对方>|<支付方式>"` 存入 `rawReference`；
  3. 同一文件内重复也会计入 `duplicateCount`；
  4. 提交时用当前数据库重新计算，保证同一文件连续导入两次不重复写。
- 导入批次记录新增/重复/失败数量与解析器版本，原始文件标记已丢弃；`revertBatch` 可撤销该批次（P1，引擎已实现）。
- PDF/压缩包解析为 P2 预留：当前文件类型仅 CSV/纯文本/数据；遇到不支持文件提示失败而不崩溃。

---

## 5. 银行卡短信自动化流程、App Intents 接口和快捷指令配置说明

```
Shortcuts 短信自动化 / 粘贴文本
  → ImportBankSMSIntent(text, sender)
  → processText → 总开关检查（关闭则 .disabled，不写任何数据）
  → ParserTemplate 加载（按银行名/发送号码匹配模板，否则通用模板）
  → 提取 金额、方向、时间、余额、尾号、商户；脱敏文本
  → 幂等键 sms|sha256(规范化文本) 查 Transaction 是否存在 → 重复则 .duplicate
  → 路由：尾号 → CardTailMapping（先按银行名缩小）→ Account
         无尾号且非微信/支付宝 → 待确认 missingTail
         有尾号但未登记/冲突 → 待确认 unknownTail
         微信/支付宝文本 → 钱包账户，必要时创建默认钱包
  → 成功后写 Transaction(source .bankSMS/.shortcutText, status .confirmed)
    并刷新 account.lastSyncedAt / dataSource；触发 Live Activity
  → 否则写 PendingItem(status .pending)，重复触发不会重复入队
```

- 模板版本：`ParserTemplate.version` + `regexRules` JSON；内置模板通过 `seedTemplatesIfNeeded` 写入账户库；更新模板只需提升版本/更新规则并保留已入库记录。
- 解析失败原因：`amountNotRecognized` / `parseFailed`；保留脱敏文本、脱敏 OCR（若有）、金额和尾号（若已解析）供确认。
- 自动化关闭后：`processText` 直接返回 `.disabled`，不写流水也不入队；已有数据不受影响。
- 重复执行：同一短信文本哈希相同即返回 `.duplicate`，不会重复入账。

---

## 6. 订单截图快捷指令流程、OCR 解析与去重策略

```
Shortcuts 截图自动化 / 共享菜单
  → ImportOrderScreenshotIntent(image: IntentFile)
  → 读取 security-scoped fileURL 的 Data
  → 截图总开关检查（关闭 → .disabled）
  → imageHash = SHA256(imageData)
  → 若 ScreenshotParseRecord 已存在同 hash → .duplicate（不再建待确认）
  → FinFlowOrderScreenshotParser:
      VNRecognizeTextRequest(languages ["zh-Hans","en-US"], accurate)
      识别文本按 y 排序再解析
  → FinFlowOrderTextParser：
      金额优先 “实付/合计/支付金额/¥/元”
      支付方式：微信/支付宝/银行卡/零钱/余额宝
      尾号：尾号1234 / (1234) / ****1234
      商户：收款方/商户/付款给/… 或首个非按钮文本行
      时间：yyyy-MM-dd HH:mm(:ss)
  → 路由：支付方式 → 钱包/尾号映射；成功写 Transaction(source .orderScreenshot)
      + ScreenshotParseRecord(.confirmed)
  → 识别失败/尾号缺失/未匹配账户：
      PendingItem（金额/方向/商户/尾号尽量保留）+ ScreenshotParseRecord(.pending)
  → 同一截图重复触发：图片哈希命中直接跳过，幂等
```

- 本地 OCR，不上传图片；默认不保存原图，只留 `imageHash` 与脱敏 OCR 文本。
- 识别失败不崩溃：Vision/解析错误被转为待确认原因 `amountNotRecognized` / `parseFailed`。
- 测试通过纯文本解析器覆盖金额/商户/支付方式；无效图片输入验证待确认与重复跳过。

---

## 7. 同一银行多卡尾号路由规则

1. 初始化每张卡时登记尾号，`CardTailMapping(accountID)` 指向各自账户（或“合并到主账户”时都指向主账户，`mergeToMainAccount = true` 记录策略）。
2. 收到带尾号短信：
   - 取全部 `tailNumber == tail` 映射；
   - 若同时命中多个，优先用银行名精确匹配缩小；
   - 仅剩 1 个 → 路由该 `accountID`；
   - 仍多于 1 个或 0 个 → 不强行归户，进入待确认 `unknownTail`；
   - 兼容旧数据：没有映射时按 `account.lastFourDigits == tail` 且银行卡类型匹配。
3. 尾号缺失：银行短信无尾号 → 待确认 `missingTail`，不自动匹配默认银行账户。
4. 未登记尾号：不猜测，进入待确认；用户确认到某账户时，引擎自动学习并写入新的 `CardTailMapping`（尾号 → 所选账户）。
5. 冲突处理：新增/编辑账户与尾号映射页都会检查尾号已绑定账户并拒绝冲突。`CardTailMappingView` 支持手动新增、删除、`smsSender` 辅助字段与“合并到主账户”标记。
6. 微信/支付宝文本：仅在无尾号且明确是钱包文本时路由钱包账户；含“银行/尾号/信用卡/储蓄卡”等词优先走银行卡规则。

---

## 8. 待确认队列、余额校准与灵动岛反馈设计

### 待确认队列
- `PendingReason`：missingTail / unknownTail / accountNotFound / amountNotRecognized / parseFailed / duplicateSuspected。
- UI：`PendingItemsView` 支持按账户“确认到账户”、按分类“改分类并确认”、批量确认到指定账户、忽略；展示来源、原因、金额/方向、商户、尾号、时间与脱敏文本。
- 确认后写 Transaction（来源映射、状态 confirmed），更新 ScreenshotParseRecord 状态，必要时学习尾号映射；忽略只改状态不写流水。
- 幂等：同脱敏文本/图片哈希的待确认不会重复入队。

### 余额校准
- `expected = FinanceCalculator.balances(...)`；
- `difference = actual − expected`；
- 若差额 ≠ 0，写一笔 `source = .balanceAdjustment` 的流水（正数收入、负数支出），类别为空；
- 写入 `BalanceAdjustment`，更新 `account.lastCalibratedAt`、`lastBalance`（最近实际值）、`lastSyncedAt`；
- 结果：实时计算余额 == 用户填写的实际余额。

### 灵动岛 / Live Activity
- 共享 `FinFlowRecordActivityAttributes`（`FinFlow/Shared/FinFlowLivingActivityAttributes.swift`），app 与 widget extension 同时编译。
- `FinFlowLiveActivityManager.report` 在以下时机调用：
  - 成功入账：标题“已记账”，副标题“账户 · 商户”，金额文本，success 图标；
  - 进入待确认：标题“待确认”，副标题识别到一笔金额/原因；
  - 重复跳过：标题“已跳过重复”。
- `FinFlowLiveActivityWidget` 同时实现锁屏卡片与 Dynamic Island（展开/紧凑/最小），`staleDate` 8–14 秒，定时结束后自动收起；App 内也可再次触发更新。
- **边界**：App 仅在前台/进程活跃时直接更新 Live Activity；后台持续更新需要 APNs 推送（服务端 token 更新），当前没有后端，因此不做假的后台推送；无推送时降级为打开 App 后由 `FinFlowLiveActivityManager` 更新。`Info.plist` 已添加 `NSSupportsLiveActivities`（app 与 widget）。
- Live Activity 仅展示反馈，不接收数据、不提供写入入口。

---

## 9. MVP 任务拆解

P0（本次已落地）：
1. 手动账户 + 初始余额 + 账户初始化基线（类型/名称/余额/银行/尾号/确认/跳过/导入账单入口）。
2. 银行尾号映射 + 冲突检测 + 同银行多卡精确路由 + 缺失/未知尾号待确认。
3. 微信/支付宝 CSV 导入：编码探测、表头映射、预览（新增/重复/失败/时间范围/收支合计）、提交、按交易号/弱键去重、批次记录、原始文件不保存。
4. 短信/文本解析模板 + `ImportBankSMSIntent` + 幂等 + 待确认队列。
5. 订单截图 `ImportOrderScreenshotIntent` + Vision OCR + 文本解析 + 图片哈希幂等 + 待确认。
6. 余额校准（差额流水 + 校准记录 + 上次同步/数据来源显示）。
7. 自动化总开关/截图开关，关闭后不再写入。
8. 灵动岛/锁屏 Live Activity 前台反馈。
9. 待确认页、尾号映射页、快捷指令引导页、账户详情入口。

P1（部分已落地）：
- 分类规则学习：当前按商户/文本关键词映射默认类别；用户手改分类后学习规则（待后续持久化规则表）。
- 撤销导入：`revertBatch` 已实现（UI 入口可后续补到批次管理页）。
- 导入批次管理页（模型/记录已有，独立列表页待补）。
- 多卡合并策略：`mergeToMainAccount` 字段与手动绑定主账户已支持；自动合并建议待补。
- 灵动岛前台反馈：已实现。

P2（预留，不在本次范围）：
- iOS 27 通知自动化增强（依赖系统触发器可用性，可能漏记）。
- PDF/压缩包账单解析。
- 灵动岛后台 APNs 更新。
- 云同步全量数据加密与删除机制（当前仅账户摘要 metadata，不上传原始文件）。

App Store 合规提示：
- 金融类 App 建议以企业主体提交并准备相应资质；文案不得写“自动同步微信/支付宝/银行卡”。
- 隐私政策需明确：采集范围（用户主动导入的账单/转发短信/截图 OCR 结果）、目的（本地记账）、存储（本机 SwiftData + 可选账户摘要云备份）、删除方式（用户可在 App 内删除交易/账户/待确认项，或删除 App 清除本地数据）、不采集系统短信收件箱/其他 App 数据。
- 所有自动化可关闭、可撤销、可降级；解析失败进入待确认，不静默丢弃。

---

## 10. 关键 Swift 代码骨架

### 10.1 App Intents 入口（`AutoRecordIntents.swift`）

```swift
struct ImportBankSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "通过短信自动化记录银行卡消费"
    static var openAppWhenRun = false

    @Parameter(title: "短信内容") var smsText: String
    @Parameter(title: "发送号码") var sender: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            let outcome = try await MainActor.run {
                try AutoRecordIntentBridge.recordText(smsText, sender: sender)
            }
            return .result(dialog: "\(intentDialog(for: outcome))")
        } catch {
            return .result(dialog: "\(error.localizedDescription)")
        }
    }
}

struct ImportOrderScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "支付后截个图，自动记一笔"
    @Parameter(title: "订单截图", supportedContentTypes: [.image]) var image: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = try await MainActor.run { try AutoRecordIntentBridge.screenshotData(from: image) }
        let outcome = try await AutoRecordIntentBridge.recordScreenshot(data: data)
        return .result(dialog: "\(intentDialog(for: outcome))")
    }
}
```

### 10.2 统一解析协议与短信解析

```swift
protocol BankSMSParser {
    func parse(_ text: String, sender: String?, rules: [ParserRuleSet]) throws -> BankSMSParseResult
}
protocol BillFileParser {
    func parse(data: Data, source: FinFlowImportSource) throws -> BillParseResult
}
protocol ScreenshotParser {
    func parse(imageData: Data, sourceApp: String?) async throws -> OrderParseResult
}
```

`FinFlowBankSMSParser` 用 `ParserRuleSet` 的 `amountPatterns / balancePatterns / tailPatterns / timePatterns / merchantPatterns / incomeWords` 从模板加载规则；无匹配时回退通用模板。解析过程是纯函数，日志只记录脱敏文本与错误原因。

### 10.3 尾号路由（`FinFlowAutoRecordEngine.resolveAccount`）

```swift
if let tail {
    let matching = mappings.filter { $0.tailNumber == tail }
    let scoped = bankName.map { bank in
        matching.filter { $0.bankName.contains(bank) || bank.contains($0.bankName) }
    } ?? matching
    if scoped.count == 1, let mapping = scoped.first {
        return accounts.first { $0.id == mapping.accountID }
    }
    if scoped.count > 1 { return nil }       // 冲突 → 待确认
    return accounts.first {                  // 兼容旧数据
        $0.type.isBankCardStyle &&
        String(($0.lastFourDigits ?? "").filter(\.isNumber).suffix(4)) == tail
    }
}
```

### 10.4 去重写入（节选）

```swift
let externalKey = "sms|" + FinFlowHashing.sha256Hex(normalizedText)
if transactionExists(externalKey: externalKey, in: context) { return duplicateOutcome(...) }

let transaction = Transaction(
    amount: amount, kind: kind, date: date, note: note,
    account: account, category: category,
    source: .bankSMS, externalTransactionId: externalKey,
    status: .confirmed, rawReference: parsed.rawRedacted
)
context.insert(transaction)
```

账单按 `source|id|orderId`（弱去重 `source|weak|…`）写入 `externalTransactionId` / `rawReference`；截图按 `screenshot|<imageHash>` 入 `externalTransactionId`。

### 10.5 CSV 编码探测（节选）

```swift
if data.starts(with: [0xEF, 0xBB, 0xBF]) {
    return (String(data: data.dropFirst(3), encoding: .utf8), "UTF-8 BOM")
}
if let text = String(data: data, encoding: .utf8) { return (text, "UTF-8") }
let gb = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
    CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
return String(data: data, encoding: gb).map { ($0, "GB18030") }
```

### 10.6 余额校准（节选）

```swift
let expected = FinanceCalculator.balances(
    accounts: accounts, transactions: transactions, transfers: transfers)[account.id]
    ?? account.initialBalance
let difference = actualBalance - expected
if difference != 0 {
    context.insert(Transaction(
        amount: abs(difference),
        kind: difference > 0 ? .income : .expense,
        date: .now, note: "余额校准", account: account,
        source: .balanceAdjustment, status: .confirmed
    ))
}
context.insert(BalanceAdjustment(
    accountID: account.id, expectedBalance: expected,
    actualBalance: actualBalance, difference: difference))
account.lastCalibratedAt = .now
```

### 10.7 Live Activity（节选）

```swift
let state = FinFlowRecordActivityAttributes.ContentState(
    title: "已记账", subtitle: "\(account.name) · \(note)",
    amountText: "-¥38.50", phase: .success)
if let current = Activity<FinFlowRecordActivityAttributes>.activities.first {
    await current.update(ActivityContent(state: state, staleDate: .now + 8))
} else {
    try Activity.request(
        attributes: FinFlowRecordActivityAttributes(sourceLabel: "FinFlow"),
        content: ActivityContent(state: state, staleDate: .now + 8),
        pushType: nil)      // 无 APNs 后端；后台更新降级为打开 App 后更新
}
```

---

## 11. 测试用例清单

自动化测试位于 `FinFlowTests/FinanceCalculatorTests.swift`（`AutoRecordModuleTests`），覆盖：

| # | 场景 | 断言 |
|---|------|------|
| 1 | 招商银行两张卡尾号 1234 / 5678 | 带 1234 短信入 A 账户；5678 入 B 账户（`testSameBankTwoCardsRouteByTailAndMissingTailQueuesPending`） |
| 2 | 尾号缺失 / 未登记 9999 | 进入待确认，不写 Transaction，原因分别为 missingTail / unknownTail（同上） |
| 3 | 同一短信触发两次 | 仅 1 笔流水，第二次 duplicate（`testSameSMSIsIdempotent`） |
| 4 | 微信 CSV 预览 + 二次导入 | 首次新增 3 笔；第二次新增 0 / 重复 3；合计与编码正确（`testBillCSVPreviewAndRepeatImportDeduplicates`） |
| 5 | 订单 OCR 文本 | 金额 28.50、商户 瑞幸咖啡、支付方式 微信支付（`testOrderTextParserExtractsAmountMerchantAndMethod`） |
| 6 | 无效截图重复触发 | 首次 pending + ScreenshotParseRecord(.pending)；第二次 duplicate；不崩溃（`testInvalidScreenshotQueuesPendingOnceAndDoesNotCrash`） |
| 7 | 余额校准 100 → 80 | difference -20，生成 expense 校准流水，实时余额 80（`testBalanceCalibrationCreatesAdjustmentAndMatchesActualBalance`） |
| 8 | 关闭自动化 | `.disabled`，无流水、无待确认（`testAutomationToggleOffWritesNothing`） |
| 9 | 原始文件删除 | `ImportBatch.rawFileDeleted == true`（账单提交断言） |
| 10 | App Intent 参数 | 编译期验证 `ImportBankSMSIntent` / `ImportOrderScreenshotIntent` 的 IntentFile 与 String 参数；Live Activity 前台由 widget 实现（真机验证） |
| 11 | 旧测试回归 | 原 `PaymentAutoRecordTests` 与 `FinanceCalculatorTests` 保持通过 |

真机/手工验收建议：
- 在 iPhone 上配置短信自动化，实际发送/转发一条带尾号与一条不带尾号的银行短信，检查“已记账”与“待确认”反馈（Live Activity）。
- 导出微信/支付宝 CSV 到“文件”，在自动化中心导入并二次导入，确认预览重复数量与流水平衡。
- 支付后截图触发快捷指令；同一截图再触发一次确认不重复；换一张无法识别的截图确认进入待确认。
- 校准余额后返回账户详情，确认余额与摘要一致；关闭自动化总开关后再发一条短信确认不入账。
