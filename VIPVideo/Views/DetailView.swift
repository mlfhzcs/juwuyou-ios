import SwiftUI

struct DetailView: View {
    @EnvironmentObject var sm: SourceManager
    let video: Video
    @State private var detail: Video?
    @State private var selectedLine = 0
    @State private var playing: Episode?

    private var displayed: Video { detail ?? video }

    var body: some View {
        ZStack {
            Theme.bgTop.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 封面头图
                    heroSection
                    // 信息卡
                    infoCard
                    // 播放按钮
                    playButton
                    // 简介
                    if !displayed.vod_content.isEmpty { introCard }
                    // 选集
                    episodeSection
                }
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("详情")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $playing) { ep in
            PlayerContainer(source: sm.current, video: displayed, episode: ep)
        }
        .task {
            if video.playLines.isEmpty, let source = sm.current {
                detail = try? await APIClient.shared.fetchDetail(from: source, id: video.vod_id)
            }
        }
    }

    // MARK: - 封面头图
    private var heroSection: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: displayed.vod_pic)) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    Theme.gradPurple.opacity(0.5)
                }
            }
            .frame(height: 250)
            .clipped()

            // 底部渐变遮罩
            LinearGradient(colors: [.clear, Theme.bgTop.opacity(0.95)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 140)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)

            VStack(alignment: .leading, spacing: 8) {
                Text(displayed.vod_name)
                    .font(.title.bold())
                    .foregroundColor(.white)
                    .lineLimit(2)
                HStack(spacing: 10) {
                    if !displayed.vod_score.isEmpty, Double(displayed.vod_score) ?? 0 > 0 {
                        Label("\(displayed.vod_score)", systemImage: "star.fill")
                            .font(.caption.bold()).foregroundColor(.yellow)
                    }
                    if !displayed.type_name.isEmpty {
                        Text(displayed.type_name).font(.caption.weight(.medium))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Theme.gradPink)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                    if !displayed.vod_year.isEmpty {
                        Text(displayed.vod_year).font(.caption).foregroundColor(.white.opacity(0.8))
                    }
                }
            }
            .padding()
        }
        .frame(height: 250)
    }

    // MARK: - 信息卡
    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Label("影片信息", systemImage: "info.circle.fill")
                    .font(.headline).foregroundStyle(Theme.gradPink)
                Spacer()
                if !displayed.vod_remarks.isEmpty {
                    Text(displayed.vod_remarks).font(.caption).foregroundColor(.secondary)
                }
            }
            Divider().background(Theme.cardStroke)
            if !displayed.vod_actor.isEmpty {
                InfoRow(icon: "person.3.fill", label: "主演", value: displayed.vod_actor)
            }
            if !displayed.vod_director.isEmpty {
                InfoRow(icon: "person.crop.square.fill", label: "导演", value: displayed.vod_director)
            }
            if !displayed.vod_area.isEmpty {
                InfoRow(icon: "globe.asia.australia.fill", label: "地区", value: displayed.vod_area)
            }
            if displayed.vod_year.isEmpty && displayed.vod_actor.isEmpty && displayed.vod_director.isEmpty {
                Text("暂无更多信息").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(16)
        .modifier(GlassCard())
        .padding(.horizontal, 16)
    }

    // MARK: - 播放按钮
    private var playButton: some View {
        Button {
            if let first = displayed.playLines.first?.episodes.first { playing = first }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("立即播放").font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(displayed.playLines.isEmpty ? AnyView(Color.gray.opacity(0.3)) : AnyView(Theme.gradPink))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: Theme.rMedium))
            .shadow(color: Theme.primary.opacity(0.4), radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .disabled(displayed.playLines.isEmpty)
        .padding(.horizontal, 16)
    }

    // MARK: - 简介
    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("剧情简介", systemImage: "text.alignleft")
                .font(.headline).foregroundStyle(Theme.gradPink)
            Text(displayed.vod_content)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineSpacing(4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GlassCard())
        .padding(.horizontal, 16)
    }

    // MARK: - 选集
    private var episodeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            let lines = displayed.playLines
            if !lines.isEmpty {
                SectionTitle(title: "选集", subtitle: "共 \(lines.count) 条线路", icon: "square.grid.3x3.fill")
                    .padding(.horizontal, 16)

                // 线路切换
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(lines.indices, id: \.self) { i in
                            Button {
                                withAnimation { selectedLine = i }
                            } label: {
                                Text(lines[i].name)
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(selectedLine == i ? AnyView(Theme.gradPink) : AnyView(Theme.card))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Theme.cardStroke, lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // 剧集网格
                if selectedLine < lines.count {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 10)], spacing: 10) {
                        ForEach(lines[selectedLine].episodes) { ep in
                            Button {
                                playing = ep
                            } label: {
                                Text(ep.title)
                                    .font(.caption.weight(.medium))
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(playing?.id == ep.id ? AnyView(Theme.gradPink) : AnyView(Theme.card))
                                    .foregroundColor(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10)
                                        .stroke(playing?.id == ep.id ? Color.clear : Theme.cardStroke, lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle").font(.system(size: 30)).foregroundColor(.orange)
                    Text("该源未返回播放地址，换个源试试").font(.subheadline).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .modifier(GlassCard())
                .padding(.horizontal, 16)
            }
        }
    }
}

/// 信息行组件
private struct InfoRow: View {
    let icon: String
    let label: String
    let value: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundColor(.pink).frame(width: 20)
            Text(label).font(.caption).foregroundColor(.secondary).frame(width: 34, alignment: .leading)
            Text(value).font(.caption).foregroundColor(.primary).lineLimit(2)
            Spacer()
        }
    }
}
