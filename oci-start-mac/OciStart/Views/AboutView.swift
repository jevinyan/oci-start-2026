import SwiftUI

struct AboutView: View {
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject var appState: AppState

    @State private var versionInfo: VersionCheckResult? = nil
    @State private var copied = false

    private let usdtAddress = "TRC20: (联系作者获取)"
    private let githubURL   = "https://github.com/doubleDimple/oci-start"
    private let telegramURL = "https://t.me/oci_start"
    private let releaseURL  = "https://github.com/doubleDimple/oci-start/releases"

    private var textColor:  Color { scheme == .dark ? Color(hex: "cdd9e5") : Color(hex: "111827") }
    private var mutedColor: Color { scheme == .dark ? Color(hex: "768390") : Color(hex: "6B7280") }
    private var lineColor:  Color { scheme == .dark ? Color(hex: "31363d") : Color(hex: "E5E7EB") }
    private var cardBg:     Color { scheme == .dark ? Color(hex: "2a2f35") : Color(hex: "F3F4F6") }
    private var accentBg:   Color { scheme == .dark ? Color(hex: "4d9eff") : Color(hex: "111827") }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Spacer()
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(mutedColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 0)

            ScrollView {
                VStack(spacing: 24) {
                    // Brand section
                    VStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(accentBg)
                                .frame(width: 64, height: 64)
                            Text("OS")
                                .font(.system(size: 26, weight: .black))
                                .foregroundColor(.white)
                        }
                        Text("OCI-START")
                            .font(.system(size: 22, weight: .black))
                            .foregroundColor(textColor)
                        Text("by doubleDimple")
                            .font(.system(size: 13))
                            .foregroundColor(mutedColor)

                        // Version info
                        HStack(spacing: 12) {
                            versionBadge(label: "当前版本", value: versionInfo?.currentVersion ?? "v1.0.0", color: .secondary)
                            if let latest = versionInfo?.latestVersion {
                                versionBadge(label: "最新版本", value: latest,
                                             color: (versionInfo?.hasNewVersion ?? false) ? .orange : .green)
                            }
                        }
                    }

                    // Links
                    VStack(spacing: 1) {
                        linkRow(icon: "chevron.left.forwardslash.chevron.right",
                                label: "GitHub 仓库", url: githubURL)
                        lineColor.frame(height: 1).padding(.horizontal, 16)
                        linkRow(icon: "paperplane.fill",
                                label: "Telegram 群组", url: telegramURL)
                        lineColor.frame(height: 1).padding(.horizontal, 16)
                        linkRow(icon: "doc.text.fill",
                                label: "更新日志", url: releaseURL)
                    }
                    .background(cardBg)
                    .cornerRadius(12)

                    // Donate section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("支持作者")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(mutedColor)
                            .padding(.horizontal, 4)

                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: "qrcode")
                                    .foregroundColor(.green)
                                Text("微信赞赏")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(textColor)
                                Spacer()
                                Text("扫描二维码")
                                    .font(.system(size: 12))
                                    .foregroundColor(mutedColor)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            lineColor.frame(height: 1)

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: "bitcoinsign.circle.fill")
                                        .foregroundColor(.orange)
                                    Text("USDT (TRC20)")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(textColor)
                                    Spacer()
                                }
                                HStack {
                                    Text(usdtAddress)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(mutedColor)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Button(action: {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(usdtAddress, forType: .string)
                                        copied = true
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                                    }) {
                                        Text(copied ? "已复制" : "复制")
                                            .font(.system(size: 11))
                                            .foregroundColor(copied ? .green : .accentColor)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                        }
                        .background(cardBg)
                        .cornerRadius(12)
                    }

                    // Copyright
                    Text("© 2025 doubleDimple · MIT License")
                        .font(.system(size: 11))
                        .foregroundColor(mutedColor)
                }
                .padding(24)
            }
        }
        .frame(width: 400, height: 560)
        .onAppear { Task { await loadVersion() } }
    }

    private func versionBadge(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(mutedColor)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(color == .secondary ? textColor : color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(cardBg)
        .cornerRadius(10)
    }

    private func linkRow(icon: String, label: String, url: String) -> some View {
        Button(action: {
            if let u = URL(string: url) { NSWorkspace.shared.open(u) }
        }) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(.accentColor)
                    .frame(width: 20)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(textColor)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11))
                    .foregroundColor(mutedColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }

    private func loadVersion() async {
        versionInfo = try? await appState.network.checkVersion(baseURL: appState.serverURL)
    }
}
