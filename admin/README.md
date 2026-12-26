# FinFlow Console

本地管理员控制台。登录、用户、卡片、项目登记与数据同步都在本机完成，视觉语言与 iOS App 的 **Black Edition** 对齐：

- 冷白 / 曜石 / 银黑品牌色，电光蓝 · 冰川青作强调；
- 首页资产卡保持 **黑金**；
- 页面无 App 控制的绿色；
- 卡片使用 App 同一套卡面、银行标志、卡组织标志与 1.585:1 比例；
- 弹簧动效、呼吸加载、抽屉抽屉、分组分段控件与移动端一致。

## 启动

要求：**Node.js 22.5+**（开发与验证环境为 Node 26.5；使用内置 `node:sqlite`，不需要 `npm install` 任何第三方包）。

```powershell
cd D:\deepseek_desktop_project\FinFlow\admin
node src/server.js
```

打开：

```text
http://127.0.0.1:8788
```

首次打开是「创建管理员」页面。邮箱和密码（至少 10 位）只保存在本地 SQLite，密码以 scrypt 哈希存储。之后打开即为登录页面。

```powershell
# 可选：跑管理端测试（当前 9 项，含 OAuth 守卫、Supabase 同步、接口和静态资源）
cd admin
npm test
```

## 它现在能看到什么

| 页面 | 内容 |
| --- | --- |
| 总览 | 用户数、验证状态、账本同步状态、卡片/账户数、按币种汇总的已同步资产、最近用户、最近卡片 |
| 用户 | 全部 Supabase Auth 用户；搜索、按已验证/待验证/已同步筛选、排序、加载更多 |
| 用户详情 | 昵称、邮箱、资料字段、注册/最近登录/账本同步时间、该用户的卡片与账户 |
| 卡片 | 按用户分组的全部卡片/账户，卡面样式与 App 一致 |
| 项目 | 项目登记表；FinFlow 已接入 Supabase Auth；其它项目可先登记，显示「待接入」 |

卡片展示的字段：发卡行/账户名、卡类型、币种、余额、仅后四位、卡组织、卡面主题。**不会**出现完整卡号、CVV、PIN、证件或附件。

## 数据流

```
iOS App (SwiftData 本地账本)
   │  登录 Supabase 账号后，把账户/卡片的汇总写入
   │  auth.users.user_metadata.finflow_ledger
   │  （只含余额、类型、发卡行、后四位、主题等；不含流水/附件）
   ▼
Supabase Auth  ──  admin 服务用 Secret key 读取 /auth/v1/admin/users ──▶  admin SQLite 缓存
                                                                         │
                                                                         ▼
                                                              http://127.0.0.1:8788
```

- 用户列表来自 **Supabase Auth Admin API**，因此能看到所有注册用户。
- 卡片列表来自用户 `user_metadata.finflow_ledger`，由 iOS 同步逻辑上传。
- 管理端本地 SQLite（`admin/data/admin.db`）是缓存；默认每 60 秒同步一次，也可点击侧边栏或页面右上角的刷新/同步按钮。
- 修改用户资料后，GoTrue 会合并 `user_metadata`；已验证 profile 更新和 ledger 更新不会互相覆盖。

## 配置

复制 `.env.example` 为 `.env`，填好：

| 变量 | 说明 |
| --- | --- |
| `HOST` / `PORT` | 默认 `127.0.0.1:8788` |
| `ADMIN_DATA_DIR` | SQLite 与测试文件目录，默认 `./data` |
| `SUPABASE_URL` | 项目 URL |
| `SUPABASE_SECRET_KEY` | Supabase Secret key（`sb_secret_...` 或 legacy `service_role`） |
| `SUPABASE_SYNC_INTERVAL_MS` | 自动同步间隔，默认 `60000`；`0` 表示不启动定时器 |
| `ADMIN_COOKIE_SECURE` | 本地 HTTP 为 `0`；走 HTTPS 隧道时改为 `1` |

> **Secret key 只在服务端使用。** 它绝不会被送到浏览器，也没有写在 `public/` 里。`.env`、`admin/data/` 已被 `.gitignore` 忽略；不要把它们提交到 GitHub，也不要写进 iOS 包。

当前工作区的 `admin/.env` 已经填好用户提供的 Supabase 项目与 Secret key，仅用于本机运行。换机器或换项目时请重新生成 `.env`。

## 安全模型

- 管理端登录与 Supabase 登录**分离**：管理员账号只存在本地。
- 密码：scrypt（随机盐），非明文；登录失败按 IP+邮箱限速。
- 会话：256 bit 随机 token 的 SHA-256 哈希存库；HttpOnly、`SameSite=Strict` 的 Cookie，12 小时过期。
- 所有管理写操作要求 `X-FinFlow-Admin: 1` 并校验同源 Origin；跨站表单无法直接触发。
- 读取 Supabase 使用服务端 Secret key；浏览器只和本机 API 通信。
- 本地 HTTP 仅供 `127.0.0.1` 使用；部署到局域网/公网时请通过 HTTPS 反代并设置 `ADMIN_COOKIE_SECURE=1`，同时加大密码强度。
- 管理端是只读的用户/卡片视图；本版本没有删除、封禁、改余额等危险操作。

## 项目扩展（后续所有项目的管理）

数据库里已经有 `projects` 表和按项目隔离的用户/卡片缓存：

