import SwiftUI

/// 短剧 / 漫剧专区：把源站里「短剧 / AI漫剧 / 动漫」相关分类聚合到一处
struct ShortDramaView: View {
    @EnvironmentObject var sm: SourceManager
    var initialKeyword: String = "短剧"

    @State private var classes: [VodClass] = []
    @State private var selectedID: String?
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var pageCount = 1
    @State private var loading = false
    @State private var message: String?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    private let keywords = ["短剧", "漫剧", "动漫"]

    private var dramaClasses: [VodClass] {
        let matched = classes.filter { c in keywords.contains { c.typeName.contains($0) } }
        return matched.isEmpty ? classes : matched
    }

    var body: some View {
        ZStack {
            Theme.bgTop.ignoresSafeArea()
            VStack(spacing: 0) {
                // 分类 chips
                if dramaClasses.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(dramaClasses) { cls in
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
                }

                contentGrid
            }
        }
        .navigationTitle("短剧 · 漫剧")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Video.self) { DetailView(video: $0) }
        .task {
            await loadClasses()
            if selectedID == nil {
                selectedID = dramaClasses.first { $0.typeName.contains(initialKeyword) }?.typeID
                    ?? dramaClasses.first?.typeID
            }
            await load(refresh: true)
        }
        .onChange(of: sm.currentID) { _ in
            classes = []; selectedID = nil
            Task { await loadClasses(); await load(refresh: true) }
        }
    }

    @ViewBuilder
    private var contentGrid: some View {
        if let message, videos.isEmpty {
            EmptyStateView(icon: "tv.and.hifispeaker.fill", title: "暂无短剧/漫剧", subtitle: message,
                           actionTitle: "重试") { Task { await loadClasses(); await load(refresh: true) } }
        } else if loading && videos.isEmpty {
            LoadingView(text: "正在加载短剧…")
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
            if r.items.isEmpty { message = "该源没有短剧/漫剧分类，试试切换到量子资源" }
        } catch { message = error.localizedDescription }
        loading = false
    }
}
