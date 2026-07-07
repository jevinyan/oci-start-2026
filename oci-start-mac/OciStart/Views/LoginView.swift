import SwiftUI
import AppKit

// MARK: - macOS Native Input Style（无下划线，圆角系统配色）

struct MacInputStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(NSColor.controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.13), lineWidth: 1)
            )
    }
}

// MARK: - Mouse Tracker (NSTrackingArea based, macOS 11+)

private class _TrackingNSView: NSView {
    var onMove: ((CGPoint) -> Void)?
    var onExit: (() -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTrackingAreas()
    }

    override func updateTrackingAreas() {
        for a in trackingAreas { removeTrackingArea(a) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
            owner: self, userInfo: nil
        ))
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        onMove?(CGPoint(x: pt.x, y: bounds.height - pt.y))
    }

    override func mouseExited(with event: NSEvent) { onExit?() }
}

private struct MouseTracker: NSViewRepresentable {
    @Binding var position: CGPoint?

    func makeNSView(context: Context) -> _TrackingNSView {
        let v = _TrackingNSView()
        v.onMove = { p in DispatchQueue.main.async { position = p } }
        v.onExit = { DispatchQueue.main.async { position = nil } }
        return v
    }
    func updateNSView(_ v: _TrackingNSView, context: Context) {}
}

// MARK: - Hero Panel

private struct HeroPanel: View {
    @Environment(\.colorScheme) private var scheme
    @State private var mouse: CGPoint? = nil

    var body: some View {
        (scheme == .dark ? Color(hex: "1e2124") : Color(hex: "F3F4F6"))
            .overlay(
                GeometryReader { geo in
                    ZStack {
                        MouseTracker(position: $mouse)
                        HeroDrawing(size: geo.size, mouse: mouse)
                            .allowsHitTesting(false)
                    }
                }
                .padding(44)
            )
    }
}

// MARK: - Hero Drawing

private struct HeroDrawing: View {
    let size: CGSize
    let mouse: CGPoint?

    private var scale: CGFloat { min(size.width / 520, size.height / 520) }
    private var ox: CGFloat { (size.width  - 520 * scale) / 2 }
    private var oy: CGFloat { (size.height - 520 * scale) / 2 }

    private func sx(_ x: CGFloat) -> CGFloat { x * scale + ox }
    private func sy(_ y: CGFloat) -> CGFloat { y * scale + oy }
    private func s(_ v: CGFloat) -> CGFloat { v * scale }

    private func pupilOffset(bx: CGFloat, by: CGFloat, maxD: CGFloat) -> CGSize {
        guard let m = mouse else { return .zero }
        let svgX = (m.x - ox) / scale
        let svgY = (m.y - oy) / scale
        let dx = svgX - bx, dy = svgY - by
        let d = sqrt(dx*dx + dy*dy)
        guard d > 0.5 else { return .zero }
        let t = min(maxD, d) / d
        return CGSize(width: dx * t * scale, height: dy * t * scale)
    }

    // ── Per-character sub-views ──────────────────────────────────

    @ViewBuilder private var purpleRobot: some View {
        RoundedRectangle(cornerRadius: s(18))
            .fill(Color(hex: "5B3DF6"))
            .frame(width: s(170), height: s(260))
            .position(x: sx(160) + s(85), y: sy(130) + s(130))
        Circle().fill(Color.white).frame(width: s(28), height: s(28))
            .position(x: sx(215), y: sy(198))
        Circle().fill(Color.white).frame(width: s(28), height: s(28))
            .position(x: sx(275), y: sy(198))
        let p1 = pupilOffset(bx: 215, by: 198, maxD: 6)
        Circle().fill(Color(hex: "111827")).frame(width: s(11), height: s(11))
            .position(x: sx(215) + p1.width, y: sy(198) + p1.height)
        Circle().fill(Color(hex: "111827")).frame(width: s(11), height: s(11))
            .position(x: sx(275) + p1.width, y: sy(198) + p1.height)
        Path { p in
            p.move(to: CGPoint(x: sx(232), y: sy(230)))
            p.addCurve(to: CGPoint(x: sx(274), y: sy(230)),
                       control1: CGPoint(x: sx(246), y: sy(240)),
                       control2: CGPoint(x: sx(260), y: sy(240)))
        }
        .stroke(Color(hex: "111827"), style: StrokeStyle(lineWidth: s(8), lineCap: .round))
    }

