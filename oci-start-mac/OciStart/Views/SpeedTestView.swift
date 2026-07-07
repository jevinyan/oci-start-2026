import SwiftUI

private struct SpeedNode: Identifiable {
    var id: String { endpoint.code }
    let endpoint: OracleEndpoint
    var latency: Int? = nil   // nil=pending, -1=timeout, >=0=ms
    var isRunning = false

    var latencyText: String {
        guard let ms = latency else { return "—" }
        return ms < 0 ? "timeout" : "\(ms)"
    }

    var speedColor: Color {
        guard let ms = latency, ms >= 0 else { return .secondary }
        if ms < 150 { return .green }
        if ms < 300 { return Color(hex: "#F59E0B") }
        return .red
    }

    var progressFraction: Double {
        guard let ms = latency, ms >= 0 else { return 0 }
        return max(0.05, 1.0 - Double(ms) / 500.0)
    }
}

struct SpeedTestView: View {
    @EnvironmentObject var appState: AppState

    @State private var nodes: [SpeedNode] = []
    @State private var clientIP = "检测中…"
    @State private var bestNode: SpeedNode? = nil
    @State private var avgLatency: Int? = nil
    @State private var top5: [SpeedNode] = []
    @State private var isTesting = false
    @State private var isLoadingData = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                summaryCards
                if !top5.isEmpty { rankSection }
                controlBar
                if isLoadingData {
                    skeletonGrid
                } else if nodes.isEmpty {
                    emptyState
                } else {
                    regionGrid
                }
            }
            .padding(20)
        }
        .onAppear { Task { await loadData() } }
    }

    // MARK: - Summary cards

    private var summaryCards: some View {
        HStack(spacing: 14) {
            summaryCard(label: "当前 IP", value: clientIP, icon: "network", color: .accentColor)
            summaryCard(
                label: "最快区域",
                value: bestNode.map { "\($0.endpoint.simpleName ?? $0.endpoint.code) (\($0.latency ?? 0) ms)" } ?? "--",
                icon: "trophy.fill", color: .yellow
            )
            summaryCard(label: "平均延迟", value: avgLatency.map { "\($0) ms" } ?? "--",
                        icon: "stopwatch.fill", color: .green)
        }
    }

    private func summaryCard(label: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.title2).foregroundColor(color).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.footnote).foregroundColor(.secondary)
                Text(value).font(.headline).lineLimit(1)
            }
            Spacer()
        }
        .padding(14)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
    }

    // MARK: - Top 5 rank

    private var rankSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "medal.fill").foregroundColor(.green)
                Text("最快 5 区域").font(.headline)
            }
            HStack(spacing: 8) {
                ForEach(top5) { node in
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill").font(.caption2).foregroundColor(.green)
                        Text(node.endpoint.simpleName ?? node.endpoint.code).font(.caption)
                        Text("\(node.latency ?? 0) ms").font(.caption.bold()).foregroundColor(.green)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.green.opacity(0.12))
                    .cornerRadius(20)
                }
            }
        }
        .padding(14)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
    }

    // MARK: - Control bar

    private var controlBar: some View {
        HStack {
            Button {
                Task { await runSpeedTest() }
            } label: {
                HStack(spacing: 6) {
                    if isTesting {
                        ProgressView().scaleEffect(0.8)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(isTesting ? "测试中…" : "开始测速").fontWeight(.semibold)
                }
                .frame(minWidth: 130)
            }
            .buttonStyle(ProminentButton())
            .disabled(isTesting || nodes.isEmpty)
            Spacer()
        }
    }

    // MARK: - Region grid

    private var regionGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
            ForEach(nodes) { node in
                regionCard(node: node)
            }
        }
    }

    private func regionCard(node: SpeedNode) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(node.endpoint.simpleName ?? node.endpoint.code)
                    .font(.subheadline.bold()).lineLimit(1)
                Spacer()
                Text(node.endpoint.code).font(.caption2).foregroundColor(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                if node.isRunning {
                    ProgressView().scaleEffect(0.75)
                } else {
                    Text(node.latencyText)
                        .font(.title2.bold())
                        .foregroundColor(node.speedColor)
                    if let ms = node.latency, ms >= 0 {
                        Text("ms").font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(height: 5)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(node.speedColor)
                        .frame(width: geo.size.width * node.progressFraction, height: 5)
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: node.progressFraction)
                }
            }
            .frame(height: 5)
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(node.isRunning ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1.5)
        )
    }

    // MARK: - Skeleton

    private var skeletonGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
            ForEach(0..<16, id: \.self) { _ in
                SkeletonBlock(height: 80)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "globe.slash").font(.system(size: 48)).foregroundColor(.secondary)
            Text("暂无区域节点").font(.headline).foregroundColor(.secondary)
            Button("重新加载") { Task { await loadData() } }.buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity).padding(60)
    }

    // MARK: - Data

    private func loadData() async {
        isLoadingData = true
        defer { isLoadingData = false }
        async let epTask = appState.network.getOracleEndpoints(baseURL: appState.serverURL)
        async let ipTask = appState.network.getCurrentIp(baseURL: appState.serverURL)
        let eps = (try? await epTask) ?? []
        let ip = (try? await ipTask) ?? "—"
        clientIP = ip.replacingOccurrences(of: "_", with: ".")
        nodes = eps.filter { $0.endpoint != nil }.map { SpeedNode(endpoint: $0) }
        if !nodes.isEmpty { await runSpeedTest() }
    }

    @MainActor private func runSpeedTest() async {
        guard !isTesting else { return }
        isTesting = true
        defer { isTesting = false }
        for i in nodes.indices { nodes[i].latency = nil; nodes[i].isRunning = false }
        bestNode = nil; avgLatency = nil; top5 = []

        let targets: [(Int, URL)] = nodes.enumerated().compactMap { idx, n in
            guard let s = n.endpoint.endpoint, let u = URL(string: s) else { return nil }
            return (idx, u)
        }
        for idx in targets.map(\.0) { nodes[idx].isRunning = true }

        var pingResults: [(Int, Int)] = []
        await withTaskGroup(of: (Int, Int).self) { group in
            for (idx, url) in targets {
                group.addTask { return (idx, await SpeedTestView.ping(url: url)) }
            }
            for await result in group { pingResults.append(result) }
        }

        var totalMs = 0; var successCount = 0
        for (idx, ms) in pingResults {
            nodes[idx].isRunning = false
            nodes[idx].latency = ms
            if ms >= 0 {
                totalMs += ms; successCount += 1
                avgLatency = totalMs / successCount
                let sorted = nodes.filter { ($0.latency ?? -1) >= 0 }.sorted { $0.latency! < $1.latency! }
                top5 = Array(sorted.prefix(5))
                bestNode = sorted.first
            }
        }
    }

    nonisolated static func ping(url: URL) async -> Int {
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 5
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        let session = URLSession(configuration: config)
        let start = CFAbsoluteTimeGetCurrent()
        do {
            _ = try await session.compatData(for: req)
            return Int((CFAbsoluteTimeGetCurrent() - start) * 1000)
        } catch {
            return -1
        }
    }
}

// MARK: - Skeleton helper
private struct SkeletonBlock: View {
    let height: CGFloat
    @State private var opacity: Double = 0.4
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color.secondary.opacity(opacity))
            .frame(height: height)
            .onAppear {
                withAnimation(Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    opacity = 0.15
                }
            }
    }
}