- 当前 `finflow` 项目的 `source_type = 'supabase'`。
- 新增项目默认 `source_type = 'pending'`，可以登记名称、描述、强调色；用户/卡片为 0，总览显示「待接入」。
- 所有管理 API 都通过 `?project=<slug>` 作用域查询，前端侧边栏/移动端顶部都有项目切换器。
- 后续接入其它项目时，新增一个数据源连接器，把该项目的用户/卡片归一化后写入同一套 `app_users` / `accounts` 表即可；不改变控制台页面与登录体系。

当前只有 FinFlow 的连接器。把其它项目真正接入数据还需要为它们分别实现连接器，登记项目本身不等于已经拉取到该项目的用户。

## 管理端与移动端的一致性

- 色板来自 `FinFlowTheme.swift` 的冷白/曜石/蓝青/黑金 token；CSS 变量在 `public/app.css` 顶部。
- 字体采用系统字体栈（SF Pro / Segoe UI Variable），不引入 Inter 或 Google Fonts。
- 卡面复用 `CardThemes`、`BankLogos`、`NetworkLogos` 资产，由 `admin/scripts/extract_issuers.mjs` 从 iOS 的 `CardIssuerRegistry.swift` 生成 `src/data/issuers.json`。
- 银行 Logo 的官方标准色、卡组织官方标志属于第三方商标，保留品牌色；卡面文字/金额使用卡片主题的对比色。
- 动效：黑金资产卡数字滚动、页面入场、卡片 stagger、侧滑用户抽屉、弹簧按压；`prefers-reduced-motion` 下自动关闭。

## 已知边界

- 卡片数据是 App 的**汇总快照**，不是完整流水。管理端当前不展示交易、预算、目标或附件；这是 `user_metadata` 方案刻意控制的元数据大小和隐私边界。
- 自定义卡面图片（`cardArtworkData`）没有上传；管理端会回退到 `graphite-facets` 主题。App 内置主题会按原样显示。
- 卡片只在用户使用包含本次同步逻辑的 iOS 构建登录并打开 App 后出现；仅注册但尚未进入 App 的用户会显示 0 张卡片。
- 本版本没有刷新 Token 列表、封禁用户、编辑用户资料等管理动作。
- 管理端是单进程本地服务；SQLite 文件不做多机共享。多管理员/远程访问需要额外的部署与权限设计。
- 未来若需要真正的业务表（流水/预算/多项目管理），建议增加 SQL migration + RLS，而不是把更多数据塞进 `user_metadata`。管理端已按项目隔离，后续可替换数据源连接器。

## Supabase 验证码邮件（目前注册仍失败的原因）

iOS App 走 Supabase Auth 邮箱 OTP；当前项目 `/auth/v1/otp` 返回 200，但发出的邮件正文为空（`mail_size: 0`）。更关键的是，当前 **FinFlow-Dev 项目是 FREE 套餐**，Dashboard 的 Email Templates 页面顶部明确显示：

> Set up custom SMTP to edit templates
> Emails will be sent using the default templates. Set up custom SMTP to edit their subject and body.

实际在浏览器里操作时，Subject / Body 字段是只读的，Source 切换和保存都被禁用。Supabase 自 2026-06-03 起对新的免费项目限制模板编辑（免费项目只有配置自定义 SMTP 才能改；已有项目、Pro 及以上不受影响）。默认模板是 **confirmation link**，不是 `{{ .Token }}`，所以即使能送达，App 的六位 OTP 输入框也拿不到验证码。**必须先配置自定义 SMTP（免费套餐可用）或升级 Pro，才能保存 OTP 模板。** Secret key 和管理端都不能绕过这个套餐级限制。

### 配置 SMTP 后要写的模板

模板源文件在 [`email-templates/otp.html`](email-templates/otp.html)，Subject 用：

```text
FinFlow 验证码 · Verification code
```

配置入口：

1. Supabase Dashboard → Authentication → Emails → **SMTP Settings**。
2. 打开 **Enable custom SMTP**，填写服务商的 host、port、username、password、sender name、sender email（例如 Resend / Postmark / SendGrid / 自有 SMTP；Gmail/QQ 等需用应用专用密码）。保存并等待 SMTP 状态生效。
3. 回到 **Templates** → **Confirm signup**：填写上面的 Subject，Body 粘贴 `email-templates/otp.html`。
4. **Magic link or OTP**：同样填写 Subject 和 Body。
5. 分别保存。新用户注册走 **Confirm signup**，已有用户登录走 **Magic link or OTP**；App 需要 `{{ .Token }}` 六位码，不是 confirmation URL。

> 没有 SMTP 凭据时，不能在当前 FREE 项目上写模板。截至 2026-12-26 本次操作，邮件模板仍保持默认，未保存任何修改。

修复后，用户注册会同时出现在本控制台；等 iOS 端同步一次，卡片也会出现。

## 文件

```
admin/
├─ src/
│  ├─ server.js       启动
│  ├─ app.js          HTTP 路由、静态服务、CSP、会话/CSRF 守卫
│  ├─ db.js           SQLite schema、项目、用户、账户、会话
│  ├─ auth.js         scrypt、Cookie 会话、登录限速
│  ├─ supabase.js     Admin users 拉取、ledger 归一化、同步
│  ├─ sync.js         同步调度与状态
│  ├─ issuers.js      发卡行/主题/类型解析
│  ├─ decimal.js      精确十进制汇总
│  ├─ config.js       .env 与配置
│  └─ data/issuers.json
├─ public/            无依赖 SPA、CSS、本地图标/卡面/银行/卡组织资产
├─ email-templates/   待自定义 SMTP 解锁后使用的 OTP 邮件模板
├─ test/admin.test.js
└─ scripts/extract_issuers.mjs
```

管理端不改变 iOS 包大小；它与 App 共享 Supabase 项目，但运行在本地电脑上。
