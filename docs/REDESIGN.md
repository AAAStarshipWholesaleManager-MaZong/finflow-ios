# FinFlow 全局视觉重构审计与实施方案

日期：2026-12-23
范围：DesignSystem、Home、Transactions/Bills、Statistics、Profile、Accounts、Budgets、Categories、Add/Edit sheet、共享 Sheet、底部导航；同时新增 WidgetKit 小组件与轻点背面/快捷指令入口。

## 1. 设计方向

- **Product**: 给每天自己记账、想知道钱花到哪里的人使用的本地个人账本。
- **Character**: 安静、精确、带一点温度（quiet, exact, a little warm）。
- **World**: 一本整理得很好的纸质账本与低饱和的 Emerald 墨水；不是银行 Dashboard，也不是 Web 模板。
- **Moments**: 首页第一屏的大号总资产数字；统计页的支出占比图与趋势图。其他区域保持克制。
- **Signature**: 表格数字（等宽数字）为绝对主角，配合细的 Emarald 活跃下划线/进度条；不使用大字重、全大写英文标签或彩色装饰来制造层级。

## 2. 审计发现（代码与已验证截图）

### P0/P1 视觉问题

| 问题 | 位置（重构前） | 说明 |
| --- | --- | --- |
| 大面积海军蓝渐变 Hero + FlowField 曲线 | `BalanceCard.swift` | 蓝色渐变、径向光晕和装饰曲线压过数字本身，也是用户明确要求删除的 AI 模板特征 |
| 全大写英文标签 | `BalanceCard.swift` (`TOTAL BALANCE`/`INCOME`/`EXPENSE`/`NET SAVINGS`) | 与中文界面不一致，不是真实信息层级需要 |
| 圆角卡片 + 描边 + 阴影堆叠 | `FinFlowGlass.ffCard`、`ffInputCard`、`EntryDetailSheet`、`AssetDetailSheet`、`FinancePulseSheet`、旧 `AccountsView`、`BudgetsView`、`StatisticsView`、`MonthlyReportSheet` | 每个模块都有独立容器，视觉噪音大 |
| 彩色圆形/圆角图标底板泛滥 | `LedgerRow`、`QuickActionsCard`、`AddTransactionComponents`、`ProfileView`、旧 `StatisticsView`、`MonthlyReportSheet`、`CategoryManageRow`、`FinancePulseSheet`、`AssetDetailSheet`、`Game`/account rows | 分类色同时出现在图标底板、进度、圆环、列表和图表中，导致彩虹感 |
| 彩虹色图表 | `StatisticsView` 圆环图、`MonthlyReportSheet` 分类条、`BudgetsView` 历史图 | 直接使用 `category.colorHex` 给每个分类上色，未从财务数据语义出发 |
| 重复的概览信息 | Home 的 Hero 与 `MonthlyOverviewCard` | 同时显示收入/支出/净结余，信息重复 |
| 白色胶囊/玻璃胶囊装饰 | Home budget capsule、旧 Quick Actions 彩色圆、旧统计分段选择器、旧筛选 chips、旧月份箭头圆底板 | 胶囊作为装饰太多，而不是功能性控件 |
| 循环/发光装饰 | 旧 `FFGlowBorder` 在统计、月报、预算卡片上常驻 | 违反“精致而不浮夸”，且对可读性没有帮助 |
| Liquid Glass 使用不聚焦 | 旧 `EntryTypePicker` 玻璃胶囊等 | 玻璃出现在表单内部分段控件，而底部导航与浮动控件已有真实系统玻璃 |
| 个人中心像 Dashboard 卡片堆 | 旧 `ProfileView` | Hub 卡片 + 本机数据抽屉 + 隐私卡片；应改为原生设置列表 |

### 其他审计项

