import SwiftUI

// MARK: - Nav

enum Nav: String, Hashable {
    case dashboard       = "仪表板"
    case armRecords      = "ARM 区域"
    case tenants         = "租户管理"
    case instances       = "OCI 实例"
    case fullBootList    = "一键开机"
    case objectStorage   = "对象存储"
    case aiModels        = "AI 模型"
    case speedTest       = "延迟测试"
    case bootLog         = "开机日志"
    case otherInstances  = "其他云实例"
    case ociCost         = "费用分析"
    case ociMonitor      = "流量监控"
    case addBoot         = "添加开机"
    case gcpAddBoot      = "GCP 开机"
    case fullMachineList = "全部机器"
    case speedAdd        = "测速配置"
    case vpsMonitor      = "资源监控"
    case domainSettings  = "域名配置"
    case cloudflare      = "Cloudflare"
    case edgeone         = "EdgeOne"
    case nginxConfig     = "Nginx 配置"
    case aiChat          = "AI 对话"
    case memo            = "便签"
    case sshTerminal     = "SSH 终端"
    case mfaBackup       = "MFA 备份"
    case email           = "邮件管理"
    case ipSettings      = "IP 设置"
    case sysLog          = "系统日志"
    case vpnProxy        = "VPN 代理"
    case notifications   = "通知设置"
    case migration       = "数据迁移"
    case apiToken        = "API Token"
    case settings        = "系统设置"
    case tenantRegionList = "租户区域"
    case regionSub       = "区域订阅"
    case networkManage   = "网络管理"
    case sysHelp         = "系统救援"
    case metrics         = "监控管理"
    // Azure
    case azureVms        = "Azure VM"
    case azureResources  = "Azure 资源"
    case azureStorage    = "Azure 存储"
    case azureNetworks   = "Azure 网络"
    // AWS
    case awsEc2          = "AWS EC2"
    case awsS3           = "AWS S3"
    case awsLambda       = "AWS Lambda"
    case awsRds          = "AWS RDS"

    var icon: String {
        switch self {
        case .dashboard:        return "chart.pie.fill"
        case .armRecords:       return "map"
        case .tenants:          return "person.2.fill"
        case .instances:        return "server.rack"
        case .fullBootList:     return "play.circle.fill"
        case .objectStorage:    return "externaldrive.fill"
        case .aiModels:         return "brain"
        case .speedTest:        return "speedometer"
        case .bootLog:          return "doc.text.magnifyingglass"
        case .otherInstances:   return "cloud"
        case .ociCost:          return "dollarsign.circle"
        case .ociMonitor:       return "chart.line.uptrend.xyaxis"
        case .addBoot:          return "plus.circle.fill"
        case .gcpAddBoot:       return "g.circle"
        case .fullMachineList:  return "list.bullet.rectangle"
        case .speedAdd:         return "gauge.badge.plus"
        case .vpsMonitor:       return "display.2"
        case .domainSettings:   return "globe"
        case .cloudflare:       return "shield.checkerboard"
        case .edgeone:          return "network"
        case .nginxConfig:      return "server.rack"
        case .aiChat:           return "bubble.left.and.bubble.right.fill"
        case .memo:             return "note.text"
        case .sshTerminal:      return "terminal.fill"
        case .mfaBackup:        return "lock.shield.fill"
        case .email:            return "envelope.fill"
        case .ipSettings:       return "network.badge.shield.half.filled"
        case .sysLog:           return "doc.text"
        case .vpnProxy:         return "arrow.triangle.branch"
        case .notifications:    return "bell.fill"
        case .migration:        return "arrow.left.arrow.right"
        case .apiToken:         return "key.fill"
        case .settings:         return "gear"
        case .tenantRegionList: return "mappin.and.ellipse"
        case .regionSub:        return "map.fill"
        case .networkManage:    return "point.3.connected.trianglepath.dotted"
        case .sysHelp:          return "lifepreserver.fill"
        case .metrics:          return "chart.bar.xaxis"
        case .azureVms:         return "desktopcomputer"
        case .azureResources:   return "square.3.layers.3d"
        case .azureStorage:     return "externaldrive.fill.badge.plus"
        case .azureNetworks:    return "network"
        case .awsEc2:           return "server.rack"
        case .awsS3:            return "archivebox.fill"
        case .awsLambda:        return "function"
        case .awsRds:           return "cylinder.fill"
        }
    }
}

