import SwiftUI

struct HomeView: View {
    @EnvironmentObject var sm: SourceManager
    @State private var classes: [VodClass] = []
    @State private var videos: [Video] = []
    @State private var page = 1
    @State private var pageCount = 1
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var selectedClass: VodClass?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bgTop.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        // 顶部品牌头
                        headerView
                        // 短剧快捷入口
                        ShortDramaShortcuts()
                        // 分类 chips
                        if classes.count > 1 { classChips }
                        // 内容网格
                        contentGrid
                    }
                }
            }
            .navigationTitle("")
            .navigationBarHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Video.self) { DetailView(video: $0) }
            .navigationDestination(for: ShortDramaRoute.self) { route in
                ShortDramaView(initialKeyword: route.keyword)
            }
            .task { await loadClassesIfNeeded(); await load(refresh: true) }
            .onChange(of: sm.currentID) { _ in
                classes = []; selectedClass = nil
                Task { await loadClassesIfNeeded(); await load(refresh: true) }
            }
            .refreshable { await load(refresh: true) }
        }
    }

    // MARK: - 顶部品牌头
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 2) {
                    Text("剧").foregroundStyle(Theme.gradPink)
                    Text("无").foregroundColor(.white)
                    Text("忧").foregroundStyle(Theme.gradBlue)
                }
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                Text("短剧 · 动漫 · 影视 · 免费畅看").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            NavigationLink { SourceManagerView() } label: {
                Image(systemName: "server.rack")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Theme.card)
                    .overlay(Circle().stroke(Theme.cardStroke, lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    // MARK: - 分类 chips
    private var classChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(classes) { cls in
                    Button {
                        selectedClass = cls
                        Task { await load(refresh: true) }
                    } label: {
                        Text(cls.typeName)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(selectedClass?.id == cls.id ? AnyView(Theme.gradPink) : AnyView(Theme.card))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Theme.cardStroke, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.vertical, 10)
    }

    // MARK: - 内容网格
    private var contentGrid: some View {
        Group {
            if let errorMessage, videos.isEmpty {
                EmptyStateView(icon: "wifi.exclamationmark", title: "加载失败", subtitle: errorMessage,
                               actionTitle: "重试") { Task { await load(refresh: true) } }
            } else if loading && videos.isEmpty {
                LoadingView(text: "正在加载精彩内容…")
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(videos) { video in
                        NavigationLink(value: video) { VideoCard(video: video) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                if page < pageCount {
                    Button { Task { await load(refresh: false) } } label: {
                        HStack {
                            if loading { ProgressView().tint(.pink) }
                            else { Text("加载更多").fontWeight(.semibold) }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.card)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                }
            }
        }
    }

    private func loadClassesIfNeeded() async {
        guard let source = sm.current, classes.isEmpty else { return }
        classes = (try? await APIClient.shared.fetchClasses(from: source)) ?? []
    }

    private func load(refresh: Bool) async {
        guard let source = sm.current else {
            errorMessage = APIError.emptySource.errorDescription
            return
        }
        if loading { return }
        loading = true; errorMessage = nil
        if refresh { page = 1; videos = [] }
        do {
            let result = try await APIClient.shared.fetchVideos(
                from: source, categoryID: selectedClass?.typeID, page: page)
            if refresh { videos = result.items } else { videos.append(contentsOf: result.items) }
            pageCount = result.pageCount
            if result.items.isEmpty { errorMessage = "该源暂时没有内容，换个源试试" }
        } catch { errorMessage = error.localizedDescription }
        loading = false
    }
}

/// 首页短剧/漫剧快捷入口卡片
struct ShortDramaShortcuts: View {
    private let items: [(String, String, String, Color, Color)] = [
        ("短剧", "play.tv.fill", "短剧", .pink, .red),
        ("AI漫剧", "sparkles", "漫剧", .purple, .indigo),
        ("动漫", "tv.fill", "动漫", .blue, .cyan)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "短剧 · 漫剧", subtitle: "红果同类内容，免费无广告", icon: "sparkles.tv")
                .padding(.horizontal, 20)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items, id: \.0) { title, icon, keyword, color, color2 in
                        NavigationLink(value: ShortDramaRoute(keyword: keyword)) {
                            VStack(spacing: 0) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(LinearGradient(colors: [color, color2],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 116, height: 82)
                                        .shadow(color: color.opacity(0.4), radius: 8, y: 4)
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.white.opacity(0.25), lineWidth: 1)
                                        .frame(width: 116, height: 82)
                                    VStack(spacing: 6) {
                                        Image(systemName: icon)
                                            .font(.system(size: 30, weight: .semibold))
                                            .foregroundColor(.white)
                                        Text(title)
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.bottom, 6)
    }
}

struct ShortDramaRoute: Hashable { let keyword: String }

/// 视频卡片（玻璃拟态 + 渐变评分角标）
struct VideoCard: View {
    let video: Video
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: URL(string: video.vod_pic)) { phase in
                    switch phase {
                    case .success(let image): image.resizable().scaledToFill()
                    default:
                        ZStack {
                            Theme.gradPurple.opacity(0.35)
                            Image(systemName: "film").font(.system(size: 30)).foregroundColor(.white.opacity(0.7))
                        }
                    }
                }
                .frame(height: 165)
                .clipped()

                if !video.vod_remarks.isEmpty {
                    Text(video.vod_remarks)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.black.opacity(0.65))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .padding(8)
                }
                if !video.vod_score.isEmpty, Double(video.vod_score) ?? 0 > 0 {
                    VStack { Spacer(); HStack { Spacer()
                        Text("★ \(video.vod_score)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Theme.gradPink)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .padding(8)
                    } }
                    .frame(height: 165)
                }
            }
            .cornerRadius(Theme.rMedium)
            .overlay(RoundedRectangle(cornerRadius: Theme.rMedium).stroke(Theme.cardStroke, lineWidth: 0.8))
            .modifier(Theme.shadow())

            Text(video.vod_name)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(2)
                .frame(height: 36, alignment: .top)
            if !video.type_name.isEmpty || !video.vod_year.isEmpty {
                Text("\(video.type_name) \(video.vod_year)")
                    .font(.caption).foregroundColor(.secondary).lineLimit(1)
            }
        }
    }
}
