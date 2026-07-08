# OCI-START Mac 开发任务清单

> 每次开始新对话时，先读此文件了解进度，再继续开发。
> 实现的页面风格和样式可以参考claude/codex的mac桌面版
> 对应关系：web `templates/*.ftl` ↔ mac `OciStart/Views/*.swift`

---

## 整体架构说明

| web 层 | mac 层 | 说明 |
|--------|--------|------|
| `layout.ftl` / `index.ftl` | `MainView.swift` | 侧边栏 + 内容区 + Toolbar |
| `common/header.ftl` | `MainView.swift` toolbar + `NotificationsPanel.swift` | 顶部导航栏 → macOS Toolbar |
| `common/sidebar.ftl` | `MainView.swift` sidebarView | 侧边栏（含搜索过滤） |
| `common/pagination.ftl` | `PaginationView.swift` | 可复用分页组件 |
| `common/version_info.ftl` | `AboutView.swift` | 关于页（版本、链接、捐助） |
| `ContentView.swift` | `ContentView.swift` | 启动/鉴权路由 |

---

## ✅ 已完成页面

### 基础框架
- [x] **LoginView** (`login_user.ftl`) — 双栏布局，Hero 角色动画，登录/注册 Tab，验证码/MFA，OAuth，忘记密码 3 步弹窗
- [x] **MainView** (`layout.ftl`) — 侧边栏分组+搜索，Toolbar（通知铃铛+用户菜单+版本更新提示），Toast，Error Alert
- [x] **ContentView** — 启动态（加载中/失败/就绪）→ 登录/主界面路由

### common 公共组件
- [x] **NotificationsPanel** (`common/header.ftl` 消息部分) — 分页通知列表，未读圆点，全部已读，详情弹窗
- [x] **PaginationView** (`common/pagination.ftl`) — 上/下页，页码省略，页面大小选择，总条数显示
- [x] **AboutView** (`common/version_info.ftl`) — 版本徽章（当前/最新），GitHub/Telegram/更新日志链接，捐助区

### 服务管理（原生实现）
- [x] **DashboardView** (`dashboard.ftl`) — 统计卡片（实例数/租户数/开机次数/成功率）
- [x] **InstancesView** (`oci_machine_list.ftl`) — 实例列表，启动/停止/终止/换IP操作，状态徽章
- [x] **InstanceDetailView** (`oci_instance_detail.ftl`) — 实例详情面板，SSH 终端入口
- [x] **TenantListView** (`tenant_list.ftl`) — 租户列表，添加/删除，分页
- [x] **AddTenantView** — 添加租户表单
- [x] **ArmRecordsView** (`arm_records.ftl`) — 统计卡片（总/放货/今日新增）、全部 ARM & 我的区域切换、大洲/状态/关键字筛选、完整表格（状态/区域码/名称/架构/放货时间/开机数/最后放货）、分页
- [x] **ObjectStorageView** (`oci_object_storage.ftl`) — Bucket 列表，对象列表，上传/下载/删除

### VPS 管理（原生实现）
- [x] **VpsMonitorView** (`vps_list.ftl`) — VPS 在线状态，延迟，Ping 开关

### 工具（原生实现）
- [x] **MemoView** (`memo.ftl`) — 便签 CRUD，Markdown 预览
- [x] **NotificationSettingsView** (`notification_settings.ftl`) — Telegram/钉钉/Bark 通知配置
- [x] **ApiTokenView** (`api_token_config.ftl`) — API Token 生成（名称/有效期/描述）/状态查看（过期时间/剩余天数）/撤销/Swagger 文档链接
- [x] **SettingsView** (`system_settings.ftl`) — 修改密码，系统设置
- [x] **MfaBackupView** (`mfa.ftl`) — MFA 备份码管理

### 服务 + 基础设施
- [x] **AuthService** — RSA 加密登录
- [x] **NetworkService** — 完整 HTTP 客户端（登录、实例、租户、存储、Memo、通知、版本检查等）
- [x] **BackendManager** — 内嵌 Spring Boot 后端启动管理
- [x] **AppState** — 全局状态（登录、实例、租户、通知数、版本更新）
- [x] **RSAHelper** — RSA 加密工具
- [x] **Compat** — macOS 11 兼容层（Color(hex:)、URLSession async）

---

## 🔲 待完成页面（原生实现）

### 优先级 高
- [x] **SpeedTestView** (`speed_test.ftl`) — 节点网格，测速/延迟展示，Top5 排名，客户端 IP，骨架屏
- [ ] **SshTerminalView** (`ssh_terminal.ftl`) — 目前是 8 行存根，当前用 EmbeddedPage 代替。需实现：原生 SSH 终端（基于 libssh2 或 WebView 内嵌）

### 优先级 中
- [ ] **OciCostView** (`oci_cost.ftl`) — 费用分析，目前用 EmbeddedPage，可原生化
- [ ] **OciMonitorView** (`oci_monitor.ftl`) — 流量监控图表，目前用 EmbeddedPage
- [ ] **RegionSubView** (`region_sub.ftl`) — 区域订阅管理
- [ ] **TenantRegionListView** (`tenant_region_list.ftl`) — 租户区域列表

