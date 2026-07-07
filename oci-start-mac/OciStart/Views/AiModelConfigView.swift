import SwiftUI

struct AiModelConfigView: View {
    @EnvironmentObject var appState: AppState

    @State private var aiTenants: [AiTenant] = []
    @State private var selectedTenant: AiTenant?
    @State private var availableModels: [AiModel] = []
    @State private var configs: [AiModelConfig] = []
    @State private var configuredIds: Set<String> = []

    @State private var filterByTenant = false
    @State private var modelPage = 1
    @State private var configPage = 1
    private let pageSize = 6

    @State private var loadingTenants = true
    @State private var loadingModels = false
    @State private var loadingConfigs = true
    @State private var addingModelId: String?
    @State private var togglingId: Int64?
    @State private var deletingId: Int64?
    @State private var batchToggling = false

    @State private var deleteTarget: Int64?
    @State private var batchEnableTarget: Bool?

    private var visibleConfigs: [AiModelConfig] {
        guard filterByTenant, let tid = selectedTenant?.id else { return configs }
        return configs.filter { ($0.tenantId ?? "") == tid }
    }

    private var pagedModels: [AiModel] {
        let start = (modelPage - 1) * pageSize
        let end = min(start + pageSize, availableModels.count)
        guard start < end else { return [] }
        return Array(availableModels[start..<end])
    }

    private var modelTotalPages: Int { max(1, Int(ceil(Double(availableModels.count) / Double(pageSize)))) }

    private var pagedConfigs: [AiModelConfig] {
        let all = visibleConfigs
        let start = (configPage - 1) * pageSize
        let end = min(start + pageSize, all.count)
        guard start < end else { return [] }
        return Array(all[start..<end])
    }

