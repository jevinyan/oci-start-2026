import SwiftUI

struct NotificationsPanel: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var scheme

    @State private var notifications: [AppNotification] = []
    @State private var isLoading = false
    @State private var currentPage = 0
    @State private var totalPages = 0
    @State private var selectedNotif: AppNotification? = nil

    private var textColor: Color { scheme == .dark ? Color(hex: "cdd9e5") : Color(hex: "111827") }
    private var mutedColor: Color { scheme == .dark ? Color(hex: "768390") : Color(hex: "6B7280") }
    private var lineColor:  Color { scheme == .dark ? Color(hex: "31363d") : Color(hex: "E5E7EB") }
    private var bgColor:    Color { scheme == .dark ? Color(hex: "22262b") : .white }
    private var itemBg:     Color { scheme == .dark ? Color(hex: "2a2f35") : Color(hex: "F9FAFB") }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("消息中心")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(textColor)
                Spacer()
                if !notifications.isEmpty {
                    Button("全部已读") { Task { await markAll() } }
                        .font(.system(size: 12))
                        .foregroundColor(.accentColor)
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            lineColor.frame(height: 1)

            if isLoading && notifications.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(40)
            } else if notifications.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bell.slash")
                        .font(.system(size: 28))
                        .foregroundColor(mutedColor)
                    Text("暂无消息")
                        .font(.system(size: 13))
                        .foregroundColor(mutedColor)
                }
                .frame(maxWidth: .infinity)
                .padding(32)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(notifications) { notif in
                            NotificationRow(notif: notif, textColor: textColor,
                                            mutedColor: mutedColor, lineColor: lineColor,
                                            itemBg: itemBg)
                                .onTapGesture { selectedNotif = notif }
                        }
                    }
                }
                .frame(maxHeight: 340)
            }

            lineColor.frame(height: 1)

            // Pagination footer
            HStack(spacing: 8) {
                Button(action: { Task { await loadPage(currentPage - 1) } }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .disabled(currentPage == 0)

                Text("\(currentPage + 1) / \(max(1, totalPages))")
                    .font(.system(size: 12))
                    .foregroundColor(mutedColor)

                Button(action: { Task { await loadPage(currentPage + 1) } }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .disabled(currentPage >= totalPages - 1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .background(bgColor)
        .frame(width: 320)
        .sheet(item: $selectedNotif) { notif in
            NotificationDetailView(notif: notif)
        }
        .onAppear { Task { await loadPage(0) } }
    }

    private func loadPage(_ page: Int) async {
        guard page >= 0, page < max(1, totalPages) || totalPages == 0 else { return }
        isLoading = true
        defer { isLoading = false }
        guard let result = try? await appState.network.getNotifications(
            baseURL: appState.serverURL, page: page) else { return }
        notifications = result.content ?? []
        totalPages = result.totalPages ?? 0
        currentPage = page
    }

    private func markAll() async {
        try? await appState.network.markAllNotificationsRead(baseURL: appState.serverURL)
        notifications = notifications.map {
            AppNotification(id: $0.id, title: $0.title, content: $0.content,
                           createTime: $0.createTime, readStatus: 1)
        }
        appState.unreadNotifCount = 0
    }
}

// MARK: - Notification Row

private struct NotificationRow: View {
    let notif: AppNotification
    let textColor, mutedColor, lineColor, itemBg: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(notif.isUnread ? Color.accentColor : Color.clear)
                    .frame(width: 7, height: 7)
                    .padding(.top, 5)
                VStack(alignment: .leading, spacing: 3) {
                    Text(notif.title ?? "通知")
                        .font(.system(size: 13, weight: notif.isUnread ? .semibold : .regular))
                        .foregroundColor(textColor)
                        .lineLimit(1)
                    if let content = notif.content {
                        Text(content)
                            .font(.system(size: 11))
                            .foregroundColor(mutedColor)
                            .lineLimit(2)
                    }
                    if let time = notif.createTime {
                        Text(time)
                            .font(.system(size: 10))
                            .foregroundColor(mutedColor)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(notif.isUnread ? itemBg : Color.clear)

            lineColor.frame(height: 1)
        }
    }
}

// MARK: - Notification Detail

struct NotificationDetailView: View {
    let notif: AppNotification
    @Environment(\.presentationMode) private var presentationMode

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(notif.title ?? "通知详情")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            if let time = notif.createTime {
                Text(time)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            Divider()
            ScrollView {
                Text(notif.content ?? "")
                    .font(.system(size: 13))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("关闭") { presentationMode.wrappedValue.dismiss() }
                    .buttonStyle(ProminentButton())
                    .keyboardShortcut(.escape)
            }
        }
        .padding(24)
        .frame(width: 480, height: 360)
    }
}