### 优先级 低（EmbeddedPage 已可用，原生化收益低）
- [x] `add_boot.ftl` → **AddBootView** (原生实现：租户/区域/快速/自定义模式/镜像/部署参数)
- [x] `ai_model_config.ftl` → **AiModelConfigView** (原生实现：双面板，租户选择，模型添加，启用/禁用，批量操作)
- [x] `cf_manage.ftl` → **CfManageView** (原生实现：域名选择/搜索、DNS 记录表格、添加/编辑/删除记录、同步、分页、API 配置弹窗)
- [x] `chat.ftl` → **AiChatView** (原生实现：WebSocket 流式对话，租户/模型选择，Markdown 代码块，打字动画)
- [ ] `domain_settings.ftl` → EmbeddedPage `/system/domainSettings` ✓可用
- [ ] `eo_manage.ftl` → EmbeddedPage `/dns/edgeone` ✓可用
- [ ] `full_machine_list.ftl` → EmbeddedPage `/tenants/bootList` ✓可用
- [ ] `ip_settings.ftl` → EmbeddedPage `/system/ipSettings` ✓可用
- [ ] `migration.ftl` → EmbeddedPage `/migration/migPage` ✓可用
- [ ] `nginx_config.ftl` → EmbeddedPage `/nginx/management` ✓可用
- [ ] `oci_ins_network.ftl` → EmbeddedPage ✓可用
- [ ] `oci_network_manage.ftl` → EmbeddedPage `/oci/vnic/manage` ✓可用
- [ ] `open_boot_log.ftl` → EmbeddedPage `/system/openLogs` ✓可用
- [ ] `sys_help.ftl` → EmbeddedPage `/oci/sysHelp` ✓可用
- [ ] `sys_log.ftl` → EmbeddedPage `/main?path=/system/logs` ✓可用
- [ ] `vpn_proxy.ftl` → EmbeddedPage `/vpnProxy/page` ✓可用

---

## 🔧 已知 TODO / 可改进项

- [ ] `SpeedTestView` 和 `SshTerminalView` 目前是空存根（8 行），需要正式实现
- [ ] `PaginationView` 已实现但尚未接入 `InstancesView` / `TenantListView`（两者目前用本地 `.indices` 切片或全量加载）
- [ ] `NotificationsPanel` 中通知 API 端点（`/api/message/list`）为推测值，需按实际后端接口调整
- [ ] `getCurrentUser` API 端点（`/api/user/info`）为推测值，需确认
- [ ] 深色/浅色主题目前跟随系统，暂无手动切换开关（web 有 cycleTheme）
- [ ] 语言切换（web 有中文/繁中/English）Mac 端暂未实现

---

## 📁 关键文件索引

```
OciStart/
├── OciStartApp.swift          # 入口，window minSize 960×580
├── AppState.swift             # 全局状态，@MainActor ObservableObject
├── Models.swift               # 所有数据模型
├── Services/
│   ├── NetworkService.swift   # HTTP 客户端（所有 API）
│   ├── AuthService.swift      # 登录（RSA 加密）
│   ├── BackendManager.swift   # 内嵌后端启动
│   ├── RSAHelper.swift        # RSA 工具
│   └── Compat.swift           # macOS 11 兼容（Color hex、URLSession）
└── Views/
    ├── ContentView.swift      # 启动路由
    ├── LoginView.swift        # 登录页（完整）
    ├── MainView.swift         # 主框架（侧边栏+Toolbar）
    ├── NotificationsPanel.swift
    ├── PaginationView.swift
    ├── AboutView.swift
    ├── DashboardView.swift
    ├── InstancesView.swift
    ├── InstanceDetailView.swift
    ├── TenantListView.swift
    ├── AddBootView.swift
    ├── AddTenantView.swift
    ├── ArmRecordsView.swift
    ├── ObjectStorageView.swift
    ├── VpsMonitorView.swift
    ├── MemoView.swift
    ├── NotificationSettingsView.swift
    ├── ApiTokenView.swift
    ├── SettingsView.swift
    ├── MfaBackupView.swift
    ├── AiChatView.swift       # AI 对话（WebSocket 流式 + Markdown 代码块）
    ├── CfManageView.swift     # Cloudflare DNS 管理（含 AddCfRecordSheet / EditCfRecordSheet / CfConfigSheet）
    ├── SpeedTestView.swift    # ⚠️ 存根，待实现
    ├── SshTerminalView.swift  # ⚠️ 存根，待实现
    └── OciWebView.swift       # EmbeddedPage WKWebView 封装
```

---

## 📝 开发约定

- 部署目标：**macOS 11.0**，Swift 5.9
- 颜色全部用 `Color(hex:)`（定义在 Compat.swift）
- 暗色/亮色用 `@Environment(\.colorScheme)` 动态适配
- 网络请求全部走 `appState.network`（NetworkService 实例）
- 异步操作用 `Task { await ... }` + `@MainActor`
- ViewBuilder 子视图超过 10 个时必须用 `Group {}` 或拆为 `@ViewBuilder` 计算属性
- 不加注释，除非逻辑非显而易见