    private var configTotalPages: Int { max(1, Int(ceil(Double(visibleConfigs.count) / Double(pageSize)))) }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            HStack(spacing: 0) {
                leftPanel
                Divider()
                rightPanel
            }
        }
        .onAppear { Task { await loadInitial() } }
        .alert(isPresented: Binding(
            get: { deleteTarget != nil || batchEnableTarget != nil },
            set: { if !$0 { deleteTarget = nil; batchEnableTarget = nil } }
        )) {
            if let id = deleteTarget {
                return Alert(
                    title: Text("确认删除"),
                    message: Text("删除后无法恢复，确认继续？"),
                    primaryButton: .destructive(Text("删除")) {
                        deleteTarget = nil
                        Task { await doDelete(id: id) }
                    },
                    secondaryButton: .cancel(Text("取消")) { deleteTarget = nil }
                )
            } else {
                let enable = batchEnableTarget ?? true
                return Alert(
                    title: Text(enable ? "批量启用" : "批量禁用"),
                    primaryButton: .destructive(Text(enable ? "启用全部" : "禁用全部")) {
                        batchEnableTarget = nil
                        Task { await doBatchToggle(enable: enable) }
                    },
                    secondaryButton: .cancel(Text("取消")) { batchEnableTarget = nil }
                )
            }
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 12) {
            Image(systemName: "brain").font(.title2).foregroundColor(.accentColor)
            Text("OCI AI 管理").font(.title2.bold())
            Spacer()
            if loadingTenants {
                ProgressView().scaleEffect(0.8)
            } else {
                Picker("", selection: $selectedTenant) {
                    Text("选择租户…").tag(Optional<AiTenant>(nil))
                    ForEach(aiTenants) { t in
                        Text(t.displayName).tag(Optional(t))
                    }
                }
                .frame(minWidth: 180)
                .onChange(of: selectedTenant) { t in
                    modelPage = 1
                    availableModels = []
                    guard let t = t else { return }
                    Task { await loadModels(tenantId: t.id) }
                }
            }
            Button { Task { await loadConfigs() } } label: {
                Image(systemName: "arrow.clockwise")
            }.buttonStyle(.bordered)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }

    // MARK: - Left panel

    private var leftPanel: some View {
        VStack(spacing: 0) {
            panelHeader(icon: "robot", title: "可用 AI 模型")
            Divider()
            if selectedTenant == nil {
                emptyState(icon: "hand.point.up", message: "请先选择租户查看可用模型")
            } else if loadingModels {
                skeletonList(count: 4)
            } else if availableModels.isEmpty {
                emptyState(icon: "cpu", message: "该租户暂无可用 AI 模型")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(pagedModels) { model in
                            modelCard(model)
                        }
                    }
                    .padding(14)
                }
                paginationBar(page: $modelPage, total: modelTotalPages)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func modelCard(_ model: AiModel) -> some View {
        let isAdded = configuredIds.contains(model.id)
        let isAdding = addingModelId == model.id
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.displayName).font(.subheadline.bold()).lineLimit(1)
                if let provider = model.provider, !provider.isEmpty {
                    Text(provider)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.12))
                        .foregroundColor(.accentColor)
                        .cornerRadius(4)
                }
            }
            Spacer()
            Button {
                guard !isAdded, let tid = selectedTenant?.id else { return }
                Task { await doAddConfig(tenantId: tid, model: model) }
            } label: {
                if isAdding {
                    ProgressView().scaleEffect(0.75)
                } else if isAdded {
                    Label("已添加", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    Label("添加配置", systemImage: "plus.circle")
                        .font(.caption)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(isAdded || isAdding)
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    // MARK: - Right panel

    private var rightPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "gearshape.fill").foregroundColor(.secondary)
                Text("已配置的模型").font(.headline)
                Spacer()
                Toggle(isOn: $filterByTenant) {
                    Label("关联租户", systemImage: "link").font(.caption)
                }
                .toggleStyle(.checkbox)
                .onChange(of: filterByTenant) { _ in configPage = 1 }
                .disabled(selectedTenant == nil)

                Button {
                    let hasEnabled = configs.contains { $0.isEnabled }
                    batchEnableTarget = !hasEnabled
                } label: {
                    if batchToggling {
                        ProgressView().scaleEffect(0.75)
                    } else {
                        let hasEnabled = configs.contains { $0.isEnabled }
                        Image(systemName: hasEnabled ? "pause.circle" : "play.circle")
                            .help(hasEnabled ? "禁用全部" : "启用全部")
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .disabled(batchToggling || configs.isEmpty)

                Button { Task { await loadConfigs() } } label: {
                    Image(systemName: "arrow.clockwise")
                }.buttonStyle(.plain).foregroundColor(.secondary)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            if loadingConfigs {
                skeletonList(count: 4)
            } else if visibleConfigs.isEmpty {
                emptyState(icon: "gearshape.2", message: "暂无已配置的 AI 模型")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(pagedConfigs) { config in
                            configCard(config)
                        }
                    }
                    .padding(14)
                }
                paginationBar(page: $configPage, total: configTotalPages)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func configCard(_ config: AiModelConfig) -> some View {
        let isToggling = togglingId == config.id
        let isDeleting = deletingId == config.id
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(config.displayName).font(.subheadline.bold()).lineLimit(1)
                HStack(spacing: 4) {
                    Circle()
                        .fill(config.isEnabled ? Color.green : Color.secondary.opacity(0.5))
                        .frame(width: 7, height: 7)
                    Text(config.isEnabled ? "已启用" : "已禁用")
                        .font(.caption)
                        .foregroundColor(config.isEnabled ? .green : .secondary)
                    if let provider = config.provider, !provider.isEmpty {
                        Text("· \(provider)").font(.caption).foregroundColor(.secondary)
                    }
                }
            }
            Spacer()
            if isToggling {
                ProgressView().scaleEffect(0.75)
            } else {
                Button {
                    Task { await doToggle(config: config) }
                } label: {
                    Image(systemName: config.isEnabled ? "pause.circle" : "play.circle")
                        .foregroundColor(config.isEnabled ? .orange : .green)
                }
                .buttonStyle(.plain)
                .help(config.isEnabled ? "禁用" : "启用")
            }

            if isDeleting {
                ProgressView().scaleEffect(0.75)
            } else {
                Button { deleteTarget = config.id } label: {
                    Image(systemName: "trash").foregroundColor(.red.opacity(0.8))
                }
                .buttonStyle(.plain)
                .help("删除")
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(config.isEnabled ? Color.green.opacity(0.25) : Color.clear, lineWidth: 1)
        )
    }

    // MARK: - Shared helpers

    private func panelHeader(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundColor(.accentColor)
            Text(title).font(.headline)
            Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private func emptyState(icon: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 36)).foregroundColor(.secondary)
            Text(message).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private func skeletonList(count: Int) -> some View {
        VStack(spacing: 10) {
            ForEach(0..<count, id: \.self) { _ in
                SkeletonRow()
            }
        }
        .padding(14)
    }

    private func paginationBar(page: Binding<Int>, total: Int) -> some View {
        HStack(spacing: 12) {
            Button {
                if page.wrappedValue > 1 { page.wrappedValue -= 1 }
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.plain)
            .disabled(page.wrappedValue <= 1)

            Text("\(page.wrappedValue) / \(total)")
                .font(.caption).foregroundColor(.secondary)
                .frame(minWidth: 50, alignment: .center)

            Button {
                if page.wrappedValue < total { page.wrappedValue += 1 }
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.plain)
            .disabled(page.wrappedValue >= total)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
    }

    // MARK: - Data

    private func loadInitial() async {
        async let t: () = loadTenants()
        async let c: () = loadConfigs()
        _ = await (t, c)
    }

    private func loadTenants() async {
        loadingTenants = true
        defer { loadingTenants = false }
        aiTenants = (try? await appState.network.getAiTenants(baseURL: appState.serverURL)) ?? []
    }

    private func loadModels(tenantId: String) async {
        loadingModels = true
        defer { loadingModels = false }
        availableModels = (try? await appState.network.getAiModelsByTenant(baseURL: appState.serverURL, tenantId: tenantId)) ?? []
    }

    private func loadConfigs() async {
        loadingConfigs = true
        defer { loadingConfigs = false }
        configs = (try? await appState.network.getAiConfigs(baseURL: appState.serverURL)) ?? []
        configuredIds = Set(configs.compactMap { $0.modelId })
    }

    private func doAddConfig(tenantId: String, model: AiModel) async {
        addingModelId = model.id
        defer { addingModelId = nil }
        do {
            _ = try await appState.network.addAiModelConfig(baseURL: appState.serverURL, tenantId: tenantId, model: model)
            appState.showToast("已添加 \(model.displayName)")
            await loadConfigs()
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func doToggle(config: AiModelConfig) async {
        togglingId = config.id
        defer { togglingId = nil }
        do {
            _ = try await appState.network.toggleAiModelConfig(baseURL: appState.serverURL, id: config.id, enabled: !config.isEnabled)
            await loadConfigs()
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func doDelete(id: Int64) async {
        deletingId = id
        defer { deletingId = nil }
        do {
            try await appState.network.deleteAiModelConfig(baseURL: appState.serverURL, id: id)
            appState.showToast("已删除")
            await loadConfigs()
            if let tid = selectedTenant?.id { await loadModels(tenantId: tid) }
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func doBatchToggle(enable: Bool) async {
        batchToggling = true
        defer { batchToggling = false }
        do {
            _ = try await appState.network.batchToggleAiConfigs(baseURL: appState.serverURL, enabled: enable)
            appState.showToast(enable ? "已全部启用" : "已全部禁用")
            await loadConfigs()
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}

private struct SkeletonRow: View {
    @State private var opacity: Double = 0.4
    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(height: 14).frame(maxWidth: .infinity)
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(width: 60, height: 22)
        }
        .frame(height: 44)
        .padding(.horizontal, 2)
        .onAppear {
            withAnimation(Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                opacity = 0.12
            }
        }
    }
}
