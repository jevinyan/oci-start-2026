import SwiftUI

private enum BootMode { case quick, custom }

private struct BootTemplate: Identifiable {
    let id = UUID()
    let title: String
    let ocpu: Int
    let memory: Int
    let disk: Int
    let architecture: String
    let maxCount: Int
    let isPaid: Bool
}

private let quickTemplates: [BootTemplate] = [
    BootTemplate(title: "基础配置 (ARM)", ocpu: 1, memory: 6,  disk: 50,  architecture: "ARM", maxCount: 100, isPaid: false),
    BootTemplate(title: "基础配置 (AMD)", ocpu: 1, memory: 1,  disk: 50,  architecture: "AMD", maxCount: 100, isPaid: false),
]

private let customTemplates: [BootTemplate] = [
    BootTemplate(title: "ARM 基础免费",   ocpu: 1,  memory: 6,  disk: 50,  architecture: "ARM",           maxCount: 100, isPaid: false),
    BootTemplate(title: "ARM 标准免费",   ocpu: 2,  memory: 12, disk: 50,  architecture: "ARM",           maxCount: 100, isPaid: false),
    BootTemplate(title: "ARM 高配免费",   ocpu: 4,  memory: 24, disk: 50,  architecture: "ARM",           maxCount: 100, isPaid: false),
    BootTemplate(title: "ARM A2 付费",    ocpu: 4,  memory: 24, disk: 200, architecture: "ARM_PAID_A2",   maxCount: 100, isPaid: true),
    BootTemplate(title: "AMD 基础免费",   ocpu: 1,  memory: 1,  disk: 50,  architecture: "AMD",           maxCount: 100, isPaid: false),
    BootTemplate(title: "AMD E3 付费",    ocpu: 4,  memory: 24, disk: 50,  architecture: "AMD_PAID_E3",   maxCount: 100, isPaid: true),
    BootTemplate(title: "AMD E4 付费",    ocpu: 4,  memory: 24, disk: 50,  architecture: "AMD_PAID_E4",   maxCount: 100, isPaid: true),
    BootTemplate(title: "AMD E5 付费",    ocpu: 4,  memory: 24, disk: 50,  architecture: "AMD_PAID_E5",   maxCount: 100, isPaid: true),
]

private let intervalOptions = [10, 30, 60, 200, 500]

struct AddBootView: View {
    @EnvironmentObject var appState: AppState

    @State private var tenants: [Tenant] = []
    @State private var selectedTenant: Tenant?
    @State private var regions: [RegionItem] = []
    @State private var selectedRegion: RegionItem?

    @State private var mode: BootMode = .quick
    @State private var selectedTemplate: BootTemplate?

    @State private var osList: [String] = []
    @State private var versionMap: [String: [SystemImage]] = [:]
    @State private var selectedOS: String = ""
    @State private var selectedVersion: String = ""
    @State private var selectedImage: SystemImage?

    @State private var instanceCount: Int = 1
    @State private var loopInterval: Int = 60
    @State private var customInterval: String = ""
    @State private var dayGap: String = ""

    @State private var loadingTenants = true
    @State private var loadingRegions = false
    @State private var loadingImages = false
    @State private var submitting = false

    @State private var errorMsg: String?
    @State private var successMsg: String?