---

## 🚫 macOS 11 兼容红线（写代码前必读）

以下 API 在 macOS 11 上**不存在，禁止直接使用**，违反会导致编译失败或运行崩溃：

| 禁用 API | 最低系统 | macOS 11 替代方案 |
|----------|---------|------------------|
| `.ultraThinMaterial` / `Material` 系列 | 12.0 | `NSViewRepresentable` 桥接 `NSVisualEffectView` |
| `NavigationSplitView` | 13.0 | `NavigationView` + `.navigationViewStyle(.columns)` |
| `Table` | 12.0 | `LazyVStack` + 自定义表头行 |
| `.searchable` | 12.0 | 侧边栏自定义 `TextField` 搜索框（MainView 已有实现） |
| `.badge` | 12.0 | 自定义 `Text` + `Capsule` 背景 |
| `.task {}` 修饰符 | 12.0 | `.onAppear { Task { ... } }` |
| `AsyncImage` | 12.0 | 自定义 `URLSession` 加载 + `NSImage` |
| `.overlay(alignment:)` / `.background(alignment:)` 新签名 | 12.0 | 旧签名 `.overlay(view, alignment:)` |
| `.tint()` | 12.0 | `.accentColor()` |
| `FocusState` | 12.0 | `NSViewRepresentable` 桥接或省略焦点控制 |
| `TimelineView` / `Canvas` | 12.0 | `Timer` + 状态刷新 |
| `ProposedViewSize` / `Layout` 协议 | 13.0 | `GeometryReader` |

- 确需高版本 API 时用 `if #available(macOS 12.0, *)` 包裹并提供 macOS 11 降级分支，**降级分支必须功能完整**，不允许空实现
- `URLSession` async 封装、`Color(hex:)` 已在 `Compat.swift`，新兼容工具统一加到该文件
- 新增任何 View 后自检一遍上表，这是历史上最常见的翻车点

---

## 🎨 视觉设计规范

目标质感：像 Apple 自家应用（音乐/备忘录）——原生、克制、精致，不要 Web 风格。

- **布局**：左侧毛玻璃侧边栏（`NSVisualEffectView`, material `.sidebar`）+ 右侧内容区；内容区留白充足，卡片圆角 10，内边距 16
- **颜色**：语义化优先（`Color.primary` / `.secondary` / `NSColor.controlBackgroundColor`）；品牌色/状态色走 `Color(hex:)` 并在 light/dark 下分别取值，禁止单一硬编码色值两种模式混用
- **状态色约定**：绿 = 运行中/成功，灰 = 已停止，橙 = 处理中/警告，红 = 失败/终止；实例状态统一用「彩色圆点 + 文字」徽章
- **字体层级**：页面标题 `.title2.bold()`，区块标题 `.headline`，正文 `.body`，辅助信息 `.footnote` + `.secondary`；同一页面不超过 4 级字号
- **图标**：一律 SF Symbols，同一页面保持同一 weight（默认 `.regular`，强调处 `.medium`）
- **空状态**：列表为空时显示居中 SF Symbol + 一句说明 + 主操作按钮，不允许留白页

---

## ✨ 交互与动画规范（丝滑感的关键）

- **统一动画曲线**：状态切换一律 `withAnimation(.spring(response: 0.35, dampingFraction: 0.85))`，禁止混用随意的 `.easeInOut` 时长
- **hover 反馈**：列表行/可点卡片 `onHover` 时背景轻微高亮，过渡 `0.15s`；按钮按压 scale 到 `0.97` 回弹
- **视图出现/消失**：用 `.transition(.opacity.combined(with: .move(edge:)))` 或 `.scale`，避免生硬突变
- **加载态**：列表加载显示骨架屏（灰色圆角占位块 + 呼吸动画），数据到达后渐显；禁止空白闪烁
- **进行中状态**：实例启动/停止过程中徽章用颜色渐变 + 旋转图标表现，不允许状态直接跳变
- **日志/长列表**：`LazyVStack` 保证滚动流畅；日志区新条目淡入并自动滚到底部（ScrollViewReader）
- **错误提示**：非阻塞操作错误用顶部横幅/Toast（MainView 已有 Toast），只有破坏性确认（终止实例等）才用 Alert
- **轮询节能**：页面不可见（`onDisappear`）时暂停轮询，回到前台恢复
- **窗口**：记忆尺寸位置，minSize 960×580，缩放时布局自适应不跳动

---

## 🤖 新对话开发流程（给 AI 的指令）

1. 读完本文件，确认当前进度与「待完成页面」优先级
2. 动手前先看 `Models.swift`、`NetworkService.swift`、`AppState.swift` 了解现有数据流，复用已有模型和请求方法，不要重复造
3. 实现页面时对照 web 端对应 `.ftl` 模板的功能点，保证功能对齐，但视觉按上方规范做原生化，不照搬 Web 样式
4. 每个新 View 完成后自检：macOS 11 红线 → 深浅色适配 → 空状态 → 加载骨架 → 错误处理 → hover/动画
5. 完成后更新本文件：勾选任务、补充新增文件到「关键文件索引」、记录新发现的 TODO