    @ViewBuilder private var darkRobot: some View {
        RoundedRectangle(cornerRadius: s(16))
            .fill(Color(hex: "111827"))
            .frame(width: s(70), height: s(215))
            .position(x: sx(320) + s(35), y: sy(175) + s(107.5))
        Circle().fill(Color.white).frame(width: s(20), height: s(20))
            .position(x: sx(342), y: sy(230))
        Circle().fill(Color.white).frame(width: s(20), height: s(20))
            .position(x: sx(368), y: sy(230))
        let p2 = pupilOffset(bx: 342, by: 230, maxD: 5)
        Circle().fill(Color(hex: "111827")).frame(width: s(8), height: s(8))
            .position(x: sx(342) + p2.width, y: sy(230) + p2.height)
        Circle().fill(Color(hex: "111827")).frame(width: s(8), height: s(8))
            .position(x: sx(368) + p2.width, y: sy(230) + p2.height)
    }

    @ViewBuilder private var yellowArm: some View {
        RoundedRectangle(cornerRadius: s(44))
            .fill(Color(hex: "F4C21A"))
            .frame(width: s(108), height: s(190))
            .position(x: sx(396) + s(54), y: sy(220) + s(95))
        Path { p in
            p.move(to:    CGPoint(x: sx(434), y: sy(270)))
            p.addLine(to: CGPoint(x: sx(486), y: sy(270)))
        }
        .stroke(Color(hex: "111827"), style: StrokeStyle(lineWidth: s(8), lineCap: .round))
    }

    @ViewBuilder private var orangeCreature: some View {
        Path { p in
            p.move(to: CGPoint(x: sx(70), y: sy(410)))
            p.addCurve(to: CGPoint(x: sx(230), y: sy(250)),
                       control1: CGPoint(x: sx(70),  y: sy(320)),
                       control2: CGPoint(x: sx(140), y: sy(250)))
            p.addCurve(to: CGPoint(x: sx(390), y: sy(410)),
                       control1: CGPoint(x: sx(320), y: sy(250)),
                       control2: CGPoint(x: sx(390), y: sy(320)))
            p.closeSubpath()
        }
        .fill(Color(hex: "FF7A3B"))
        Circle().fill(Color.white).frame(width: s(32), height: s(32))
            .position(x: sx(160), y: sy(332))
        Circle().fill(Color.white).frame(width: s(32), height: s(32))
            .position(x: sx(220), y: sy(332))
        let p3 = pupilOffset(bx: 160, by: 332, maxD: 6)
        Circle().fill(Color(hex: "111827")).frame(width: s(12), height: s(12))
            .position(x: sx(160) + p3.width, y: sy(332) + p3.height)
        Circle().fill(Color(hex: "111827")).frame(width: s(12), height: s(12))
            .position(x: sx(220) + p3.width, y: sy(332) + p3.height)
        Path { p in
            p.move(to: CGPoint(x: sx(170), y: sy(368)))
            p.addCurve(to: CGPoint(x: sx(226), y: sy(368)),
                       control1: CGPoint(x: sx(186), y: sy(386)),
                       control2: CGPoint(x: sx(210), y: sy(386)))
        }
        .stroke(Color(hex: "111827"), style: StrokeStyle(lineWidth: s(10), lineCap: .round))
    }

    @ViewBuilder private var ociBuddy: some View {
        RoundedRectangle(cornerRadius: s(20))
            .fill(Color(hex: "111827").opacity(0.92))
            .frame(width: s(140), height: s(60))
            .position(x: sx(10) + s(70), y: sy(350) + s(30))
        Circle().fill(Color.white).frame(width: s(24), height: s(24))
            .position(x: sx(62), y: sy(372))
        Circle().fill(Color.white).frame(width: s(24), height: s(24))
            .position(x: sx(98), y: sy(372))
        let p4 = pupilOffset(bx: 62, by: 372, maxD: 8)
        Circle().fill(Color(hex: "111827")).frame(width: s(11), height: s(11))
            .position(x: sx(62) + p4.width, y: sy(372) + p4.height)
        Circle().fill(Color(hex: "111827")).frame(width: s(11), height: s(11))
            .position(x: sx(98) + p4.width, y: sy(372) + p4.height)
        Text("oci-start")
            .font(.system(size: s(15), weight: .black))
            .foregroundColor(.white)
            .position(x: sx(80), y: sy(398))
    }