private struct NavSection {
    let title: String
    let icon:  String
    let items: [Nav]
}

// MARK: - MainView

struct MainView: View {
    @EnvironmentObject var appState: AppState

    @State private var selection: Nav? = .dashboard
    @State private var searchText = ""
    @State private var showNotifications = false
    @State private var showAbout = false
    @State private var expandedSections: Set<String> = []

    private var navSections: [NavSection] {
        let types = appState.activeCloudTypes
        var secs: [NavSection] = []

        if types.contains(1) {
            secs.append(NavSection(title: "服务管理", icon: "cloud.fill", items: [
                .dashboard, .armRecords, .tenants, .instances,
                .fullBootList, .addBoot, .speedAdd, .fullMachineList,
                .objectStorage, .aiModels, .speedTest, .bootLog,
                .ociCost, .ociMonitor,
            ]))
        }
        if types.contains(2) {
            secs.append(NavSection(title: "GCP 管理", icon: "g.circle.fill", items: [
                .tenants, .otherInstances, .gcpAddBoot,
            ]))
        }
        if types.contains(3) {
            secs.append(NavSection(title: "Azure 管理", icon: "a.circle.fill", items: [
                .azureVms, .azureResources, .azureStorage, .azureNetworks,
            ]))
        }
        if types.contains(4) {
            secs.append(NavSection(title: "AWS 管理", icon: "server.rack", items: [
                .awsEc2, .awsS3, .awsLambda, .awsRds,
            ]))
        }

        secs += [
            NavSection(title: "VPS 管理",  icon: "display.2",
                       items: [.vpsMonitor, .metrics]),
            NavSection(title: "代理管理",  icon: "globe",
                       items: [.domainSettings, .cloudflare, .edgeone, .nginxConfig, .vpnProxy]),
            NavSection(title: "AI 工具",   icon: "brain",
                       items: [.aiChat]),
            NavSection(title: "我的工具",  icon: "wrench.and.screwdriver.fill",
                       items: [.memo, .sshTerminal, .mfaBackup, .email, .migration]),
            NavSection(title: "系统管理",  icon: "gearshape.2.fill", items: [
                .ipSettings, .sysLog, .notifications, .apiToken, .settings,
                .tenantRegionList, .regionSub, .networkManage, .sysHelp,
            ]),
        ]
        return secs
    }

    private var filteredSections: [NavSection] {
        guard !searchText.isEmpty else { return navSections }
        return navSections.compactMap { sec in
            let hits = sec.items.filter { $0.rawValue.localizedCaseInsensitiveContains(searchText) }
            return hits.isEmpty ? nil : NavSection(title: sec.title, icon: sec.icon, items: hits)
        }
    }