    private var effectiveInterval: Int {
        if let v = Int(customInterval), v > 0 { return v }
        return loopInterval
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                headerBar
                Divider()
                if loadingTenants {
                    skeletonView
                } else {
                    formContent
                }
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear { Task { await loadTenants() } }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("添加开机配置").font(.title2.bold())
                Text("选择租户和区域，配置开机参数").font(.footnote).foregroundColor(.secondary)
            }
            Spacer()
            if let msg = successMsg {
                Label(msg, systemImage: "checkmark.circle.fill")
                    .font(.callout).foregroundColor(.green)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
            if let err = errorMsg {
                Label(err, systemImage: "exclamationmark.circle.fill")
                    .font(.callout).foregroundColor(.red)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }

    // MARK: - Form

    private var formContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            tenantRegionSection
            modeTabSection
            if mode == .quick {
                quickSection
            } else {
                customSection
            }
            deployConfigSection
            actionSection
        }
        .padding(20)
    }

    // MARK: - Tenant + Region

    private var tenantRegionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("选择租户与区域", icon: "person.2.fill")

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("租户").font(.footnote).foregroundColor(.secondary)
                    Picker("", selection: $selectedTenant) {
                        Text("请选择租户…").tag(Optional<Tenant>(nil))
                        ForEach(tenants) { t in
                            Text(t.displayName).tag(Optional(t))
                        }
                    }
                    .frame(minWidth: 200)
                    .onChange(of: selectedTenant) { t in
                        guard let t = t else { regions = []; selectedRegion = nil; return }
                        Task { await loadRegions(tenantId: t.id) }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("区域").font(.footnote).foregroundColor(.secondary)
                    if loadingRegions {
                        ProgressView().frame(height: 22)
                    } else {
                        Picker("", selection: $selectedRegion) {
                            Text("请选择区域…").tag(Optional<RegionItem>(nil))
                            ForEach(regions) { r in
                                Text(r.displayName).tag(Optional(r))
                            }
                        }
                        .frame(minWidth: 200)
                        .disabled(regions.isEmpty)
                    }
                }

                Spacer()
            }
        }
        .cardStyle()
    }

    // MARK: - Mode tabs

    private var modeTabSection: some View {
        HStack(spacing: 0) {
            modeTab(label: "快速模式", icon: "bolt.fill", tab: .quick)
            modeTab(label: "自定义模式", icon: "slider.horizontal.3", tab: .custom)
        }
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(NSColor.separatorColor), lineWidth: 1))
    }

    private func modeTab(label: String, icon: String, tab: BootMode) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                mode = tab
                selectedTemplate = nil
                selectedOS = ""; selectedVersion = ""; selectedImage = nil
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12))
                Text(label).font(.system(size: 13, weight: mode == tab ? .semibold : .regular))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(mode == tab ? Color.accentColor.opacity(0.15) : Color.clear)
            .foregroundColor(mode == tab ? .accentColor : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Quick mode

    private var quickSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("选择架构", icon: "rocket.fill")
            Text("快速模式使用预设配置，一键发起抢机，无需额外设置。")
                .font(.footnote).foregroundColor(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(quickTemplates) { t in
                    templateCard(t, isSelected: selectedTemplate?.id == t.id)
                }
            }
        }
        .cardStyle()
    }

    // MARK: - Custom mode

    private var customSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            armCustomSection
            amdCustomSection
            if selectedTemplate != nil {
                osSelectionSection
            }
        }
    }

    private var armCustomSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("ARM 架构模板", icon: "cpu")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(customTemplates.filter { $0.architecture.hasPrefix("ARM") }) { t in
                    templateCard(t, isSelected: selectedTemplate?.id == t.id)
                }
            }
        }
        .cardStyle()
    }

    private var amdCustomSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("AMD 架构模板", icon: "cpu")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(customTemplates.filter { $0.architecture.hasPrefix("AMD") }) { t in
                    templateCard(t, isSelected: selectedTemplate?.id == t.id)
                }
            }
        }
        .cardStyle()
    }

    private var osSelectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("选择镜像", icon: "desktopcomputer")
            if loadingImages {
                HStack { ProgressView(); Text("加载镜像…").font(.footnote).foregroundColor(.secondary) }
            } else if osList.isEmpty {
                Label("请先选择租户后加载镜像", systemImage: "info.circle").font(.footnote).foregroundColor(.secondary)
            } else {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("操作系统").font(.footnote).foregroundColor(.secondary)
                        Picker("", selection: $selectedOS) {
                            Text("请选择系统…").tag("")
                            ForEach(osList, id: \.self) { os in Text(os).tag(os) }
                        }
                        .frame(minWidth: 180)
                        .onChange(of: selectedOS) { _ in selectedVersion = ""; selectedImage = nil }
                    }
                    if !selectedOS.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("版本").font(.footnote).foregroundColor(.secondary)
                            let versions = versionMap[selectedOS] ?? []
                            Picker("", selection: $selectedVersion) {
                                Text("请选择版本…").tag("")
                                ForEach(versions, id: \.operatingSystemVersion) { img in
                                    Text(img.operatingSystemVersion ?? "—").tag(img.operatingSystemVersion ?? "")
                                }
                            }
                            .frame(minWidth: 180)
                            .onChange(of: selectedVersion) { v in
                                selectedImage = (versionMap[selectedOS] ?? []).first { $0.operatingSystemVersion == v }
                            }
                        }
                    }
                    Spacer()
                }
            }
        }
        .cardStyle()
    }

    // MARK: - Deploy config

    private var deployConfigSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("部署参数", icon: "gearshape.fill")

            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("实例数量").font(.footnote).foregroundColor(.secondary)
                    HStack(spacing: 6) {
                        Button(action: { if instanceCount > 1 { instanceCount -= 1 } }) {
                            Image(systemName: "minus.circle").font(.system(size: 18))
                        }
                        .buttonStyle(.plain).foregroundColor(instanceCount > 1 ? .accentColor : .secondary)
                        Text("\(instanceCount)")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(minWidth: 32, alignment: .center)
                        Button(action: { if instanceCount < 100 { instanceCount += 1 } }) {
                            Image(systemName: "plus.circle").font(.system(size: 18))
                        }
                        .buttonStyle(.plain).foregroundColor(.accentColor)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("轮询间隔（秒）").font(.footnote).foregroundColor(.secondary)
                    HStack(spacing: 6) {
                        ForEach(intervalOptions, id: \.self) { v in
                            Button("\(v)s") {
                                loopInterval = v
                                customInterval = ""
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: loopInterval == v && customInterval.isEmpty ? .semibold : .regular))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(loopInterval == v && customInterval.isEmpty ? Color.accentColor.opacity(0.15) : Color(NSColor.controlBackgroundColor))
                            .foregroundColor(loopInterval == v && customInterval.isEmpty ? .accentColor : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(NSColor.separatorColor), lineWidth: 1))
                        }
                        TextField("自定义", text: $customInterval)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 70)
                            .font(.system(size: 12))
                    }
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("时间窗口（可选）").font(.footnote).foregroundColor(.secondary)
                TextField("示例: 08:00-22:00 或 08:00-10:00,14:00-18:00", text: $dayGap)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 400)
                Text("仅在指定时间段内尝试开机，留空表示不限制时间段")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .cardStyle()
    }

    // MARK: - Actions

    private var actionSection: some View {
        HStack(spacing: 12) {
            Button(action: { Task { await submit() } }) {
                HStack(spacing: 6) {
                    if submitting {
                        ProgressView().scaleEffect(0.8).foregroundColor(.white)
                    } else {
                        Image(systemName: "plus.circle.fill").foregroundColor(.white)
                    }
                    Text(submitting ? "提交中…" : "创建开机配置").foregroundColor(.white)
                }
                .frame(minWidth: 160)
                .padding(.horizontal, 16).padding(.vertical, 7)
                .background((canSubmit && !submitting) ? Color.accentColor : Color.secondary.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit || submitting)

            Button("重置") { resetForm() }
                .buttonStyle(.bordered)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Template card

    @ViewBuilder
    private func templateCard(_ t: BootTemplate, isSelected: Bool) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                selectedTemplate = isSelected ? nil : t
                if mode == .custom, let tenant = selectedTenant, !isSelected {
                    Task { await loadImages(tenantId: tenant.id, shapeType: t.architecture) }
                }
            }
        }) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(t.title).font(.system(size: 13, weight: .semibold))
                    Spacer()
                    archBadge(t.architecture)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Label("\(t.ocpu) OCPU / \(t.memory) GB MEM", systemImage: "cpu")
                        .font(.caption).foregroundColor(.secondary)
                    Label("\(t.disk) GB DISK", systemImage: "internaldrive")
                        .font(.caption).foregroundColor(.secondary)
                    if mode == .custom {
                        Label("最多 \(t.maxCount) 台", systemImage: "number.circle")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
            }
            .padding(12)
            .background(isSelected ? Color.accentColor.opacity(0.12) : Color(NSColor.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color(NSColor.separatorColor), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func archBadge(_ arch: String) -> some View {
        let isARM = arch.hasPrefix("ARM")
        Text(isARM ? "ARM" : "AMD")
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(isARM ? Color.blue.opacity(0.15) : Color.orange.opacity(0.15))
            .foregroundColor(isARM ? .blue : .orange)
            .clipShape(Capsule())
    }

    // MARK: - Skeleton

    private var skeletonView: some View {
        VStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(NSColor.controlBackgroundColor))
                    .frame(maxWidth: .infinity).frame(height: 60)
            }
        }
        .padding(20)
    }

    // MARK: - Section header helper

    private func sectionHeader(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
    }

    // MARK: - Validation

    private var canSubmit: Bool {
        selectedTenant != nil && selectedRegion != nil && selectedTemplate != nil
    }

    // MARK: - Data loading

    private func loadTenants() async {
        loadingTenants = true
        do {
            tenants = try await appState.network.getAllTenants(baseURL: appState.serverURL)
        } catch {
            errorMsg = "加载租户失败：\(error.localizedDescription)"
        }
        loadingTenants = false
    }

    private func loadRegions(tenantId: Int64) async {
        loadingRegions = true
        regions = []
        selectedRegion = nil
        do {
            regions = try await appState.network.listRegions(baseURL: appState.serverURL, tenantId: tenantId)
        } catch {
            errorMsg = "加载区域失败：\(error.localizedDescription)"
        }
        loadingRegions = false
    }

    private func loadImages(tenantId: Int64, shapeType: String) async {
        loadingImages = true
        osList = []
        versionMap = [:]
        selectedOS = ""; selectedVersion = ""; selectedImage = nil
        do {
            let images = try await appState.network.querySystemImages(baseURL: appState.serverURL, tenantId: tenantId, shapeType: shapeType)
            var map: [String: [SystemImage]] = [:]
            for img in images {
                let os = img.operatingSystem ?? "Unknown"
                map[os, default: []].append(img)
            }
            versionMap = map
            osList = map.keys.sorted()
        } catch {
            errorMsg = "加载镜像失败：\(error.localizedDescription)"
        }
        loadingImages = false
    }

    // MARK: - Submit

    private func submit() async {
        guard let tenant = selectedTenant,
              let region = selectedRegion,
              let tmpl = selectedTemplate else { return }

        submitting = true
        errorMsg = nil
        successMsg = nil

        var params: [String: String] = [
            "tenantId":       "\(tenant.id)",
            "regionId":       "\(region.id)",
            "ocpu":           "\(tmpl.ocpu)",
            "memory":         "\(tmpl.memory)",
            "disk":           "\(tmpl.disk)",
            "architecture":   tmpl.architecture,
            "instanceCount":  "\(instanceCount)",
            "loopTime":       "\(effectiveInterval)",
        ]

        if !dayGap.trimmingCharacters(in: .whitespaces).isEmpty {
            params["dayGap"] = dayGap.trimmingCharacters(in: .whitespaces)
        }

        if mode == .custom {
            params["operatingSystem"]        = selectedOS.isEmpty ? "" : selectedOS
            params["operatingSystemVersion"] = selectedVersion.isEmpty ? "" : selectedVersion
            params["imageId"]                = selectedImage?.imageId ?? ""
        }

        do {
            let resp = try await appState.network.saveBootConfig(baseURL: appState.serverURL, params: params)
            if resp.success == true {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    successMsg = "配置已创建"
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation { successMsg = nil }
                }
                resetForm()
            } else {
                errorMsg = resp.message ?? "创建失败"
            }
        } catch {
            errorMsg = error.localizedDescription
        }

        submitting = false
    }

    private func resetForm() {
        selectedTenant = nil
        selectedRegion = nil
        regions = []
        mode = .quick
        selectedTemplate = nil
        osList = []
        versionMap = [:]
        selectedOS = ""; selectedVersion = ""; selectedImage = nil
        instanceCount = 1
        loopInterval = 60
        customInterval = ""
        dayGap = ""
        errorMsg = nil
    }
}

// MARK: - Card modifier

private extension View {
    func cardStyle() -> some View {
        self
            .padding(14)
            .background(Color(NSColor.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(NSColor.separatorColor), lineWidth: 1))
    }
}
