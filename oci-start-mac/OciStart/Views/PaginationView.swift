import SwiftUI

struct PaginationView: View {
    let currentPage: Int      // 0-based
    let totalPages: Int
    let totalElements: Int64
    let pageSize: Int
    let onPageChange: (Int) -> Void
    let onSizeChange: ((Int) -> Void)?

    @Environment(\.colorScheme) private var scheme

    private let pageSizes = [10, 20, 30, 50]

    init(currentPage: Int, totalPages: Int, totalElements: Int64 = 0,
         pageSize: Int = 10,
         onPageChange: @escaping (Int) -> Void,
         onSizeChange: ((Int) -> Void)? = nil) {
        self.currentPage    = currentPage
        self.totalPages     = totalPages
        self.totalElements  = totalElements
        self.pageSize       = pageSize
        self.onPageChange   = onPageChange
        self.onSizeChange   = onSizeChange
    }

    private var textColor:   Color { scheme == .dark ? Color(hex: "cdd9e5") : Color(hex: "111827") }
    private var mutedColor:  Color { scheme == .dark ? Color(hex: "768390") : Color(hex: "6B7280") }
    private var lineColor:   Color { scheme == .dark ? Color(hex: "31363d") : Color(hex: "E5E7EB") }
    private var activeBg:    Color { scheme == .dark ? Color(hex: "4d9eff") : Color(hex: "111827") }

    var body: some View {
        HStack(spacing: 8) {
            // Total info
            if totalElements > 0 {
                Text("共 \(totalElements) 条")
                    .font(.system(size: 12))
                    .foregroundColor(mutedColor)
            }

            // Page size picker
            if let onSize = onSizeChange {
                Menu {
                    ForEach(pageSizes, id: \.self) { size in
                        Button("\(size) 条/页") { onSize(size) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("\(pageSize) 条/页")
                            .font(.system(size: 12))
                            .foregroundColor(mutedColor)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                            .foregroundColor(mutedColor)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).stroke(lineColor, lineWidth: 1))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Spacer()

            // Prev button
            pageNavButton(icon: "chevron.left", enabled: currentPage > 0) {
                onPageChange(currentPage - 1)
            }

            // Page number buttons
            pageButtons

            // Next button
            pageNavButton(icon: "chevron.right", enabled: currentPage < totalPages - 1) {
                onPageChange(currentPage + 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Page number buttons

    private var pageButtons: some View {
        HStack(spacing: 4) {
            ForEach(visiblePages, id: \.self) { page in
                if page == -1 {
                    Text("…")
                        .font(.system(size: 12))
                        .foregroundColor(mutedColor)
                        .frame(width: 28)
                } else {
                    pageNumberButton(page)
                }
            }
        }
    }

    private func pageNumberButton(_ page: Int) -> some View {
        Button(action: { onPageChange(page) }) {
            Text("\(page + 1)")
                .font(.system(size: 12, weight: page == currentPage ? .bold : .regular))
                .foregroundColor(page == currentPage ? .white : textColor)
                .frame(width: 28, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(page == currentPage ? activeBg : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(page == currentPage ? Color.clear : lineColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func pageNavButton(icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(enabled ? textColor : mutedColor)
                .frame(width: 28, height: 26)
                .background(RoundedRectangle(cornerRadius: 6).stroke(lineColor, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // Compute visible page numbers (with ellipsis)
    private var visiblePages: [Int] {
        guard totalPages > 0 else { return [] }
        if totalPages <= 7 {
            return Array(0..<totalPages)
        }
        var pages: [Int] = []
        // Always show first
        pages.append(0)
        if currentPage > 2 { pages.append(-1) } // ellipsis
        let start = max(1, currentPage - 1)
        let end   = min(totalPages - 2, currentPage + 1)
        for p in start...end { pages.append(p) }
        if currentPage < totalPages - 3 { pages.append(-1) } // ellipsis
        pages.append(totalPages - 1)
        return pages
    }
}