    var body: some View {
        NavigationView {
            sidebarView
            detailView(for: selection ?? .dashboard)
        }
        .frame(minWidth: 1020, minHeight: 620)
        .toolbar { toolbarContent }
        .sheet(isPresented: $showAbout) {
            AboutView().environmentObject(appState)
        }
        .overlay(toastOverlay, alignment: .bottom)
        .alert(isPresented: Binding(
            get: { appState.errorMessage != nil },
            set: { if !$0 { appState.errorMessage = nil } }
        )) {
            Alert(
                title: Text("错误"),
                message: Text(appState.errorMessage ?? ""),
                dismissButton: .default(Text("确定")) { appState.errorMessage = nil }
            )
        }
        .onAppear {
            if let first = navSections.first {
                expandedSections = [first.title]
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if appState.hasUpdate {
                Button(action: {
                    if let url = URL(string: "https://github.com/doubleDimple/oci-start/releases") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.circle.fill").foregroundColor(.orange)
                        Text("有新版本").font(.system(size: 11, weight: .semibold)).foregroundColor(.orange)
                        if let v = appState.latestVersion {
                            Text(v).font(.system(size: 11)).foregroundColor(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }

        ToolbarItem(placement: .primaryAction) {
            Button(action: { showNotifications.toggle() }) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell").font(.system(size: 15))
                    if appState.unreadNotifCount > 0 {
                        Text(appState.unreadNotifCount > 99 ? "99+" : "\(appState.unreadNotifCount)")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 3).padding(.vertical, 1)
                            .background(Color.red)
                            .clipShape(Capsule())
                            .offset(x: 8, y: -6)
                    }
                }
            }
            .popover(isPresented: $showNotifications, arrowEdge: .top) {
                NotificationsPanel(isPresented: $showNotifications).environmentObject(appState)
            }
        }

        ToolbarItem(placement: .primaryAction) {
            Menu {
                if !appState.currentUsername.isEmpty {
                    Text(appState.currentUsername).font(.headline)
                }
                Divider()
                Button(action: { showAbout = true }) {
                    Label("关于 OCI-START", systemImage: "info.circle")
                }
                Divider()
                Button(action: { Task { await appState.logout() } }) {
                    Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "person.circle.fill").font(.system(size: 16))
                    if !appState.currentUsername.isEmpty {
                        Text(appState.currentUsername)
                            .font(.system(size: 12, weight: .medium)).lineLimit(1)
                    }
                }
            }
        }
    }

    // MARK: - Sidebar

    private var sidebarView: some View {
        ZStack {
            SidebarEffectView()
            VStack(spacing: 0) {
                appBrand
                searchField
                Divider().opacity(0.5)
                menuList
                Divider().opacity(0.5)
                serverFooter
            }
        }
        .frame(minWidth: 190, maxWidth: 230)
    }

    private var appBrand: some View {
        HStack(spacing: 8) {
            Image(systemName: "cloud.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.accentColor)
            Text("OCI Start")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            TextField("搜索菜单…", text: $searchText)
                .font(.system(size: 13))
                .textFieldStyle(.plain)
            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var menuList: some View {
        if filteredSections.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 28))
                    .foregroundColor(.secondary)
                Text("无匹配菜单")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(filteredSections, id: \.title) { sec in
                        sectionBlock(sec)
                    }
                }
                .padding(.bottom, 10)
            }
        }
    }