- 字号：大量 `.system(size:)` 硬编码且 `FinFlowFont.title` 与其他字号混用；重构后全部走 Token，图标尺寸除外。
- 圆角：24/16/13/12/10 混用，无嵌套规则；重构为 20（容器）/16（卡片）/12（控件/输入）/10（小控件，保留兼容别名）。
- 阴影：内容面普遍带阴影和描边；重构后内容面不再有阴影，玻璃只在原生控件上使用。
- 背景：`FinFlowBackground` 带两团径向色晕；重构后为纯系统背景。
- 状态：已有一轮修复的底部导航宽度与加号高度需保留；重构不改变原生 `UITabBar` 机制。

## 3. 设计系统重构

### 颜色

- Canvas/Surface/Grouped：使用 iOS 语义系统色（`systemBackground`、`secondarySystemBackground`、`systemGroupedBackground`、`secondarySystemGroupedBackground`、`tertiarySystemFill`）。
- 文本：`label` / `secondaryLabel` / `tertiaryLabel`；分隔线：`separator` 低透明度。
- 单一低饱和 Emerald 强调色：light `#1F6F60`，dark `#72BFAE`；文本版 `brandInk` light `#1A6154`，dark `#8AD3C2`。
- 收入：`#2C755B` / `#83C4A5`；支出：`#A65555` / `#DAA0A0`；转账：`#586A86` / `#97A8C2`；警告：`#9A6B29` / `#D3AB69`。
- 图表调色板：`FinFlowColor.chartColor(at:)`，只含 Emerald、灰绿、暖石色、中性灰等低饱和层次；数据模型中的分类颜色仍保留，但不再驱动图表颜色。
- 内容卡片阴影 `cardShadow` 设为透明，删除内容层漂浮感。

### 字体

- San Francisco 系统字体（不再使用 rounded design 作为金额字体），金额继续 `.monospacedDigit()`。
- `amountHero` 40 semibold、`amountLarge` 34 semibold、`title` 22 semibold、`strong` 15 semibold、`label` 15 medium、`body` 15 regular、`caption` 13 regular、`micro` 11 medium、`eyebrow` 12 medium。
- 删除全大写装饰标签；中文短标签为主。

### 间距与圆角

- 页面横向 20、模块间距 24、组间距 12、紧间距 8、微间距 4；保持 4pt 网格。
- 圆角：容器 20、卡片 16、控件/输入/小图标 12、卡片紧凑 12；胶囊只用于系统分段/真实按钮形状。
- 内容底部安全区 `contentBottomInset = 78`（64+6+8），所有滚动页继续让出底部导航。

### 原生组件

- `FinFlowGlass.swift`: `ffCard`/`ffInputCard` 改为纯系统 surface 分组，无阴影、无描边；保留 `.ffGlass*` 为 iOS 26 `.glassEffect` 与低版本系统材质回退。
- `FinFlowComponents.swift`: 去掉径向背景色晕；新增 `FFSectionHeader`、`FFProgressBar`；`FinFlowBackground` 变为纯 `FinFlowColor.background`。
- `FinFlowCharts.swift`: 趋势图改平色、细柱、细轴标签、磁吸游标保留。
- 动效：保留按压微缩与触感、趋势游标、弹性抽屉、预算面板的流体展开；删除常驻发光边框，降低 Tilt sheen 强度，缩短 stagger 位移与延迟。

## 4. 逐页实施

### Home
- 移除“欢迎回来”重复标题，进入页面后直接以数字为视觉中心。
- Hero 变为透明背景上的 open typography：总资产大数字、较上月 delta、收入/支出/净结余三列、本月储蓄率细进度条；删除旧月度概览卡。
- 个人资产模式与降级模式继续共用同一版式，降级模式保持“本月日常花销概览 / 本月花销”与 `home.spendingOverview` 标识。
- Quick Actions 去掉彩色圆形底板，改为纯 SF Symbol + 标签的安静动作行；语义色只落在图标上。
- 预算胶囊改为紧凑的“本月预算”行 + 进度条，保留点击展开的流体面板与 alert 列表。
- Recent Transactions 使用更轻的 LedgerRow：无色块底板，中性图标，金额右对齐；Spending Trend 使用纯色柱与下划线范围切换。
- 顶部栏去掉渐变头像与白色描边，保留轻量问候、日期、提醒与隐藏金额。

