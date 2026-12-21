import SwiftUI

/// 分类浏览：电影 / 电视剧 / 动漫 / 短剧
struct CategoryView: View {
    @EnvironmentObject var sm: SourceManager
    @State private var classes: [VodClass] = []
    @State private var selectedID: String?
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var pageCount = 1
    @State private var loading = false
    @State private var message: String?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private func channelID(_ keyword: String) -> String? {
        classes.first { $0.typeName.contains(keyword) }?.typeID
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bgTop.ignoresSafeArea()
                VStack(spacing: 0) {
                    // 分类 chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(classes) { cls in
                                Button {
                                    withAnimation { selectedID = cls.typeID }
                                    Task { await load(refresh: true) }
                                } label: {
                                    Text(cls.typeName)
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 16).padding(.vertical, 9)
                                        .background(selectedID == cls.typeID ? AnyView(Theme.gradPink) : AnyView(Theme.card))
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                        .overlay(Capsule().stroke(Theme.cardStroke, lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .padding(.vertical, 12)

                    contentGrid
                }
            }
            .navigationTitle("分类")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Video.self) { DetailView(video: $0) }
            .task {
                await loadClasses()
                if selectedID == nil { selectedID = channelID("电影") ?? classes.first?.typeID }
                await load(refresh: true)
            }
            .onChange(of: sm.currentID) { _ in
                classes = []; selectedID = nil
                Task { await loadClasses(); await load(refresh: true) }
            }
        }
    }

    @ViewBuilder
    private var contentGrid: some View {
        if let message, videos.isEmpty {
            EmptyStateView(icon: "folder.badge.questionmark", title: "暂无内容", subtitle: message,
                           actionTitle: "重试") { Task { await loadClasses(); await load(refresh: true) } }
        } else if loading && videos.isEmpty {
            LoadingView(text: "正在加载…")
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(videos) { VideoCard(video: $0) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                if page < pageCount {
                    Button { Task { await load(refresh: false) } } label: {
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

    private func loadClasses() async {
        guard let source = sm.current else { return }
        classes = (try? await APIClient.shared.fetchClasses(from: source)) ?? []
    }

    private func load(refresh: Bool) async {
        guard let source = sm.current else {
            message = APIError.emptySource.errorDescription
            return
        }
        if loading { return }
        loading = true; message = nil
        if refresh { page = 1; videos = [] }
        do {
            let r = try await APIClient.shared.fetchVideos(from: source, categoryID: selectedID, page: page)
            if refresh { videos = r.items } else { videos.append(contentsOf: r.items) }
            pageCount = r.pageCount
            if r.items.isEmpty { message = "该分类没有内容" }
        } catch { message = error.localizedDescription }
        loading = false
    }
}
