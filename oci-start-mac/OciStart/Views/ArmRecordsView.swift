import SwiftUI

private enum ViewMode { case arm, my }
private enum ContinentFilter: String, CaseIterable {
    case all = "全部大洲"
    case asia = "亚太"
    case europe = "欧洲"
    case northAmerica = "北美"
    case southAmerica = "南美"
    case meAfrica = "中东 & 非洲"
}
private enum StatusFilter: String, CaseIterable {
    case all = "全部状态"
    case open = "已放货"
    case closed = "未放货"
}

struct ArmRecordsView: View {
    @EnvironmentObject var appState: AppState

    @State private var armRecords: [ArmRegionRecord] = []
    @State private var myRecords: [ArmRegionRecord] = []
    @State private var regionMap: [String: String] = [:]
    @State private var isLoading = false

    @State private var viewMode: ViewMode = .arm
    @State private var searchText = ""
    @State private var continentFilter: ContinentFilter = .all
    @State private var statusFilter: StatusFilter = .all
    @State private var page = 1
    private let pageSize = 10

    private var activeRecords: [ArmRegionRecord] {
        viewMode == .arm ? armRecords : myRecords
    }

    private var filtered: [ArmRegionRecord] {
        activeRecords.filter { r in
            let code = r.region ?? ""
            let name = regionName(r)
            let matchSearch = searchText.isEmpty ||
                code.localizedCaseInsensitiveContains(searchText) ||
                name.localizedCaseInsensitiveContains(searchText)
            let matchContinent = continentFilter == .all || continent(of: code) == continentFilter
            let matchStatus: Bool
            switch statusFilter {
            case .all: matchStatus = true
            case .open: matchStatus = r.isOpen
            case .closed: matchStatus = !r.isOpen
            }
            return matchSearch && matchContinent && matchStatus
        }
    }

    private var totalPages: Int { max(1, Int(ceil(Double(filtered.count) / Double(pageSize)))) }

    private var pagedRecords: [ArmRegionRecord] {
        let start = (page - 1) * pageSize
        let end = min(start + pageSize, filtered.count)
        guard start < end else { return [] }
        return Array(filtered[start..<end])
    }

    private var openCount: Int { armRecords.filter { $0.isOpen }.count }
    private var todayNewCount: Int {
        let today = Calendar.current.startOfDay(for: Date())
        return armRecords.filter { r in
            guard r.isOpen, let t = r.openTime else { return false }
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let d = fmt.date(from: t) ?? ISO8601DateFormatter().date(from: t)
            return (d ?? .distantPast) >= today
        }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            statsBar
            Divider()
            filterBar
            Divider()
            if isLoading && armRecords.isEmpty {
                skeletonView
            } else if filtered.isEmpty {
                emptyState
            } else {
                tableView
                Divider()
                paginationBar
            }
        }
        .navigationTitle("ARM 区域监控")
        .toolbar {
            ToolbarItem {
                Text("\(filtered.count) 条").font(.caption).foregroundColor(.secondary)
            }
            ToolbarItem {
                if isLoading { ProgressView().scaleEffect(0.75) }
            }
            ToolbarItem {
                Button { Task { await load() } } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
        }
        .onAppear { if armRecords.isEmpty { Task { await load() } } }
    }

    // MARK: - Stats bar

