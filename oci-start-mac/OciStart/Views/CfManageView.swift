import SwiftUI

// MARK: - TTL helpers

private let ttlOptions: [(label: String, value: Int)] = [
    ("自动", 1), ("5 分钟", 300), ("10 分钟", 600), ("30 分钟", 1800),
    ("1 小时", 3600), ("2 小时", 7200), ("5 小时", 18000), ("12 小时", 43200), ("1 天", 86400)
]

private func cfFormatTTL(_ ttl: Int?) -> String {
    guard let t = ttl else { return "—" }
    if t == 1 { return "自动" }
    if t < 60 { return "\(t)s" }
    if t < 3600 { return "\(t / 60)min" }
    if t < 86400 { return "\(t / 3600)h" }
    return "\(t / 86400)day"
}

// MARK: - CfManageView

struct CfManageView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    @State private var zones: [CfZone] = []
    @State private var selectedZone: CfZone?
    @State private var zoneSearch = ""
    @State private var showZonePicker = false
    @State private var loadingZones = false

    @State private var records: [CfDnsRecord] = []
    @State private var currentPage = 0
    @State private var totalPages = 1
    @State private var totalElements: Int64 = 0
    @State private var pageSize = 20
    @State private var loadingRecords = false
    @State private var searchName = ""
    @State private var searchContent = ""

    @State private var showAddSheet = false
    @State private var showEditSheet = false
    @State private var showConfigSheet = false
    @State private var editingRecord: CfDnsRecord?
    @State private var deletingRecord: CfDnsRecord?
    @State private var syncing = false
    @State private var errorMessage: String?
    @State private var successMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            toolbarBar
            Divider()
            zoneAndSearchBar
            Divider()
            contentArea
        }
        .onAppear { Task { await loadZones() } }
        .sheet(isPresented: $showAddSheet) {
            AddCfRecordSheet(zone: selectedZone, onSave: { Task { await loadRecords() } })
                .environmentObject(appState)
        }
        .sheet(isPresented: $showEditSheet) {
            if let r = editingRecord {
                EditCfRecordSheet(record: r, zone: selectedZone, onSave: { Task { await loadRecords() } })
                    .environmentObject(appState)
            }
        }
        .sheet(isPresented: $showConfigSheet) {
            CfConfigSheet().environmentObject(appState)
        }
        .alert(isPresented: Binding(
            get: { deletingRecord != nil },
            set: { if !$0 { deletingRecord = nil } }
        )) {
            Alert(
                title: Text("确认删除"),
                message: Text("即将删除 DNS 记录：\(deletingRecord?.name ?? "")\n此操作不可撤销。"),
                primaryButton: .destructive(Text("删除")) {
                    if let r = deletingRecord { deletingRecord = nil; Task { await doDelete(record: r) } }
                },
                secondaryButton: .cancel(Text("取消")) { deletingRecord = nil }
            )
        }
    }

    // MARK: - Toolbar

    private var toolbarBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "shield.checkerboard")
                .foregroundColor(.accentColor)
                .font(.title3)
            Text("Cloudflare DNS").font(.title2.bold())
            Spacer()
            feedbackLabel
            Button(action: { showConfigSheet = true }) {
                Label("API 配置", systemImage: "key.fill")
            }
            .buttonStyle(.bordered)
            .help("配置 Cloudflare API Key")
            Button(action: {
                guard selectedZone != nil else { showError("请先选择域名"); return }
                showAddSheet = true
            }) {
                Label("添加记录", systemImage: "plus")
            }
            .buttonStyle(.bordered)
            .help("添加 DNS 记录")
            Button(action: { Task { await syncAllRecords() } }) {
                Label(syncing ? "同步中" : "同步记录", systemImage: syncing ? "ellipsis" : "arrow.triangle.2.circlepath")
            }
            .buttonStyle(.bordered)
            .disabled(syncing || selectedZone == nil)
            .help("将本地 IP 记录同步到 Cloudflare")
            Button(action: { Task { await loadRecords() } }) {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .disabled(loadingRecords || selectedZone == nil)
            .help("刷新记录列表")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var feedbackLabel: some View {
        if let msg = successMessage {
            Label(msg, systemImage: "checkmark.circle.fill")
                .font(.footnote).foregroundColor(.green)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
        } else if let err = errorMessage {
            Label(err, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote).foregroundColor(.red)
                .lineLimit(1)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
        }
    }

    // MARK: - Zone + Search bar

    private var zoneAndSearchBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("域名").font(.subheadline).foregroundColor(.secondary)
                zonePickerButton
                Button(action: { Task { await loadZones() } }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundColor(loadingZones ? .secondary : .accentColor)
                }
                .buttonStyle(.plain)
                .disabled(loadingZones)
                .help("刷新域名列表")
                Spacer()
            }
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary).font(.caption)
                TextField("名称搜索", text: $searchName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                TextField("值搜索", text: $searchContent)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                Button("搜索") {
                    currentPage = 0
                    Task { await loadRecords() }
                }
                .buttonStyle(.bordered)
                .disabled(selectedZone == nil)
                if !searchName.isEmpty || !searchContent.isEmpty {
                    Button(action: {
                        searchName = ""
                        searchContent = ""
                        currentPage = 0
                        Task { await loadRecords() }
                    }) {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("清除搜索条件")
                }
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var zonePickerButton: some View {
        Button(action: { showZonePicker.toggle() }) {
            HStack(spacing: 6) {
                if loadingZones {
                    ProgressView().scaleEffect(0.6).frame(width: 12, height: 12)
                }
                Text(selectedZone.map { $0.displayLabel } ?? "请选择域名")
                    .font(.subheadline)
                    .foregroundColor(selectedZone == nil ? .secondary : .primary)
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(colorScheme == .dark ? Color(NSColor.controlBackgroundColor) : Color.white)
            )
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showZonePicker, arrowEdge: .bottom) {
            CfZonePickerPopover(
                zones: zones,
                zoneSearch: $zoneSearch,
                loading: loadingZones
            ) { zone in
                selectedZone = zone
                showZonePicker = false
                currentPage = 0
                searchName = ""
                searchContent = ""
                Task { await loadRecords() }
            }
            .frame(width: 300, height: 320)
        }
    }

    // MARK: - Content area

    @ViewBuilder
    private var contentArea: some View {
        if selectedZone == nil {
            cfEmptyState(icon: "shield.checkerboard", message: "请先选择一个 Cloudflare 域名", action: { showZonePicker = true }, actionLabel: "选择域名")
        } else if loadingRecords && records.isEmpty {
            cfSkeletonRows
        } else if records.isEmpty && !loadingRecords {
            cfEmptyState(icon: "doc.text", message: "暂无 DNS 记录", action: { showAddSheet = true }, actionLabel: "添加记录")
        } else {
            VStack(spacing: 0) {
                dnsRecordsTable
                if totalElements > 0 {
                    Divider()
                    PaginationView(
                        currentPage: currentPage,
                        totalPages: totalPages,
                        totalElements: totalElements,
                        pageSize: pageSize,
                        onPageChange: { p in currentPage = p; Task { await loadRecords() } },
                        onSizeChange: { s in pageSize = s; currentPage = 0; Task { await loadRecords() } }
                    )
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private var dnsRecordsTable: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                dnsTableHeader
                Divider()
                ForEach(records) { record in
                    CfDnsRecordRow(
                        record: record,
                        onEdit: { editingRecord = record; showEditSheet = true },
                        onDelete: { deletingRecord = record }
                    )
                    Divider().padding(.leading, 20)
                }
            }
        }
    }

    private var dnsTableHeader: some View {
        HStack(spacing: 0) {
            Text("类型").font(.caption).foregroundColor(.secondary).frame(width: 72, alignment: .leading)
            Text("名称").font(.caption).foregroundColor(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            Text("值").font(.caption).foregroundColor(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            Text("TTL").font(.caption).foregroundColor(.secondary).frame(width: 68, alignment: .leading)
            Text("代理").font(.caption).foregroundColor(.secondary).frame(width: 80, alignment: .leading)
            Text("操作").font(.caption).foregroundColor(.secondary).frame(width: 72, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(colorScheme == .dark ? Color(NSColor.controlBackgroundColor) : Color(NSColor.windowBackgroundColor))
    }

    private var cfSkeletonRows: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(0..<10, id: \.self) { _ in
                    HStack(spacing: 12) {
                        CfSkeletonBlock(width: 60, height: 14)
                        CfSkeletonBlock(width: nil, height: 14)
                        CfSkeletonBlock(width: nil, height: 14)
                        CfSkeletonBlock(width: 56, height: 14)
                        CfSkeletonBlock(width: 70, height: 14)
                        CfSkeletonBlock(width: 64, height: 14)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.vertical, 14)
        }
    }

    private func cfEmptyState(icon: String, message: String, action: @escaping () -> Void, actionLabel: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 52))
                .foregroundColor(.secondary.opacity(0.4))
            Text(message).font(.body).foregroundColor(.secondary)
            Button(actionLabel, action: action).buttonStyle(.bordered)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func loadZones() async {
        loadingZones = true
        defer { loadingZones = false }
        do {
            zones = try await appState.network.getCfZones(baseURL: appState.serverURL)
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func loadRecords() async {
        guard let zone = selectedZone else { return }
        loadingRecords = true
        defer { loadingRecords = false }
        do {
            let page = try await appState.network.getCfDnsRecords(
                baseURL: appState.serverURL,
                zoneId: zone.id,
                page: currentPage,
                size: pageSize,
                searchName: searchName.isEmpty ? nil : searchName,
                searchContent: searchContent.isEmpty ? nil : searchContent
            )
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                records = page.content ?? []
                totalPages = page.totalPages ?? 1
                totalElements = page.totalElements ?? 0
            }
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func syncAllRecords() async {
        guard let zone = selectedZone else { return }
        syncing = true
        defer { syncing = false }
        do {
            let resp = try await appState.network.syncCfZone(
                baseURL: appState.serverURL,
                zoneId: zone.id,
                zoneName: zone.name ?? zone.id
            )
            if resp.success == true {
                showSuccess(resp.message ?? "同步成功")
                await loadRecords()
            } else {
                showError(resp.message ?? "同步失败")
            }
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func doDelete(record: CfDnsRecord) async {
        guard let zone = selectedZone else { return }
        do {
            let resp = try await appState.network.deleteCfDnsRecord(
                baseURL: appState.serverURL,
                recordId: record.id,
                zoneId: zone.id
            )
            if resp.success == true {
                showSuccess("已删除")
                await loadRecords()
            } else {
                showError(resp.message ?? "删除失败")
            }
        } catch {
            showError(error.localizedDescription)
        }
    }

    private func showError(_ msg: String) {
        withAnimation { errorMessage = msg; successMessage = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { withAnimation { errorMessage = nil } }
    }

    private func showSuccess(_ msg: String) {
        withAnimation { successMessage = msg; errorMessage = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { successMessage = nil } }
    }
}

// MARK: - Zone Picker Popover

private struct CfZonePickerPopover: View {
    let zones: [CfZone]
    @Binding var zoneSearch: String
    let loading: Bool
    let onSelect: (CfZone) -> Void

    private var filtered: [CfZone] {
        guard !zoneSearch.isEmpty else { return zones }
        return zones.filter { ($0.name ?? $0.id).localizedCaseInsensitiveContains(zoneSearch) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary).font(.caption)
                TextField("搜索域名", text: $zoneSearch).textFieldStyle(.plain)
            }
            .padding(10)
            Divider()
            if loading {
                ProgressView("加载中…").padding(24).frame(maxWidth: .infinity)
            } else if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "globe.slash").font(.title2).foregroundColor(.secondary)
                    Text(zones.isEmpty ? "暂无域名" : "无匹配域名").foregroundColor(.secondary).font(.subheadline)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filtered) { zone in
                            CfZoneRow(zone: zone, onSelect: onSelect)
                            Divider()
                        }
                    }
                }
            }
        }
    }
}

private struct CfZoneRow: View {
    let zone: CfZone
    let onSelect: (CfZone) -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: { onSelect(zone) }) {
            HStack(spacing: 10) {
                Image(systemName: "globe").foregroundColor(.accentColor).font(.caption)
                VStack(alignment: .leading, spacing: 2) {
                    Text(zone.name ?? zone.id).font(.subheadline)
                    Text(zone.status ?? "").font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                if hovered {
                    Image(systemName: "checkmark").font(.caption).foregroundColor(.accentColor)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(hovered ? Color.accentColor.opacity(0.08) : Color.clear)
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
    }
}

// MARK: - DNS Record Row

private struct CfDnsRecordRow: View {
    let record: CfDnsRecord
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 0) {
            CfRecordTypeBadge(type: record.type ?? "—").frame(width: 72, alignment: .leading)
            Text(record.name ?? "—")
                .font(.subheadline)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(record.content ?? "—")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(cfFormatTTL(record.ttl))
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 68, alignment: .leading)
            cfProxyBadge
                .frame(width: 80, alignment: .leading)
            HStack(spacing: 8) {
                Button(action: onEdit) { Image(systemName: "pencil").font(.caption) }
                    .buttonStyle(.plain).foregroundColor(.accentColor).help("编辑")
                Button(action: onDelete) { Image(systemName: "trash").font(.caption) }
                    .buttonStyle(.plain).foregroundColor(.red).help("删除")
            }
            .frame(width: 72, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(hovered ? Color.accentColor.opacity(0.05) : Color.clear)
        .onHover { h in withAnimation(.easeInOut(duration: 0.15)) { hovered = h } }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var cfProxyBadge: some View {
        if record.proxied == true {
            HStack(spacing: 4) {
                Circle().fill(Color.orange).frame(width: 6, height: 6)
                Text("已代理").font(.caption).foregroundColor(.orange)
            }
        } else {
            HStack(spacing: 4) {
                Circle().fill(Color.blue).frame(width: 6, height: 6)
                Text("DNS").font(.caption).foregroundColor(.blue)
            }
        }
    }
}

private struct CfRecordTypeBadge: View {
    let type: String

    private var badgeColor: Color {
        switch type {
        case "A":     return .blue
        case "AAAA":  return .purple
        case "CNAME": return .green
        case "MX":    return .orange
        case "TXT":   return Color(hex: "#6B7280")
        default:      return .secondary
        }
    }

    var body: some View {
        Text(type)
            .font(.caption.bold())
            .foregroundColor(badgeColor)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(badgeColor.opacity(0.12))
            .cornerRadius(4)
    }
}

// MARK: - Skeleton helper

private struct CfSkeletonBlock: View {
    let width: CGFloat?
    let height: CGFloat
    @State private var opacity: Double = 0.4

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color.secondary.opacity(opacity))
            .frame(width: width, height: height)
            .onAppear {
                withAnimation(Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    opacity = 0.15
                }
            }
    }
}

// MARK: - Add DNS Record Sheet

struct AddCfRecordSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) var presentationMode

    let zone: CfZone?
    let onSave: () -> Void

    private let recordTypes = ["A", "AAAA", "CNAME", "MX", "TXT"]

    @State private var recordType = "A"
    @State private var recordName = ""
    @State private var recordContent = ""
    @State private var selectedTtl = 1
    @State private var proxied = false
    @State private var saving = false
    @State private var errorMessage: String?

    private var canProxy: Bool { recordType == "A" || recordType == "AAAA" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            sheetHeader(title: "添加 DNS 记录", icon: "plus.circle.fill")
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let zone = zone {
                        Label("域名: \(zone.name ?? zone.id)", systemImage: "globe")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    fieldGroup("记录类型") {
                        Picker("", selection: $recordType) {
                            ForEach(recordTypes, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: recordType) { _ in if !canProxy { proxied = false } }
                    }
                    fieldGroup("名称 *") {
                        TextField("@、www、mail 等", text: $recordName).textFieldStyle(.roundedBorder)
                        Text("使用 @ 表示根域名").font(.caption).foregroundColor(.secondary)
                    }
                    fieldGroup("值 *") {
                        TextField("IP 地址或域名", text: $recordContent).textFieldStyle(.roundedBorder)
                    }
                    fieldGroup("TTL") {
                        Picker("", selection: $selectedTtl) {
                            ForEach(ttlOptions, id: \.value) { Text($0.label).tag($0.value) }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 160)
                    }
                    if canProxy {
                        Toggle("启用 Cloudflare 代理（橙色云）", isOn: $proxied).font(.subheadline)
                    }
                    if let err = errorMessage {
                        Text(err).font(.caption).foregroundColor(.red)
                    }
                }
                .padding(18)
            }
            Divider()
            sheetFooter(
                onCancel: { presentationMode.wrappedValue.dismiss() },
                onConfirm: { Task { await doAdd() } },
                confirmLabel: saving ? "添加中…" : "添加记录",
                confirmDisabled: saving || recordName.isEmpty || recordContent.isEmpty
            )
        }
        .frame(width: 460)
    }

    private func doAdd() async {
        guard let zone = zone else { return }
        saving = true
        defer { saving = false }
        do {
            let resp = try await appState.network.addCfDnsRecord(
                baseURL: appState.serverURL,
                zoneId: zone.id,
                type: recordType,
                name: recordName,
                content: recordContent,
                ttl: selectedTtl,
                proxied: proxied
            )
            if resp.success == true {
                presentationMode.wrappedValue.dismiss()
                onSave()
            } else {
                errorMessage = resp.message ?? "添加失败"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Edit DNS Record Sheet

struct EditCfRecordSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) var presentationMode

    let record: CfDnsRecord
    let zone: CfZone?
    let onSave: () -> Void

    @State private var recordContent = ""
    @State private var selectedTtl = 1
    @State private var proxied = false
    @State private var saving = false
    @State private var errorMessage: String?

    private var canProxy: Bool { (record.type ?? "") == "A" || (record.type ?? "") == "AAAA" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            sheetHeader(title: "编辑 DNS 记录", icon: "pencil.circle.fill")
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 20) {
                        readonlyField("类型", value: record.type ?? "—")
                        readonlyField("名称", value: record.name ?? "—")
                    }
                    fieldGroup("值 *") {
                        TextField("IP 地址或域名", text: $recordContent).textFieldStyle(.roundedBorder)
                    }
                    fieldGroup("TTL") {
                        Picker("", selection: $selectedTtl) {
                            ForEach(ttlOptions, id: \.value) { Text($0.label).tag($0.value) }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 160)
                    }
                    if canProxy {
                        Toggle("启用 Cloudflare 代理（橙色云）", isOn: $proxied).font(.subheadline)
                    }
                    if let err = errorMessage {
                        Text(err).font(.caption).foregroundColor(.red)
                    }
                }
                .padding(18)
            }
            Divider()
            sheetFooter(
                onCancel: { presentationMode.wrappedValue.dismiss() },
                onConfirm: { Task { await doUpdate() } },
                confirmLabel: saving ? "保存中…" : "保存",
                confirmDisabled: saving || recordContent.isEmpty
            )
        }
        .frame(width: 460)
        .onAppear {
            recordContent = record.content ?? ""
            selectedTtl = record.ttl ?? 1
            proxied = record.proxied ?? false
        }
    }

    private func readonlyField(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundColor(.secondary)
            Text(value).font(.subheadline)
        }
    }

    private func doUpdate() async {
        guard let zone = zone else { return }
        saving = true
        defer { saving = false }
        do {
            let resp = try await appState.network.updateCfDnsRecord(
                baseURL: appState.serverURL,
                recordId: record.id,
                zoneId: zone.id,
                content: recordContent,
                recordType: record.type ?? "",
                recordName: record.name ?? "",
                ttl: selectedTtl,
                proxied: proxied
            )
            if resp.success == true {
                presentationMode.wrappedValue.dismiss()
                onSave()
            } else {
                errorMessage = resp.message ?? "更新失败"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Config Sheet

struct CfConfigSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) var presentationMode

    @State private var enabled = false
    @State private var apiToken = ""
    @State private var email = ""
    @State private var showToken = false
    @State private var saving = false
    @State private var testing = false
    @State private var connStatus: CfConnStatus = .unknown
    @State private var errorMessage: String?
    @State private var successMessage: String?
    @State private var loading = true

    enum CfConnStatus { case unknown, connected, disconnected, pending }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "key.fill").foregroundColor(.orange)
                Text("Cloudflare API 配置").font(.headline)
                Spacer()
                connBadge
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            Divider()

            if loading {
                HStack { Spacer(); ProgressView("加载配置…"); Spacer() }.padding(40)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("启用 Cloudflare 集成").font(.subheadline.bold())
                                Text("关闭后 DNS 同步功能将停用").font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: $enabled).labelsHidden()
                        }

                        fieldGroup("Global API Key *") {
                            HStack(spacing: 6) {
                                Group {
                                    if showToken {
                                        TextField("输入 Cloudflare Global API Key", text: $apiToken)
                                    } else {
                                        SecureField("输入 Cloudflare Global API Key", text: $apiToken)
                                    }
                                }
                                .textFieldStyle(.roundedBorder)
                                .disabled(!enabled)
                                .opacity(enabled ? 1 : 0.5)
                                Button(action: { showToken.toggle() }) {
                                    Image(systemName: showToken ? "eye.slash" : "eye")
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                                Button(action: {
                                    guard !apiToken.isEmpty else { return }
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(apiToken, forType: .string)
                                }) {
                                    Image(systemName: "doc.on.doc").foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("复制")
                            }
                            Text("在 Cloudflare 控制台 → 我的账户 → API Tokens 获取 Global API Key")
                                .font(.caption).foregroundColor(.secondary)
                        }

                        fieldGroup("Cloudflare 账户邮箱 *") {
                            TextField("注册 Cloudflare 的邮箱地址", text: $email)
                                .textFieldStyle(.roundedBorder)
                                .disabled(!enabled)
                                .opacity(enabled ? 1 : 0.5)
                            Text("用于 API 认证").font(.caption).foregroundColor(.secondary)
                        }

                        if let err = errorMessage {
                            Label(err, systemImage: "exclamationmark.triangle").font(.caption).foregroundColor(.red)
                        }
                        if let msg = successMessage {
                            Label(msg, systemImage: "checkmark.circle").font(.caption).foregroundColor(.green)
                        }
                    }
                    .padding(18)
                }
            }

            Divider()
            HStack {
                Button(action: { Task { await testConnection() } }) {
                    Label(testing ? "测试中…" : "测试连接", systemImage: "network")
                }
                .buttonStyle(.bordered)
                .disabled(testing || !enabled || apiToken.isEmpty || email.isEmpty)
                Spacer()
                Button("取消") { presentationMode.wrappedValue.dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Button(saving ? "保存中…" : "保存") { Task { await doSave() } }
                    .buttonStyle(.bordered)
                    .disabled(saving)
            }
            .padding(16)
        }
        .frame(width: 480)
        .onAppear { Task { await loadConfig() } }
    }

    @ViewBuilder
    private var connBadge: some View {
        switch connStatus {
        case .connected:
            HStack(spacing: 4) {
                Circle().fill(Color.green).frame(width: 7, height: 7)
                Text("已连接").font(.caption).foregroundColor(.green)
            }
        case .disconnected:
            HStack(spacing: 4) {
                Circle().fill(Color.red).frame(width: 7, height: 7)
                Text("未连接").font(.caption).foregroundColor(.red)
            }
        case .pending:
            HStack(spacing: 4) {
                ProgressView().scaleEffect(0.55).frame(width: 10, height: 10)
                Text("连接中").font(.caption).foregroundColor(.orange)
            }
        case .unknown:
            EmptyView()
        }
    }

    private func loadConfig() async {
        loading = true
        defer { loading = false }
        do {
            let config = try await appState.network.getCfConfig(baseURL: appState.serverURL)
            enabled = config.enabled ?? false
            apiToken = config.apiToken ?? ""
            email = config.email ?? ""
            connStatus = (enabled && !apiToken.isEmpty && !email.isEmpty) ? .connected : .disconnected
        } catch {
            errorMessage = error.localizedDescription
            connStatus = .disconnected
        }
    }

    private func testConnection() async {
        testing = true
        connStatus = .pending
        defer { testing = false }
        do {
            let resp = try await appState.network.testCfConnection(
                baseURL: appState.serverURL,
                apiToken: apiToken,
                email: email
            )
            if resp.success == true {
                connStatus = .connected
                successMessage = resp.message ?? "连接成功"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { successMessage = nil }
            } else {
                connStatus = .disconnected
                errorMessage = resp.message ?? "连接失败"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { errorMessage = nil }
            }
        } catch {
            connStatus = .disconnected
            errorMessage = error.localizedDescription
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { errorMessage = nil }
        }
    }

    private func doSave() async {
        saving = true
        defer { saving = false }
        do {
            let resp = try await appState.network.saveCfConfig(
                baseURL: appState.serverURL,
                enabled: enabled,
                apiToken: apiToken,
                email: email
            )
            if resp.success == true {
                successMessage = "保存成功"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { successMessage = nil }
            } else {
                errorMessage = resp.message ?? "保存失败"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { errorMessage = nil }
            }
        } catch {
            errorMessage = error.localizedDescription
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { errorMessage = nil }
        }
    }
}

// MARK: - Shared sheet helpers

@ViewBuilder
private func sheetHeader(title: String, icon: String) -> some View {
    HStack(spacing: 10) {
        Image(systemName: icon).foregroundColor(.accentColor)
        Text(title).font(.headline)
        Spacer()
    }
    .padding(16)
}

private func sheetFooter(onCancel: @escaping () -> Void, onConfirm: @escaping () -> Void,
                          confirmLabel: String, confirmDisabled: Bool) -> some View {
    HStack {
        Spacer()
        Button("取消", action: onCancel).keyboardShortcut(.escape, modifiers: [])
        Button(confirmLabel, action: onConfirm)
            .buttonStyle(.bordered)
            .disabled(confirmDisabled)
    }
    .padding(16)
}

@ViewBuilder
private func fieldGroup<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 6) {
        Text(label).font(.subheadline.bold())
        content()
    }
}