### 账单 Bills
- 搜索栏变系统填充胶囊/圆角填充，无描边阴影。
- 列表/日历模式变为下划线选中状态；筛选改为纯文字标签；月份切换去掉圆形底板。
- 日历容器只保留一个系统 surface；选中日期用品牌色圆，今天用细描边；保留语义小圆点。
- 日期分组、金额右对齐、列表/日历/搜索/筛选功能全部保留；`transactions.*` 可访问性标识不变。

### 统计 Statistics
- 汇总从卡片改为开放版式：支出大数字 + 较上月 + 储蓄率；下方三列收入/净结余/记账笔数，以细线分隔。
- 分类圆环改用低饱和调色板，中心显示本月支出；图例取消彩虹色。
- 趋势/六个月对比去掉卡框，柱形使用语义收入/支出色或 Emerald；保留月份切换、磁吸游标、弹性洞察抽屉与月报功能。
- 月报移除常驻光晕与 hero 卡片，分类条改用 tonal 色阶。

### 我的 Profile
- 重构为原生 `List(.insetGrouped)`：管理（账户/预算/分类）、本机数据、关于分组；所有行具有统一图标列、主副文案、chevron 和可点击面积。
- 删除旧 hub 卡片与本机数据抽屉（数据仍全部展示在分组列表中）；隐私说明作为 Section footer。
- 保留 `profile.accounts`/`profile.budgets`/`profile.categories` 与 sheet 行为，以及 DEBUG 截图 hook。

### 账户 / 预算 / 分类
- Accounts：原生 List 分组，开放总资产摘要（总/资产/负债），账户行轻量，swipe 删除 + 行点击编辑；账户编辑改为原生 Form。
- Budgets：原生 List 分组，总预算/分类预算/历史；去除光晕与卡框；分类预算行点击编辑 + swipe 删除；预算编辑器改为原生 Form。
- Categories：保留原生 List；图标不再放在彩色方块内，仅保留小色点；编辑器改为原生 Form。

### Add / Edit 记账 Sheet
- 类型切换改用原生 segmented Picker，选中状态清楚且不过度装饰。
- 金额仍是核心：大号等宽数字、聚焦时仅出现细 Emerald 线，无胶囊装饰。
- 分类改为 4 列紧凑网格：无边框、无色块循环，选中用轻 Emerald 填充；图标统一中性色。
- 账户行去掉彩色图标底板；日期/时间、备注、标签、附件使用轻量系统分组；保留键盘交互、保存条、错误提示、编辑模式。
- 底部保存按钮继续用原生 glass prominent（iOS 26）与品牌色 fallback。

### 底部导航
- 保持由 `UIViewRepresentable` 包装的原生 `UITabBar`（4 项 + 独立 SwiftUI 加号），不替换为自绘 TabView 玻璃，也不破坏现有 `app.tabBars` 自动化。
- 继续使用已验证的宽度补偿 `tabBarGlassOverflow = 24` 与光学抬升 `addButtonOpticalLift = 10`。
- 选中图标/文字使用品牌墨色，未选中使用系统次级文字色；系统 Liquid Glass lens 由 UIKit 负责（若需进一步弱化选中灰胶囊，只通过系统允许的 appearance 属性，不手绘 lens）。

### 共享 Sheet 与详情
- Entry Detail：去掉彩色圆形图标底与胶囊标签；编辑/删除改用系统 bordered/borderedProminent 按钮；详情仍为分组 surface。
- Asset Detail：summary 与账户列表去除卡框与色块，使用 open summary + 中性图标列表。
- Finance Pulse：行图标去圆底，使用 tone 色直接绘制 SF Symbol；卡片去阴影/描边。

## 5. 轻点背面（Back Tap）与收据识别