    @ViewBuilder
    private func sectionBlock(_ sec: NavSection) -> some View {
        let searching = !searchText.isEmpty
        let isExpanded = searching || expandedSections.contains(sec.title)

        SidebarSectionHeader(
            title: sec.title,
            icon: sec.icon,
            isExpanded: isExpanded,
            searchActive: searching,
            onToggle: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    if expandedSections.contains(sec.title) {
                        expandedSections.remove(sec.title)
                    } else {
                        expandedSections.insert(sec.title)
                    }
                }
            }
        )

        if isExpanded {
            ForEach(sec.items, id: \.self) { item in
                SidebarNavRow(
                    item: item,
                    isSelected: selection == item,
                    onTap: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            selection = item
                        }
                    }
                )
            }
        }
    }

    private var serverFooter: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.green)
                .frame(width: 6, height: 6)
            Text(appState.serverURL)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Detail routing

    @ViewBuilder
    private func detailView(for nav: Nav) -> some View {
        switch nav {
        case .dashboard:        DashboardView()
        case .armRecords:       ArmRecordsView()
        case .tenants:          TenantListView()
        case .instances:        InstancesView()
        case .objectStorage:    ObjectStorageView()
        case .vpsMonitor:       VpsMonitorView()
        case .memo:             MemoView()
        case .notifications:    NotificationSettingsView()
        case .apiToken:         ApiTokenView()
        case .settings:         SettingsView()
        case .mfaBackup:        MfaBackupView()
        case .addBoot:          AddBootView()
        case .fullBootList:     EmbeddedPage(title: "一键开机",      path: "/boot/fullBootList")
        case .gcpAddBoot:       EmbeddedPage(title: "GCP 开机",     path: "/tenants/gcpBootPage")
        case .fullMachineList:  EmbeddedPage(title: "全部机器",      path: "/tenants/bootList")
        case .speedAdd:         EmbeddedPage(title: "测速配置",      path: "/tenants/addSpeed")
        case .aiModels:         AiModelConfigView()
        case .speedTest:        EmbeddedPage(title: "延迟测试",      path: "/delayTest")
        case .bootLog:          EmbeddedPage(title: "开机日志",      path: "/system/openLogs")
        case .otherInstances:   EmbeddedPage(title: "其他云实例",    path: "/other/instances/list")
        case .ociCost:          EmbeddedPage(title: "费用分析",      path: "/cost/costPage")
        case .ociMonitor:       EmbeddedPage(title: "流量监控",      path: "/monitor/homePage")
        case .domainSettings:   EmbeddedPage(title: "域名配置",      path: "/system/domainSettings")
        case .cloudflare:       EmbeddedPage(title: "Cloudflare DNS", path: "/dns/cloudflare")
        case .edgeone:          EmbeddedPage(title: "EdgeOne DNS",   path: "/dns/edgeone")
        case .nginxConfig:      EmbeddedPage(title: "Nginx 配置",    path: "/nginx/management")
        case .aiChat:           EmbeddedPage(title: "AI 对话",       path: "/ai/chat")
        case .sshTerminal:      EmbeddedPage(title: "SSH 终端",      path: "/ssh/terminal")
        case .email:            EmbeddedPage(title: "邮件管理",      path: "/email/management")
        case .ipSettings:       EmbeddedPage(title: "IP 设置",       path: "/system/ipSettings")
        case .sysLog:           EmbeddedPage(title: "系统日志",      path: "/main?path=/system/logs&active=api-logs")
        case .vpnProxy:         EmbeddedPage(title: "VPN 代理",      path: "/vpnProxy/page")
        case .migration:        EmbeddedPage(title: "数据迁移",      path: "/migration/migPage")
        case .tenantRegionList: EmbeddedPage(title: "租户区域",      path: "/tenants/regionList")
        case .regionSub:        EmbeddedPage(title: "区域订阅",      path: "/tenants/regionSubList")
        case .networkManage:    EmbeddedPage(title: "网络管理",      path: "/oci/vnic/manage")
        case .sysHelp:          EmbeddedPage(title: "系统救援",      path: "/oci/sysHelp")
        case .metrics:          EmbeddedPage(title: "监控管理",      path: "/oci/metricsPage")
        case .azureVms:         EmbeddedPage(title: "Azure VM",      path: "/azure/vms")
        case .azureResources:   EmbeddedPage(title: "Azure 资源",    path: "/azure/resources")
        case .azureStorage:     EmbeddedPage(title: "Azure 存储",    path: "/azure/storage")
        case .azureNetworks:    EmbeddedPage(title: "Azure 网络",    path: "/azure/networks")
        case .awsEc2:           EmbeddedPage(title: "AWS EC2",       path: "/aws/ec2")
        case .awsS3:            EmbeddedPage(title: "AWS S3",        path: "/aws/s3")
        case .awsLambda:        EmbeddedPage(title: "AWS Lambda",    path: "/aws/lambda")
        case .awsRds:           EmbeddedPage(title: "AWS RDS",       path: "/aws/rds")
        }
    }

    // MARK: - Toast

    private var toastOverlay: some View {
        Group {
            if let msg = appState.toastMessage {
                ToastView(message: msg)
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(.spring(), value: appState.toastMessage)
            }
        }
    }
}

// MARK: - Sidebar Components

private struct SidebarEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .sidebar
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct SidebarSectionHeader: View {
    let title: String
    let icon: String
    let isExpanded: Bool
    let searchActive: Bool
    let onToggle: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: { if !searchActive { onToggle() } }) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 13, alignment: .center)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Spacer()
                if !searchActive {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Color.secondary.opacity(0.6))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: isExpanded)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(
                hovered && !searchActive
                    ? Color.primary.opacity(0.04)
                    : Color.clear
            )
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.linear(duration: 0.12)) { hovered = h } }
        .padding(.top, 10)
    }
}

private struct SidebarNavRow: View {
    let item: Nav
    let isSelected: Bool
    let onTap: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 9) {
                Image(systemName: item.icon)
                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .frame(width: 16, alignment: .center)
                Text(item.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? .accentColor : .primary)
                    .lineLimit(1)
                Spacer()
                if isSelected {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 5, height: 5)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(
                        isSelected
                            ? Color.accentColor.opacity(0.14)
                            : hovered ? Color.primary.opacity(0.07) : Color.clear
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.linear(duration: 0.12)) { hovered = h } }
        .padding(.horizontal, 8)
        .padding(.vertical, 1)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}

// MARK: - Toast

struct ToastView: View {
    let message: String
    var body: some View {
        Text(message)
            .font(.callout)
            .padding(.horizontal, 18).padding(.vertical, 9)
            .background(Color.accentColor)
            .foregroundColor(.white)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}
