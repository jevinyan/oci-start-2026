import SwiftUI

struct TenantRegionListView: View {
    @EnvironmentObject var appState: AppState

    @State private var details: [TenantDetail] = []
    @State private var isLoading = true
    @State private var syncingIds: Set<Int64> = []
    @State private var searchText = ""

    private var filtered: [TenantDetail] {
        guard !searchText.isEmpty else { return details }
        return details.filter {
            ($0.displayName).localizedCaseInsensitiveContains(searchText) ||
            ($0.region ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if isLoading {
                loadingView
            } else if filtered.isEmpty {
                emptyState
            } else {
                tableHeader
                Divider()
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filtered) { tenant in
                            tenantRow(tenant)
                            Divider().opacity(0.5)
                        }
                    }
                }
            }
        }
        .onAppear { Task { await load() } }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse").font(.title2).foregroundColor(.accentColor)
            Text("租户区域列表").font(.title2.bold())
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundColor(.secondary)
                TextField("搜索…", text: $searchText).font(.system(size: 13)).frame(width: 160).textFieldStyle(.plain)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Color.primary.opacity(0.06))
            .cornerRadius(8)
            Button { Task { await load() } } label: {
                Image(systemName: "arrow.clockwise")
            }.buttonStyle(.bordered)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }

    // MARK: - Table header

    private var tableHeader: some View {
        HStack(spacing: 0) {
            headerCell("租户名称", width: nil)
            headerCell("云类型", width: 80)
            headerCell("主区域", width: 140)
            headerCell("家区域", width: 80)
            headerCell("开机任务", width: 100)
            headerCell("同步状态", width: 100)
            headerCell("操作", width: 80)
        }
        .padding(.horizontal, 16)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private func headerCell(_ text: String, width: CGFloat?) -> some View {
        Text(text)
            .font(.caption.bold())
            .foregroundColor(.secondary)
            .frame(maxWidth: width ?? .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }

    // MARK: - Tenant row

    private func tenantRow(_ t: TenantDetail) -> some View {
        HStack(spacing: 0) {
            Text(t.displayName).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).lineLimit(1)
            cloudBadge(t.cloudType).frame(width: 80, alignment: .leading)
            Text(t.region ?? "—").font(.caption).foregroundColor(.secondary).frame(width: 140, alignment: .leading).lineLimit(1)
            homeRegionBadge(t.isHomeRegion).frame(width: 80, alignment: .leading)
            bootFlagBadge(t.openBootFlag).frame(width: 100, alignment: .leading)
            syncBadge(t.apiSynced).frame(width: 100, alignment: .leading)
            syncButton(t).frame(width: 80, alignment: .leading)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func cloudBadge(_ type: Int?) -> some View {
        let (label, color): (String, Color) = {
            switch type {
            case 1: return ("OCI", Color(hex: "#E95420"))
            case 2: return ("GCP", Color(hex: "#4285F4"))
            case 3: return ("Azure", Color(hex: "#0078D4"))
            case 4: return ("AWS", Color(hex: "#FF9900"))
            default: return ("OCI", Color(hex: "#E95420"))
            }
        }()
        return Text(label)
            .font(.caption.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .cornerRadius(6)
    }

    private func homeRegionBadge(_ isHome: Bool?) -> some View {
        if isHome == true {
            return AnyView(
                HStack(spacing: 3) {
                    Image(systemName: "house.fill").font(.caption2).foregroundColor(.green)
                    Text("是").font(.caption).foregroundColor(.green)
                }
            )
        } else {
            return AnyView(Text("否").font(.caption).foregroundColor(.secondary))
        }
    }

    private func bootFlagBadge(_ flag: Bool?) -> some View {
        if flag == true {
            return AnyView(
                Text("运行中").font(.caption)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.green.opacity(0.15))
                    .foregroundColor(.green)
                    .cornerRadius(6)
            )
        } else {
            return AnyView(
                Text("无任务").font(.caption)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.12))
                    .foregroundColor(.secondary)
                    .cornerRadius(6)
            )
        }
    }

    private func syncBadge(_ synced: Bool?) -> some View {
        if synced == true {
            return AnyView(
                HStack(spacing: 3) {
                    Image(systemName: "checkmark.circle.fill").font(.caption2).foregroundColor(.green)
                    Text("已同步").font(.caption).foregroundColor(.green)
                }
            )
        } else {
            return AnyView(
                HStack(spacing: 3) {
                    Image(systemName: "xmark.circle.fill").font(.caption2).foregroundColor(.orange)
                    Text("未同步").font(.caption).foregroundColor(.orange)
                }
            )
        }
    }

    private func syncButton(_ t: TenantDetail) -> some View {
        let isSyncing = syncingIds.contains(t.id)
        return Button {
            Task { await syncTenant(t) }
        } label: {
            if isSyncing {
                ProgressView().scaleEffect(0.7)
            } else {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 13))
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .disabled(isSyncing)
    }

    // MARK: - States

    private var loadingView: some View {
        VStack(spacing: 16) {
            ForEach(0..<8, id: \.self) { _ in
                HStack(spacing: 12) {
                    SkeletonItem(width: 160, height: 16)
                    SkeletonItem(width: 60, height: 16)
                    SkeletonItem(width: 100, height: 16)
                    Spacer()
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.top, 20)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "mappin.slash").font(.system(size: 48)).foregroundColor(.secondary)
            Text(searchText.isEmpty ? "暂无租户数据" : "无匹配结果").font(.headline).foregroundColor(.secondary)
            if !searchText.isEmpty {
                Button("清除搜索") { searchText = "" }.buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        details = (try? await appState.network.getTenantDetails(baseURL: appState.serverURL)) ?? []
    }

    private func syncTenant(_ t: TenantDetail) async {
        syncingIds.insert(t.id)
        defer { syncingIds.remove(t.id) }
        do {
            let r = try await appState.network.syncTenant(baseURL: appState.serverURL, tenantId: t.id)
            appState.showToast(r.message ?? "同步成功")
            await load()
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}

private struct SkeletonItem: View {
    let width: CGFloat; let height: CGFloat
    @State private var opacity: Double = 0.35
    var body: some View {
        RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(opacity))
            .frame(width: width, height: height)
            .onAppear {
                withAnimation(Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    opacity = 0.12
                }
            }
    }
}