    @ViewBuilder private var decoLines: some View {
        Path { p in
            p.move(to:    CGPoint(x: sx(62), y: sy(118)))
            p.addLine(to: CGPoint(x: sx(98), y: sy(94)))
        }
        .stroke(Color(hex: "111827").opacity(0.22), style: StrokeStyle(lineWidth: s(8), lineCap: .round))
        Path { p in
            p.move(to:    CGPoint(x: sx(92), y: sy(136)))
            p.addLine(to: CGPoint(x: sx(126), y: sy(112)))
        }
        .stroke(Color(hex: "111827").opacity(0.22), style: StrokeStyle(lineWidth: s(8), lineCap: .round))
    }

    var body: some View {
        ZStack {
            purpleRobot
            darkRobot
            yellowArm
            orangeCreature
            ociBuddy
            decoLines
        }
        .frame(width: size.width, height: size.height)
    }
}

// MARK: - Enums

private enum LoginTab { case login, register }
private enum VerifMethod { case message, mfa }

// MARK: - LoginView

struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var scheme

    // ── Form state ────────────────────────────────────────────────
    @State private var username = ""
    @State private var password = ""
    @State private var verificationCode = ""
    @State private var mfaCode = ""
    @State private var rememberMe = false
    @State private var isLoading = false
    @State private var countdown = 0
    @State private var countdownTimer: Timer?
    @State private var errorMessage: String?
    @State private var selectedTab: LoginTab = .login
    @State private var verifMethod: VerifMethod = .message

    // Register form
    @State private var regUsername = ""
    @State private var regPassword = ""
    @State private var regConfirm  = ""
    @State private var isRegistering = false

    // ── Server flags ──────────────────────────────────────────────
    @State private var messageEnabled = false
    @State private var mfaEnabled     = false
    @State private var allowRegister  = false
    @State private var githubEnabled  = false
    @State private var googleEnabled  = false

    // ── Sheets ────────────────────────────────────────────────────
    @State private var showServerConfig    = false
    @State private var showForgotPassword  = false

    // ── Colors ────────────────────────────────────────────────────
    private var cardColor:       Color { Color(NSColor.windowBackgroundColor) }
    private var lineColor:       Color { Color.primary.opacity(0.08) }
    private var textColor:       Color { .primary }
    private var mutedColor:      Color { .secondary }
    private var accentBg:        Color { .accentColor }
    private var secondaryBg:     Color { Color(NSColor.controlBackgroundColor) }
    private var secondaryBorder: Color { Color.primary.opacity(0.13) }

    var body: some View {
        HStack(spacing: 0) {
            // Left: hero
            HeroPanel()

            // Divider
            lineColor.frame(width: 1)

            // Right: form
            ScrollView(.vertical, showsIndicators: false) {
                formPanel
            }
            .background(cardColor)
        }
        .sheet(isPresented: $showServerConfig) {
            ServerConfigSheet().environmentObject(appState)
        }
        .sheet(isPresented: $showForgotPassword) {
            ForgotPasswordSheet(isPresented: $showForgotPassword)
                .environmentObject(appState)
        }
        .onAppear { Task { await loadConfig() } }
    }

    // MARK: Form Panel

    private var formPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            brandSection
                .padding(.bottom, 28)

            if allowRegister {
                tabGroup
                    .padding(.bottom, 22)
            }

            if selectedTab == .login {
                loginForm
            } else {
                registerForm
            }

            Spacer(minLength: 24)
            serverFooter
        }
        .padding(EdgeInsets(top: 44, leading: 48, bottom: 24, trailing: 48))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Brand

    private var brandSection: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: 34, height: 34)
                Text("OS")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("OCI-START")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.primary)
                Text("Welcome back")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    // MARK: Tab Group（仿系统 Segmented Control）

    private var tabGroup: some View {
        HStack(spacing: 0) {
            tabButton("登录",  tab: .login)
            tabButton("注册", tab: .register)
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(NSColor.controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .fixedSize()
    }

    private func tabButton(_ label: String, tab: LoginTab) -> some View {
        Button(action: { withAnimation(.easeInOut(duration: 0.18)) { selectedTab = tab } }) {
            Text(label)
                .font(.system(size: 13, weight: selectedTab == tab ? .semibold : .regular))
                .foregroundColor(selectedTab == tab ? .primary : .secondary)
                .padding(.horizontal, 18)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(selectedTab == tab
                              ? Color(NSColor.textBackgroundColor)
                              : Color.clear)
                        .shadow(color: selectedTab == tab ? .black.opacity(0.07) : .clear,
                                radius: 2, x: 0, y: 1)
                )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.18), value: selectedTab)
    }

    // MARK: Login Form

    private var loginForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Username
            fieldGroup(label: "用户名") {
                TextField("请输入用户名", text: $username)
                    .textFieldStyle(MacInputStyle())
                    .disabled(isLoading)
            }
            .padding(.bottom, 26)

            // Password
            fieldGroup(label: "密码") {
                SecureField("请输入密码", text: $password)
                    .textFieldStyle(MacInputStyle())
                    .disabled(isLoading)
            }
            .padding(.bottom, 26)

            // Verification method tabs (both enabled)
            if messageEnabled && mfaEnabled {
                fieldGroup(label: "验证方式") {
                    HStack(spacing: 4) {
                        verifTabBtn("消息验证码", method: .message)
                        verifTabBtn("MFA 验证码", method: .mfa)
                    }
                }
                .padding(.bottom, 16)
            }

            // Message verification code
            if messageEnabled && (verifMethod == .message || !mfaEnabled) {
                fieldGroup(label: "验证码") {
                    HStack(spacing: 10) {
                        TextField("请输入验证码", text: $verificationCode)
                            .textFieldStyle(MacInputStyle())
                            .disabled(isLoading)
                        Spacer()
                        sendCodeButton
                    }
                }
                .padding(.bottom, 26)
            }

            // MFA code
            if mfaEnabled && (verifMethod == .mfa || !messageEnabled) {
                fieldGroup(label: "MFA 验证码") {
                    TextField("6 位验证码", text: $mfaCode)
                        .textFieldStyle(MacInputStyle())
                        .disabled(isLoading)
                }
                .padding(.bottom, 26)
            }

            // Error
            if let err = errorMessage {
                Text(err)
                    .font(.system(size: 13))
                    .foregroundColor(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 12)
            }

            // Remember me + forgot password
            HStack {
                Toggle(isOn: $rememberMe) {
                    Text("记住我")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(textColor)
                }
                .toggleStyle(.checkbox)
                Spacer()
                Button("忘记密码") { showForgotPassword = true }
                    .buttonStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundColor(mutedColor)
            }
            .padding(.bottom, 28)

            // Login button
            loginButton
                .padding(.bottom, githubEnabled || googleEnabled ? 14 : 0)

            // OAuth buttons
            if githubEnabled || googleEnabled {
                oauthRow
            }
        }
    }

    // MARK: Register Form

    private var registerForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            fieldGroup(label: "用户名") {
                TextField("请输入用户名", text: $regUsername)
                    .textFieldStyle(MacInputStyle())
                    .disabled(isRegistering)
            }
            .padding(.bottom, 26)

            fieldGroup(label: "密码") {
                SecureField("请输入密码", text: $regPassword)
                    .textFieldStyle(MacInputStyle())
                    .disabled(isRegistering)
            }
            .padding(.bottom, 26)

            fieldGroup(label: "确认密码") {
                SecureField("再次输入密码", text: $regConfirm)
                    .textFieldStyle(MacInputStyle())
                    .disabled(isRegistering)
            }
            .padding(.bottom, 28)

            Button(action: { Task { await doRegister() } }) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(accentBg)
                    if isRegistering {
                        HStack(spacing: 8) {
                            ProgressView().scaleEffect(0.7).colorScheme(.dark)
                            Text("注册中…").foregroundColor(.white)
                                .font(.system(size: 14, weight: .semibold))
                        }
                    } else {
                        Text("注 册").foregroundColor(.white)
                            .font(.system(size: 14, weight: .semibold))
                    }
                }
                .frame(height: 36)
            }
            .buttonStyle(.plain)
            .disabled(isRegistering || regUsername.isEmpty || regPassword.isEmpty || regConfirm.isEmpty)
        }
    }

    // MARK: Sub-components

    private func fieldGroup<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func verifTabBtn(_ label: String, method: VerifMethod) -> some View {
        Button(action: { verifMethod = method }) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(verifMethod == method ? textColor : mutedColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(verifMethod == method
                              ? (scheme == .dark ? Color(hex: "4d9eff").opacity(0.15) : Color(hex: "111827").opacity(0.06))
                              : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private var sendCodeButton: some View {
        Button(action: { Task { await sendCode() } }) {
            Text(countdown > 0 ? "\(countdown)s 后重试" : "发送验证码")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(countdown > 0 ? .secondary : accentBg)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(countdown > 0 ? Color.secondary.opacity(0.3) : accentBg.opacity(0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(countdown > 0 || username.isEmpty)
        .fixedSize()
    }

    private var loginButton: some View {
        Button(action: { Task { await doLogin() } }) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(accentBg)
                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView().scaleEffect(0.7).colorScheme(.dark)
                        Text("登录中…").foregroundColor(.white)
                            .font(.system(size: 14, weight: .semibold))
                    }
                } else {
                    Text("登 录").foregroundColor(.white)
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            .frame(height: 36)
        }
        .buttonStyle(.plain)
        .disabled(isLoading || username.isEmpty || password.isEmpty)
        .keyboardShortcut(.return)
    }

    private var oauthRow: some View {
        HStack(spacing: 14) {
            if githubEnabled {
                oauthButton(label: "GitHub 登录",
                            icon: "g.circle.fill",
                            action: { Task { await oauthLogin(provider: "github") } })
            }
            if googleEnabled {
                oauthButton(label: "Google 登录",
                            icon: "globe",
                            action: { Task { await oauthLogin(provider: "google") } })
            }
        }
    }

    private func oauthButton(label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                Text(label)
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundColor(textColor)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(secondaryBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(secondaryBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var serverFooter: some View {
        HStack(spacing: 4) {
            Image(systemName: "server.rack")
                .font(.system(size: 10))
                .foregroundColor(mutedColor)
            Text(appState.serverURL)
                .font(.system(size: 11))
                .foregroundColor(mutedColor)
                .lineLimit(1)
                .truncationMode(.middle)
            Button("更改") { showServerConfig = true }
                .font(.system(size: 11))
                .foregroundColor(accentBg)
                .buttonStyle(.plain)
        }
    }

    // MARK: - Actions

    private func loadConfig() async {
        async let flags = appState.network.fetchLoginPageFlags(baseURL: appState.serverURL)
        async let cfgResult = appState.network.fetchLoginConfig(baseURL: appState.serverURL)

        let f = await flags
        allowRegister = f.allowRegister
        githubEnabled = f.githubEnabled
        googleEnabled = f.googleEnabled

        if let cfg = try? await cfgResult {
            messageEnabled = cfg.messageEnabled
            mfaEnabled     = cfg.mfaEnabled
        }
    }

    private func sendCode() async {
        guard countdown == 0 else { return }
        do {
            try await appState.network.sendVerificationCode(
                baseURL: appState.serverURL, username: username)
            appState.showToast("验证码已发送")
            await MainActor.run { startCountdown() }
        } catch {
            errorMessage = "发送失败：\(error.localizedDescription)"
        }
    }

    private func startCountdown() {
        countdown = 60
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if self.countdown > 0 { self.countdown -= 1 }
            else { self.countdownTimer?.invalidate(); self.countdownTimer = nil }
        }
    }

    private func doLogin() async {
        guard !isLoading else { return }
        isLoading = true; errorMessage = nil
        defer { isLoading = false }
        do {
            let vc = (messageEnabled && verifMethod == .message) ? verificationCode.nilIfEmpty : nil
            let mc = (mfaEnabled     && (verifMethod == .mfa || !messageEnabled)) ? mfaCode.nilIfEmpty : nil
            try await appState.login(username: username, password: password,
                                     verificationCode: vc, mfaCode: mc)
        } catch {
            withAnimation { errorMessage = error.localizedDescription }
        }
    }

    private func doRegister() async {
        guard !isRegistering else { return }
        guard regPassword == regConfirm else {
            errorMessage = "两次输入的密码不一致"; return
        }
        isRegistering = true; errorMessage = nil
        defer { isRegistering = false }
        do {
            try await appState.network.registerFirstUser(
                baseURL: appState.serverURL,
                username: regUsername, password: regPassword)
            appState.showToast("注册成功，请登录")
            withAnimation { selectedTab = .login }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func oauthLogin(provider: String) async {
        do {
            let urlStr = try await appState.network.fetchOAuthURL(
                baseURL: appState.serverURL, provider: provider)
            if let url = URL(string: urlStr) {
                _ = await MainActor.run { NSWorkspace.shared.open(url) }
            }
        } catch {
            errorMessage = "OAuth 跳转失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - Forgot Password Sheet

struct ForgotPasswordSheet: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var scheme

    @State private var currentStep = 1
    @State private var resetUsername = ""
    @State private var resetCode = ""
    @State private var isSending = false
    @State private var isVerifying = false
    @State private var countdown = 0
    @State private var countdownTimer: Timer?
    @State private var errorMsg: String?

    private var textColor: Color { scheme == .dark ? Color(hex: "cdd9e5") : Color(hex: "111827") }
    private var mutedColor: Color { scheme == .dark ? Color(hex: "768390") : Color(hex: "6B7280") }
    private var lineColor:  Color { scheme == .dark ? Color(hex: "31363d") : Color(hex: "D1D5DB") }
    private var accentBg:   Color { scheme == .dark ? Color(hex: "4d9eff") : Color(hex: "111827") }
    private var cardColor:  Color { scheme == .dark ? Color(hex: "22262b") : .white }
    private var panelColor: Color { scheme == .dark ? Color(hex: "2a2f35").opacity(0.5) : Color(hex: "111827").opacity(0.02) }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Label("重置密码", systemImage: "key.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(textColor)
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(mutedColor)
                        .padding(6)
                        .background(Circle().fill(panelColor))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .background(panelColor)

            lineColor.frame(height: 1)

            // Step indicators
            stepIndicator
                .padding(.vertical, 16)
                .padding(.horizontal, 22)

            lineColor.frame(height: 1)

            // Step content
            Group {
                if currentStep == 1 { step1Content }
                else if currentStep == 2 { step2Content }
                else { step3Content }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)

            lineColor.frame(height: 1)

            // Actions
            HStack(spacing: 14) {
                actionButton(
                    title: currentStep == 3 ? "完成" : "取消",
                    isPrimary: false,
                    action: {
                        if currentStep == 3 { isPresented = false }
                        else { isPresented = false }
                    }
                )
                actionButton(
                    title: currentStep == 1 ? "验证" : (currentStep == 2 ? "下一步" : "去登录"),
                    isPrimary: true,
                    action: { Task { await nextStep() } }
                )
            }
            .padding(18)
            .background(panelColor)
        }
        .background(cardColor)
        .frame(width: 520)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: 0) {
            ForEach([1, 2, 3], id: \.self) { step in
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(step <= currentStep ? accentBg : lineColor)
                            .frame(width: 26, height: 26)
                        if step < currentStep {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Text("\(step)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(step <= currentStep ? .white : mutedColor)
                        }
                    }
                    Text(stepLabel(step))
                        .font(.system(size: 12))
                        .foregroundColor(step == currentStep ? textColor : mutedColor)
                }
                if step < 3 {
                    Rectangle()
                        .fill(step < currentStep ? accentBg : lineColor)
                        .frame(height: 1)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func stepLabel(_ step: Int) -> String {
        switch step {
        case 1: return "验证身份"
        case 2: return "安全确认"
        default: return "完成"
        }
    }

    // MARK: Step Contents

    private var step1Content: some View {
        VStack(alignment: .leading, spacing: 16) {
            infoBox(icon: "info.circle", text: "请输入您的用户名，并通过已绑定的通知渠道获取验证码")

            VStack(alignment: .leading, spacing: 8) {
                Text("用户名")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(textColor)
                TextField("请输入用户名", text: $resetUsername)
                    .textFieldStyle(MacInputStyle())
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("验证码")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(textColor)
                HStack(spacing: 10) {
                    TextField("请输入验证码", text: $resetCode)
                        .textFieldStyle(MacInputStyle())
                    Button(action: { Task { await sendResetCode() } }) {
                        Text(countdown > 0 ? "\(countdown)s 后重试" : (isSending ? "发送中…" : "发送验证码"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(countdown > 0 || isSending ? Color.gray : accentBg))
                    }
                    .buttonStyle(.plain)
                    .disabled(countdown > 0 || isSending || resetUsername.isEmpty)
                    .fixedSize()
                }
            }

            if let err = errorMsg {
                Text(err).font(.system(size: 13)).foregroundColor(.red)
            }
        }
    }

    private var step2Content: some View {
        VStack(alignment: .leading, spacing: 16) {
            infoBox(icon: "shield.fill", text: "身份验证成功。请联系管理员或通过以下方式完成密码重置")
            VStack(alignment: .leading, spacing: 8) {
                infoBoxItem("通过绑定邮箱接收重置链接")
                infoBoxItem("通过 Telegram 机器人获取临时密码")
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 10).fill(panelColor))
        }
    }

    private var step3Content: some View {
        VStack(spacing: 16) {
            Spacer()
            VStack(spacing: 10) {
                Image(systemName: "paperplane.circle.fill")
                    .font(.system(size: 44))
                    .foregroundColor(accentBg)
                Text("重置请求已发送")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(textColor)
                Text("请检查您绑定的通知渠道")
                    .font(.system(size: 13))
                    .foregroundColor(mutedColor)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 14).fill(panelColor))
            Spacer()
        }
    }

    private func infoBox(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundColor(mutedColor)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(mutedColor)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(panelColor))
    }

    private func infoBoxItem(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("•").foregroundColor(mutedColor)
            Text(text).font(.system(size: 13)).foregroundColor(mutedColor)
        }
    }

    private func actionButton(title: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(isPrimary ? .white : textColor)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Capsule().fill(isPrimary ? accentBg : panelColor))
                .overlay(isPrimary ? nil : Capsule().stroke(lineColor, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func sendResetCode() async {
        guard !isSending, countdown == 0 else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await appState.network.sendResetCode(
                baseURL: appState.serverURL, username: resetUsername)
            appState.showToast("验证码已发送")
            await MainActor.run { startCountdown() }
        } catch {
            errorMsg = error.localizedDescription
        }
    }

    private func startCountdown() {
        countdown = 60
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if self.countdown > 0 { self.countdown -= 1 }
            else { self.countdownTimer?.invalidate(); self.countdownTimer = nil }
        }
    }

    private func nextStep() async {
        errorMsg = nil
        if currentStep == 1 {
            guard !resetUsername.isEmpty, !resetCode.isEmpty else {
                errorMsg = "请填写用户名和验证码"; return
            }
            isVerifying = true
            defer { isVerifying = false }
            do {
                try await appState.network.verifyResetCode(
                    baseURL: appState.serverURL,
                    username: resetUsername, code: resetCode)
                withAnimation { currentStep = 2 }
            } catch {
                errorMsg = error.localizedDescription
            }
        } else if currentStep == 2 {
            withAnimation { currentStep = 3 }
        } else {
            isPresented = false
        }
    }
}

// MARK: - Server Config Sheet

struct ServerConfigSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.colorScheme) private var scheme
    @State private var url = ""

    private var textColor: Color { scheme == .dark ? Color(hex: "cdd9e5") : Color(hex: "111827") }
    private var mutedColor: Color { scheme == .dark ? Color(hex: "768390") : Color(hex: "6B7280") }
    private var accentBg:   Color { scheme == .dark ? Color(hex: "4d9eff") : Color(hex: "111827") }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("服务器地址")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(textColor)
            TextField("http://host:9856", text: $url)
                .textFieldStyle(.roundedBorder)
            Text("本地部署默认端口 9856，例如：http://192.168.1.10:9856")
                .font(.caption)
                .foregroundColor(mutedColor)
            HStack {
                Spacer()
                Button("取消") { presentationMode.wrappedValue.dismiss() }
                    .keyboardShortcut(.escape)
                    .foregroundColor(mutedColor)
                Button("保存") { save() }
                    .buttonStyle(ProminentButton())
                    .keyboardShortcut(.return)
            }
        }
        .padding(24)
        .frame(width: 360)
        .onAppear { url = appState.serverURL }
    }

    private func save() {
        let t = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { appState.serverURL = t }
        presentationMode.wrappedValue.dismiss()
    }
}

// MARK: - String helper

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