    private var statsBar: some View {
        HStack(spacing: 12) {
            statCard(label: "全部区域", value: "\(armRecords.count)", icon: "map", color: .accentColor)
            statCard(label: "已放货区域", value: "\(openCount)", icon: "cpu", color: .green)
            statCard(label: "今日新增", value: "\(todayNewCount)", icon: "bell.fill", color: .orange)
            Spacer()
            Picker("", selection: $viewMode) {
                Text("全部 ARM 区域").tag(ViewMode.arm)
                Text("我的区域").tag(ViewMode.my)
            }
            .pickerStyle(.segmented)
            .frame(width: 220)
            .onChange(of: viewMode) { _ in page = 1 }
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private func statCard(label: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundColor(color).font(.title3)
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.title3.bold())
                Text(label).font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(color.opacity(0.08))
        .cornerRadius(8)
    }

    // MARK: - Filter bar

    private var filterBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary).font(.callout)
                TextField("搜索区域代码或名称…", text: $searchText)
                    .textFieldStyle(.plain)
                    .onChange(of: searchText) { _ in page = 1 }
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color(NSColor.windowBackgroundColor))
            .cornerRadius(6)
            .frame(maxWidth: 260)

            Picker("", selection: $continentFilter) {
                ForEach(ContinentFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .frame(width: 140)
            .onChange(of: continentFilter) { _ in page = 1 }

            Picker("", selection: $statusFilter) {
                ForEach(StatusFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .frame(width: 120)
            .onChange(of: statusFilter) { _ in page = 1 }

            Spacer()
            Text(viewMode == .arm ? "上次更新：\(lastUpdateLabel)" : "")
                .font(.caption2).foregroundColor(.secondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    // MARK: - Table

    private var tableHeader: some View {
        HStack(spacing: 0) {
            Text("状态").frame(width: 80, alignment: .leading)
            Text("区域代码").frame(width: 170, alignment: .leading)
            Text("区域名称").frame(maxWidth: .infinity, alignment: .leading)
            Text("架构").frame(width: 90, alignment: .leading)
            Text("放货时间").frame(width: 120, alignment: .leading)
            Text("总开机").frame(width: 70, alignment: .center)
            Text("本月").frame(width: 60, alignment: .center)
            Text("最后放货").frame(width: 120, alignment: .leading)
        }
        .padding(.horizontal, 16).padding(.vertical, 7)
        .font(.caption.weight(.semibold)).foregroundColor(.secondary)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private var tableView: some View {
        VStack(spacing: 0) {
            tableHeader
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(pagedRecords.enumerated()), id: \.element.region) { idx, record in
                        ArmRecordRow(record: record, regionDisplayName: regionName(record))
                            .background(idx % 2 == 0 ? Color.clear : Color(NSColor.controlBackgroundColor).opacity(0.4))
                    }
                }
            }
        }
    }

    // MARK: - Pagination

    private var paginationBar: some View {
        HStack(spacing: 12) {
            Button {
                if page > 1 { page -= 1 }
            } label: { Image(systemName: "chevron.left") }
            .buttonStyle(.plain).disabled(page <= 1)

            Text("\(page) / \(totalPages)").font(.caption).foregroundColor(.secondary)
                .frame(minWidth: 60, alignment: .center)

            Button {
                if page < totalPages { page += 1 }
            } label: { Image(systemName: "chevron.right") }
            .buttonStyle(.plain).disabled(page >= totalPages)

            Spacer()
            Text("共 \(filtered.count) 条").font(.caption).foregroundColor(.secondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }

    // MARK: - Skeleton / Empty

    private var skeletonView: some View {
        VStack(spacing: 8) {
            ForEach(0..<8, id: \.self) { _ in ArmSkeletonRow() }
        }.padding(16)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "globe.slash").font(.system(size: 44)).foregroundColor(.secondary)
            Text(armRecords.isEmpty ? "暂无 ARM 区域记录" : "无匹配结果")
                .font(.headline).foregroundColor(.secondary)
            if !armRecords.isEmpty {
                Button("清除筛选") {
                    searchText = ""; continentFilter = .all; statusFilter = .all
                }.buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(60)
    }

    // MARK: - Data

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        async let armTask = appState.network.getArmData(baseURL: appState.serverURL)
        async let myTask = appState.network.getMyRegions(baseURL: appState.serverURL)
        let armResp = (try? await armTask) ?? ArmDataResponse(armRecords: [], regionMap: [:])
        let myResp = (try? await myTask) ?? []
        armRecords = armResp.armRecords ?? []
        regionMap = armResp.regionMap ?? [:]
        myRecords = myResp
    }

    // MARK: - Helpers

    private func regionName(_ r: ArmRegionRecord) -> String {
        if let code = r.region, let name = regionMap[code] { return name }
        return r.regionName ?? r.region ?? "—"
    }

    private func continent(of code: String) -> ContinentFilter {
        if code.hasPrefix("ap-") { return .asia }
        if code.hasPrefix("eu-") || code.hasPrefix("uk-") || code.hasPrefix("il-") { return .europe }
        if code.hasPrefix("us-") || code.hasPrefix("ca-") || code.hasPrefix("mx-") { return .northAmerica }
        if code.hasPrefix("sa-") { return .southAmerica }
        if code.hasPrefix("me-") || code.hasPrefix("af-") { return .meAfrica }
        return .all
    }

    private var lastUpdateLabel: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        return fmt.string(from: Date())
    }
}

// MARK: - Row

private struct ArmRecordRow: View {
    let record: ArmRegionRecord
    let regionDisplayName: String
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            statusBadge
                .frame(width: 80, alignment: .leading)

            Text(record.region ?? "—")
                .font(.system(.callout, design: .monospaced))
                .lineLimit(1)
                .frame(width: 170, alignment: .leading)

            Text(regionDisplayName)
                .font(.callout)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(record.architectureType ?? "—")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 90, alignment: .leading)

            Text(shortDate(record.openTime))
                .font(.caption).foregroundColor(.secondary)
                .frame(width: 120, alignment: .leading)

            Text("\(record.openCount ?? 0)")
                .font(.caption.bold())
                .foregroundColor(record.isOpen ? .green : .secondary)
                .frame(width: 70, alignment: .center)

            Text("\(record.monthlyOpenCount ?? 0)")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .center)

            Text(shortDate(record.lastNotifyTime))
                .font(.caption).foregroundColor(.secondary)
                .frame(width: 120, alignment: .leading)
        }
        .padding(.vertical, 7).padding(.horizontal, 16)
        .background(isHovered ? Color.accentColor.opacity(0.07) : Color.clear)
        .onHover { isHovered = $0 }
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(record.isOpen ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 7, height: 7)
            Text(record.isOpen ? "已放货" : "未放货")
                .font(.caption.weight(.medium))
                .foregroundColor(record.isOpen ? .green : .secondary)
        }
    }

    private func shortDate(_ str: String?) -> String {
        guard let s = str, !s.isEmpty else { return "—" }
        return String(s.prefix(10))
    }
}

// MARK: - Skeleton

private struct ArmSkeletonRow: View {
    @State private var opacity: Double = 0.4
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(width: 60, height: 14)
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(width: 140, height: 14)
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(maxWidth: .infinity, minHeight: 14, maxHeight: 14)
            RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity)).frame(width: 80, height: 14)
        }
        .padding(.vertical, 10).padding(.horizontal, 16)
        .onAppear {
            withAnimation(Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                opacity = 0.12
            }
        }
    }
}
