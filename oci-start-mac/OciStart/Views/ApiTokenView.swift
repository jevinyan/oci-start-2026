import SwiftUI
import AppKit

struct ApiTokenView: View {
    @EnvironmentObject var appState: AppState

    @State private var tokenName: String = ""
    @State private var expirationDays: Int = 30
    @State private var tokenDescription: String = ""
    @State private var showFullToken = false
    @State private var showRevokeAlert = false
    @State private var isGenerating = false
    @State private var newlyGeneratedToken: String?

    private let expiryOptions = [7, 30, 90, 180, 365]
    private var status: ApiTokenStatus? { appState.apiTokenStatus }
    private var hasToken: Bool { status?.hasToken == true || (status?.token != nil && !(status?.token?.isEmpty ?? true)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                // Token status card
                if hasToken, let s = status {
                    tokenStatusCard(s)
                }

                // Newly generated token display
                if let tok = newlyGeneratedToken {
                    generatedTokenCard(tok)
                }

                // Configuration form
                configFormCard

                // Docs links
                docsCard

                Spacer(minLength: 20)
            }
            .padding(24)
        }
        .navigationTitle("API Token 管理")
        .toolbar {
            ToolbarItem {
                Button { Task { await appState.loadApiTokenStatus() } } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
            }
        }
        .alert(isPresented: $showRevokeAlert) {
            Alert(
                title: Text("确认撤销"),
                message: Text("Token 撤销后所有依赖该 Token 的 API 调用将失效，无法恢复。"),
                primaryButton: .destructive(Text("撤销")) {
                    newlyGeneratedToken = nil
                    Task { await appState.revokeApiToken() }
                },
                secondaryButton: .cancel()
            )
        }
        .onAppear {
            Task { await appState.loadApiTokenStatus() }
        }
    }

    // MARK: - Token Status Card

    private func tokenStatusCard(_ s: ApiTokenStatus) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(s.enabled == true ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(s.enabled == true ? "已启用" : "未启用")
                        .font(.callout.weight(.medium))
                    Spacer()
                    Button("撤销 Token") { showRevokeAlert = true }
                        .foregroundColor(.red)
                        .buttonStyle(.plain)
                        .font(.caption)
                }

                Divider()

                if let name = s.tokenName, !name.isEmpty {
                    infoRow(label: "名称", value: name)
                }
                if let created = s.createdAt {
                    infoRow(label: "创建时间", value: String(created.prefix(10)))
                }
                if let expiresAt = s.expiresAt, !expiresAt.isEmpty {
                    infoRow(label: "过期时间", value: String(expiresAt.prefix(10)))
                }
                if let days = s.daysUntilExpiration {
                    HStack {
                        Text("剩余天数").font(.caption).foregroundColor(.secondary).frame(width: 70, alignment: .leading)
                        Text("\(days) 天")
                            .font(.caption.weight(.medium))
                            .foregroundColor(days <= 7 ? .red : days <= 30 ? .orange : .primary)
                    }
                }
                if let desc = s.description, !desc.isEmpty {
                    infoRow(label: "描述", value: desc)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("Token 状态", systemImage: "key.fill")
        }
    }

    // MARK: - Generated Token Display Card

    private func generatedTokenCard(_ token: String) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    Text("请立即复制保存，此 Token 仅显示一次").font(.caption.weight(.medium)).foregroundColor(.orange)
                }

                HStack(spacing: 8) {
                    Text(showFullToken ? token : maskToken(token))
                        .font(.system(.callout, design: .monospaced))
                        .lineLimit(3)
                    Spacer()
                    Button { showFullToken.toggle() } label: {
                        Image(systemName: showFullToken ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.plain)
                    .help(showFullToken ? "隐藏" : "显示")

                    Button { copyToken(token) } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(10)
                .background(Color(NSColor.windowBackgroundColor))
                .cornerRadius(6)
            }
            .padding(8)
        } label: {
            Label("新生成的 Token", systemImage: "checkmark.seal.fill").foregroundColor(.green)
        }
    }

    // MARK: - Config Form Card

    private var configFormCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Token 名称").font(.caption.weight(.medium)).foregroundColor(.secondary)
                    TextField("例如：my-app-token", text: $tokenName)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("有效期").font(.caption.weight(.medium)).foregroundColor(.secondary)
                    Picker("", selection: $expirationDays) {
                        ForEach(expiryOptions, id: \.self) { d in
                            Text("\(d) 天").tag(d)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("描述（可选）").font(.caption.weight(.medium)).foregroundColor(.secondary)
                    TextEditor(text: $tokenDescription)
                        .font(.body)
                        .frame(height: 72)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(NSColor.separatorColor), lineWidth: 1))
                }

                HStack(spacing: 12) {
                    Button {
                        Task { await doGenerate() }
                    } label: {
                        if isGenerating {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text(hasToken ? "重新生成 Token" : "生成 Token")
                        }
                    }
                    .buttonStyle(ProminentButton())
                    .disabled(isGenerating)

                    Text("生成后请妥善保管，用于 Open API 调用时在请求头传递 Authorization: Bearer <token>")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(8)
        } label: {
            Label(hasToken ? "重新生成" : "生成 Token", systemImage: "plus.circle")
        }
    }

    // MARK: - Docs Card

    private var docsCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("使用示例").font(.caption.weight(.medium))
                Text("""
curl -H "Authorization: Bearer <your-token>" \\
     \(appState.serverURL)/oci-start/open-api/v1/storage/buckets
""")
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.secondary)
                .padding(8)
                .background(Color(NSColor.windowBackgroundColor))
                .cornerRadius(6)
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 16) {
                    Link(destination: URL(string: "\(appState.serverURL)/swagger-ui.html") ?? URL(string: "about:blank")!) {
                        Label("Swagger UI", systemImage: "doc.text.magnifyingglass").font(.caption)
                    }
                    Link(destination: URL(string: "\(appState.serverURL)/v3/api-docs") ?? URL(string: "about:blank")!) {
                        Label("OpenAPI JSON", systemImage: "curlybraces").font(.caption)
                    }
                }
            }
            .padding(8)
        } label: {
            Label("API 文档", systemImage: "doc.text")
        }
    }

    // MARK: - Helpers

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(.secondary).frame(width: 70, alignment: .leading)
            Text(value).font(.caption)
        }
    }

    private func doGenerate() async {
        isGenerating = true
        defer { isGenerating = false }
        await appState.generateApiToken(
            tokenName: tokenName.isEmpty ? "mac-client" : tokenName,
            expirationDays: expirationDays,
            description: tokenDescription
        )
        newlyGeneratedToken = appState.apiTokenStatus?.token
        showFullToken = false
    }

    private func maskToken(_ token: String) -> String {
        guard token.count > 8 else { return "****" }
        return String(token.prefix(6)) + "****" + String(token.suffix(4))
    }

    private func copyToken(_ token: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(token, forType: .string)
        appState.showToast("Token 已复制")
    }
}