- **结论**：iOS 不允许第三方 App 直接监听“背面双击”硬件事件。系统级入口是：设置 → 辅助功能 → 触控 → 轻点背面 → 双击 → 选择快捷指令。因此 FinFlow 实现的是：任意快捷指令（包含“打开 URL”动作）调用 `finflow://scan`，App 打开后立即进入原生收据识别流程；用户可以把它绑定到轻点背面两次。
- App 侧实现：
  - 注册 URL Scheme `finflow`（`FinFlow/Resources/Info.plist`）。
  - `RootView.onOpenURL` 处理 `finflow://scan`、`finflow://add?kind=expense|income|transfer`、`finflow://transactions|statistics|profile`。
  - 新增 `ReceiptParser`（纯本地启发式，无网络）：从 OCR 文本中提取金额（优先“实付/合计/总计…”标签）、日期、商家名、分类建议；单元测试覆盖。
  - 新增 `ReceiptScannerView`：真机使用 VisionKit `DataScannerViewController` 实时文字识别；模拟器/无相机使用 PhotosPicker + Vision `VNRecognizeTextRequest` 识别照片。
  - 识别结果仅作为草稿，展示金额/商家/日期/建议分类；用户点“填入记账”进入现有 `AddTransactionSheet` 预填，仍需手动确认保存。
  - `AddTransactionSheet` 支持 `prefilledReceipt` 与 `onSaved`，不改变原有新增/编辑/保存逻辑和模型。
  - DEBUG `FINFLOW_DEBUG_OPEN_SCAN=1` 仅用于截图/UI 测试入口。

### 快捷指令设置步骤（真机）

1. 打开“快捷指令” App，新建快捷指令，命名如“小票记账”。
2. 添加动作“打开 URL”，URL 填 `finflow://scan`。
3. 设置 → 辅助功能 → 触控 → 轻点背面 → 双击 → 选择“小票记账”。
4. 轻点手机背面两下 → 打开 FinFlow 收据识别 → 将小票对准相机（或从相册选图）→ 识别结果 → 填入记账 → 确认保存。

> 注意：轻点背面是系统设置，App 无法代替用户开启；首次使用相机需允许相机权限。识别为启发式，最终金额/分类/日期可在记账 Sheet 中修改。

## 6. 原生 WidgetKit 小组件

- 新增 `FinFlowWidgets` app extension target（`com.finflow.app.widgets`），提供 Small 和 Medium 两种尺寸的 `FinFlowSummaryWidget`。
- 数据共享：`FinFlowWidgetSnapshot` 通过 App Group `group.com.finflow.shared` 存放在共享 UserDefaults；App 通过 `WidgetSnapshotSyncView` 在账本变化时写入摘要并调用 `WidgetCenter.reloadAllTimelines()`。SwiftData 模型本身不改。
- Widget 显示：总资产（无账户时显示本月花销）、本月收入/支出/净结余、预算进度；空数据时诚实显示引导文案；Medium 带“识别小票记账”和“记一笔”深链。
- Widget 采用系统语义颜色与低饱和 Emerald，不堆渐变。

> 免费 Apple ID 的签名能力不包含 App Groups 与多个扩展的完整授权；真机通过 Sideloadly 免费签名时，Widget/App Group 可能无法在设备上生效。该功能在 Simulator 与使用正确 App Group/Provisioning 的签名环境下为完整原生实现；若免费签名安装失败，需付费开发者账号或移除 widget 后仅安装主 App。此限制会在验证章节如实记录。

## 7. 约束遵守

- 未修改 `Account`、`Category`、`Transaction`、`Transfer`、`UserProfile`、`Budget` 的字段/语义；新增仅有 App Group 摘要与 URL/Widget 支持文件。
- 财务计算继续使用 `FinanceCalculator`；未修改任何余额、预算或统计公式。
- 保留所有原有 Tab、筛选、搜索、日历、编辑、删除、转账、预算、月报、资产详情等功能。
- 未引入 WebView、第三方库或静态假页面。
- Liquid Glass 仍通过 iOS 26 原生 `.glassEffect` / `.buttonStyle(.glass)` / `.glassProminent`，低版本走系统材质回退；底部导航仍为原生 `UITabBar`。
- 深色模式完全由 iOS 语义色与自定义动态色适配，不是简单反色；Safe Area、Dynamic Type、Reduce Motion/Transparency 继续按 Token 处理。
