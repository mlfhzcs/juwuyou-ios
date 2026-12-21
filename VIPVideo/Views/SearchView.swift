import SwiftUI

struct SearchView: View {
    @EnvironmentObject var sm: SourceManager
    @State private var text = ""
    @State private var results: [Video] = []
    @State private var page = 1
    @State private var pageCount = 1
    @State private var loading = false
    @State private var message: String?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    private let hotWords = ["短剧", "动漫", "逆袭", "电影", "综艺", "漫剧"]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bgTop.ignoresSafeArea()
                VStack(spacing: 0) {
                    // 搜索框
                    searchBar
                    // 热门搜索（未搜索时）
                    if results.isEmpty && message == nil { hotSection }
                    // 结果
                    resultContent
                }
            }
            .navigationTitle("")
            .navigationBarHidden(true)
            .navigationDestination(for: Video.self) { DetailView(video: $0) }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundColor(.pink).font(.system(size: 18, weight: .semibold))
            TextField("搜索剧名 / 演员 / 类型", text: $text)
                .foregroundColor(.primary)
                .onSubmit { Task { await search(refresh: true) } }
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }.buttonStyle(.plain)
            }
            Button { Task { await search(refresh: true) } } label: {
                Text("搜索").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(text.trimmingCharacters(in: .whitespaces).isEmpty ? AnyView(Color.gray.opacity(0.3)) : AnyView(Theme.gradPink))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(12)
        .modifier(GlassCard(corner: 16))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var hotSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "热门搜索", subtitle: "点一下直接搜", icon: "flame.fill")
            FlowLayout(spacing: 10) {
                ForEach(hotWords, id: \.self) { word in
                    Button {
                        text = word
                        Task { await search(refresh: true) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "magnifyingglass").font(.caption2)
                            Text(word).font(.subheadline.weight(.medium))
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Theme.card)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Theme.cardStroke, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .modifier(GlassCard())
        .padding(.horizontal, 16)
        .padding(.top, 20)
    }

    @ViewBuilder
    private var resultContent: some View {
        if let message, results.isEmpty {
            EmptyStateView(icon: "magnifyingglass", title: "没有找到", subtitle: message)
        } else if loading && results.isEmpty {
            LoadingView(text: "正在搜索…")
        } else if !results.isEmpty {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(results) { VideoCard(video: $0) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)

                if page < pageCount {
                    Button { Task { await search(refresh: false) } } label: {
                        HStack {
                            if loading { ProgressView().tint(.pink) }
                            else { Text("加载更多").fontWeight(.semibold) }
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Theme.card).foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16).padding(.vertical, 20)
                }
            }
        }
    }

    private func search(refresh: Bool) async {
        guard let source = sm.current else {
            message = APIError.emptySource.errorDescription
            return
        }
        let keyword = text.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else { return }
        if loading { return }
        loading = true; message = nil
        if refresh { page = 1; results = [] }
        do {
            let r = try await APIClient.shared.fetchVideos(from: source, page: page, keyword: keyword)
            if refresh { results = r.items } else { results.append(contentsOf: r.items) }
            pageCount = r.pageCount
            if r.items.isEmpty { message = "没搜到「\(keyword)」相关资源" }
        } catch { message = error.localizedDescription }
        loading = false
    }
}

/// 自动换行布局（热门标签用）
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrangeRows(proposal: proposal, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.maxHeight } + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? 0, height: height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrangeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for item in row.items {
                item.view.place(at: CGPoint(x: x, y: y + (row.maxHeight - item.size.height) / 2),
                                proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += row.maxHeight + spacing
        }
    }
    private struct RowItem { let view: LayoutSubviews.Element; let size: CGSize }
    private struct Row { var items: [RowItem] = []; var maxHeight: CGFloat = 0 }
    private func arrangeRows(proposal: ProposedViewSize, subviews: Subviews) -> [Row] {
        var rows: [Row] = []; var current = Row()
        let maxWidth = proposal.width ?? .infinity
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if current.items.count > 0, current.items.reduce(0, { $0 + $1.size.width }) + size.width + spacing > maxWidth {
                rows.append(current); current = Row()
            }
            current.items.append(RowItem(view: sub, size: size))
            current.maxHeight = max(current.maxHeight, size.height)
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}
